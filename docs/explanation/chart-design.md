# Chart design

The chart `app` deploys one RealWorld service to EKS.
All services use the same chart.
Each service supplies only its values.
Argo CD installs the chart from AWS ECR as an OCI artifact.

## Resources

| Resource | Template | Rendered when |
|---|---|---|
| ServiceAccount | `serviceaccount.yaml` | Always |
| Deployment | `deployment.yaml` | Always |
| Service | `service.yaml` | Always |
| PodDisruptionBudget | `pdb.yaml` | Always |
| ScaledObject (KEDA) | `scaledobject.yaml` | Always |
| Ingress | `ingress.yaml` | `ingress.enabled` is `true` |
| ServiceMonitor | `servicemonitor.yaml` | `serviceMonitor.enabled` is `true` |
| NetworkPolicy | `networkpolicy.yaml` | `networkPolicy.enabled` is `true` |
| ExternalSecret | `externalsecret.yaml` | `externalSecret.enabled` is `true` |
| Job (migrations) | `migrations-job.yaml` | `migrations.enabled` is `true` |

All resources use the Helm release name as their name.
The name is cut to 63 characters.
The migrations Job adds the suffix `-migrations`.

## Labels and selectors

Workload pods have the label `app.kubernetes.io/component: server`.
Migrations pods have the label `app.kubernetes.io/component: migrations`.
The Service, PDB, NetworkPolicy, ServiceMonitor and topology spread select only `server` pods.
Thus, a migrations pod never receives traffic and never counts for the PDB.

## Deployment

The Deployment runs one container with the name `app`.
The container port has the name `http` and the value of `containerPort`.

The chart does not set `replicas`.
The KEDA ScaledObject controls the number of replicas.

The container gets environment variables from two sources:

- `env`: plain key-value pairs. The chart writes each value as a string.
- `envFrom`: all keys of one Secret. The Secret name is `envFromSecret`, or the release name if `envFromSecret` is empty.

The Deployment has the annotation `reloader.stakater.com/auto: "true"`.
Reloader restarts the pods when the Secret changes.

### Images by digest

The chart pulls images only by digest, not by tag.
The image reference is `<global.ecrRegistry>/<image.name>@<image.digest>`.
A digest identifies one exact image, so a deploy always runs the tested image.
The schema accepts only a digest in the format `sha256:<64 hex characters>`.
Rendering stops with an error if `global.ecrRegistry`, `image.name` or `image.digest` is empty.

### Probes

The paths and the port are fixed in the template.
Each service must serve these endpoints on the `http` port.

| Probe | Path | Settings |
|---|---|---|
| `readinessProbe` | `/healthz` | Kubernetes defaults |
| `livenessProbe` | `/livez` | Kubernetes defaults |
| `startupProbe` | `/livez` | `periodSeconds: 2`, `failureThreshold: 30` |

The startup probe gives the container up to 60 seconds to start.

### Security context

The pod and container settings satisfy the Pod Security Standard `restricted`.
Argo CD labels the target namespace with `pod-security.kubernetes.io/enforce: restricted`.

| Level | Setting | Value |
|---|---|---|
| Pod | `runAsNonRoot` | `true` |
| Pod | `runAsUser` | `65532` |
| Pod | `seccompProfile.type` | `RuntimeDefault` |
| Container | `allowPrivilegeEscalation` | `false` |
| Container | `readOnlyRootFilesystem` | `true` |
| Container | `capabilities.drop` | `[ALL]` |

The root file system is read-only.
The chart mounts an `emptyDir` volume at `/tmp` for temporary files.
The pod does not mount a ServiceAccount token, because the service does not call the Kubernetes API.

## Service

The Service has one port with the name `http`.
Port `80` sends traffic to the container port `http`.

## Ingress

The Ingress uses the class `alb`.
The AWS Load Balancer Controller creates an Application Load Balancer for it.
The rule sends all paths (`/`, `Prefix`) to the Service port `http`.

The chart adds these annotations:

| Annotation | Value | Purpose |
|---|---|---|
| `alb.ingress.kubernetes.io/target-type` | `ip` | The ALB sends traffic directly to pod IPs. |
| `alb.ingress.kubernetes.io/scheme` | `internet-facing` | The ALB has a public address. |
| `external-dns.alpha.kubernetes.io/set-identifier` | `global.clusterName` | ExternalDNS makes one weighted record for each cluster. |
| `external-dns.alpha.kubernetes.io/aws-weight` | `ingress.weight` | The Route 53 weight of the record for this cluster. |

With weighted records, more than one cluster can serve the same host name.
You change the traffic share of a cluster with `ingress.weight`.

Values in `ingress.annotations` replace the chart annotations that have the same key.
Rendering stops with an error if the Ingress is enabled and `global.clusterName` is empty.

`ingress.host` is optional.
If `ingress.host` is empty, the rule has no host and matches all requests to the ALB.

## Autoscaling with KEDA

The chart always renders a KEDA ScaledObject for the Deployment.
The ScaledObject has two triggers:

| Trigger | Target |
|---|---|
| `prometheus` | `autoscaling.rpsPerPod` requests per second for each pod |
| `cpu` (`Utilization`) | `autoscaling.cpuUtilization` percent of the CPU request |

The Prometheus query is:

```text
sum(rate(http_request_duration_seconds_count{namespace="<namespace>",service="<release name>"}[2m]))
```

The service must export the metric `http_request_duration_seconds_count`.
The ServiceMonitor gives the metric the `service` label.

KEDA keeps the replicas between `autoscaling.minReplicaCount` and `autoscaling.maxReplicaCount`.
If a trigger fails 3 times, KEDA sets `autoscaling.fallbackReplicas` replicas.

## Availability

The PodDisruptionBudget keeps `pdb.minAvailable` server pods during voluntary disruptions, for example node drains.

`topologySpreadConstraints` spreads the server pods over availability zones.
The default uses `topology.kubernetes.io/zone`, `maxSkew: 1` and `whenUnsatisfiable: ScheduleAnyway`.
The chart adds the server label selector to each constraint.

## NetworkPolicy

The NetworkPolicy controls ingress and egress for the server pods.
Traffic that the policy does not allow is blocked.

| Direction | Peer | Port |
|---|---|---|
| Ingress | Each CIDR in `networkPolicy.albSourceCidrs` | `containerPort`/TCP |
| Ingress | Namespace `monitoring` | `containerPort`/TCP |
| Egress | Namespace `kube-system` (DNS) | 53/UDP, 53/TCP |
| Egress | Each CIDR in `networkPolicy.dbCidrs` | `networkPolicy.dbPort`/TCP |

With target type `ip`, the ALB connects to pods from its VPC addresses.
Thus, `networkPolicy.albSourceCidrs` usually contains the VPC CIDR.
If a CIDR list is empty, the chart omits the related rule.
The migrations pods do not have the `server` label, so this policy does not apply to them.

## ServiceMonitor

The ServiceMonitor tells the Prometheus Operator to scrape the Service.
Prometheus reads `/metrics` on the port `http` every `serviceMonitor.interval`.
The KEDA Prometheus trigger uses these metrics.

## ExternalSecret

The ExternalSecret makes the Secret that `envFrom` reads.
External Secrets Operator writes the Secret with the name `envFromSecret`, or the release name.
The operator reads the source again every `externalSecret.refreshInterval`.

The chart supports three fields:

- `data`: one entry for each Secret key. The `store` field selects the source:

  | `store` | ClusterSecretStore |
  |---|---|
  | `secrets-manager` | `aws-secrets-manager` |
  | `parameter-store` | `aws-parameter-store` |

  Rendering stops with an error for other `store` values.
  `property` is optional and selects one JSON key of the remote value.
- `dataFrom`: the chart copies the list to `spec.dataFrom` without changes.
  Use it to get many keys with one `find` or `extract` entry.
- `template`: the chart copies the object to `spec.target.template` without changes.
  Use it to build the final Secret keys from the fetched values.

The ExternalSecret has the Argo CD sync wave `-2`.
Thus, Argo CD applies the ExternalSecret before the migrations Job and the Deployment.

## Migrations Job

The migrations Job runs database migrations before the new pods start.
It is an Argo CD hook with these annotations:

| Annotation | Value |
|---|---|
| `argocd.argoproj.io/hook` | `Sync` |
| `argocd.argoproj.io/sync-wave` | `-1` |
| `argocd.argoproj.io/hook-delete-policy` | `BeforeHookCreation` |

The hook runs in the `Sync` phase, in wave `-1`.
The Deployment is in wave `0`, so Argo CD applies it only after the Job is complete.
If the Job fails, the sync fails and the old pods continue to run.
Argo CD deletes the old Job before it creates a new one.

The Job uses `migrations.image` and `migrations.command`.
It uses the same `env`, `envFrom` Secret, `resources`, ServiceAccount and security context as the Deployment.
The Job has `backoffLimit: 2` and `activeDeadlineSeconds: 600`.

## Sync waves

| Wave | Resource |
|---|---|
| `-3` | ServiceAccount |
| `-2` | ExternalSecret |
| `-1` | Migrations Job (`Sync` hook) |
| `0` | All other resources |

## Values from Argo CD

The ApplicationSet `apps` in the gitops repo (`bootstrap/appset-apps.yaml`) sets some values as Helm parameters.
Do not set these values in the app values files.

| Value | Source |
|---|---|
| `global.ecrRegistry` | The ECR registry of the cluster account and region |
| `global.clusterName` | The Argo CD cluster name |
| `image.digest` | `image.digest` in `envs/<env>/apps/<app>/release.yaml` |
| `migrations.image.digest` | `migrations.digest` in `envs/<env>/apps/<app>/release.yaml` |

The ApplicationSet also uses the app directory name as the Helm release name.

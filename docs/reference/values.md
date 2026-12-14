# Values

This page lists all values of the chart `app`.
The defaults are in `charts/app/values.yaml`.
The types are from `charts/app/values.schema.json`.

## Global

Argo CD sets these values. Do not set them in the app values files.

| Key | Type | Default | Purpose |
|---|---|---|---|
| `global.ecrRegistry` | string | `""` | ECR registry host for all images. Required. |
| `global.clusterName` | string | `""` | Cluster name for the ExternalDNS set identifier. Required if `ingress.enabled` is `true`. |

## Image

| Key | Type | Default | Purpose |
|---|---|---|---|
| `image.name` | string | `""` | ECR repository name of the service image. Required. |
| `image.digest` | string | `""` | Image digest, `sha256:<64 hex>`. Required. Argo CD sets it. |

## Migrations

| Key | Type | Default | Purpose |
|---|---|---|---|
| `migrations.enabled` | boolean | `false` | Renders the migrations Job. |
| `migrations.image.name` | string | `""` | ECR repository name of the migrations image. Required if enabled. |
| `migrations.image.digest` | string | `""` | Migrations image digest, `sha256:<64 hex>`. Required if enabled. Argo CD sets it. |
| `migrations.command` | array of strings | `[]` | Container command. If empty, the image entrypoint runs. |

## Container

| Key | Type | Default | Purpose |
|---|---|---|---|
| `containerPort` | integer, 1–65535 | `8080` | Container port `http`. Probes, Service and NetworkPolicy use it. |
| `env` | object of string, number or boolean | `{}` | Plain environment variables. The chart writes each value as a string. |
| `envFromSecret` | string | `""` | Secret for `envFrom`. If empty, the release name. |
| `resources` | object | requests `cpu: 100m`, `memory: 128Mi`; limits `memory: 256Mi` | Container resources for the Deployment and the migrations Job. |

## ExternalSecret

| Key | Type | Default | Purpose |
|---|---|---|---|
| `externalSecret.enabled` | boolean | `false` | Renders the ExternalSecret. |
| `externalSecret.refreshInterval` | string | `1h` | Interval to read the source again. |
| `externalSecret.data` | array of objects | `[]` | One entry for each Secret key. See the fields below. |
| `externalSecret.dataFrom` | array of objects | `[]` | Copied to `spec.dataFrom` without changes. |
| `externalSecret.template` | object | `{}` | Copied to `spec.target.template` without changes. |

Fields of each `externalSecret.data` entry:

| Field | Type | Required | Purpose |
|---|---|---|---|
| `secretKey` | string | Yes | Key in the target Secret. |
| `store` | `secrets-manager` or `parameter-store` | Yes | Source. Maps to ClusterSecretStore `aws-secrets-manager` or `aws-parameter-store`. |
| `key` | string | Yes | Secret name or parameter name in AWS. |
| `property` | string | No | JSON key in the remote value. |

The schema does not allow other fields.

## Ingress

| Key | Type | Default | Purpose |
|---|---|---|---|
| `ingress.enabled` | boolean | `false` | Renders the Ingress. |
| `ingress.host` | string | `""` | Host of the Ingress rule. If empty, the rule has no host. |
| `ingress.weight` | integer, 0–255 | `0` | Route 53 weight for this cluster (`external-dns.alpha.kubernetes.io/aws-weight`). |
| `ingress.annotations` | object | `{}` | Extra annotations. They replace chart annotations with the same key. |

## Autoscaling

| Key | Type | Default | Purpose |
|---|---|---|---|
| `autoscaling.minReplicaCount` | integer, ≥ 0 | `2` | Minimum replicas. |
| `autoscaling.maxReplicaCount` | integer, ≥ 1 | `6` | Maximum replicas. |
| `autoscaling.rpsPerPod` | number, > 0 | `50` | Target requests per second for each pod. |
| `autoscaling.cpuUtilization` | integer, 1–100 | `70` | Target CPU use, percent of the CPU request. |
| `autoscaling.fallbackReplicas` | integer, ≥ 1 | `2` | Replicas if a trigger fails 3 times. |
| `autoscaling.prometheusAddress` | string | `http://kube-prometheus-stack-prometheus.monitoring:9090` | Prometheus URL for the RPS trigger. |

## Availability

| Key | Type | Default | Purpose |
|---|---|---|---|
| `pdb.minAvailable` | integer or string | `1` | Minimum available server pods. A string can be a percent, for example `50%`. |
| `topologySpreadConstraints` | array of objects | One constraint: `topology.kubernetes.io/zone`, `maxSkew: 1`, `whenUnsatisfiable: ScheduleAnyway` | Pod spread constraints. The chart adds the label selector. |

## ServiceMonitor

| Key | Type | Default | Purpose |
|---|---|---|---|
| `serviceMonitor.enabled` | boolean | `true` | Renders the ServiceMonitor. |
| `serviceMonitor.interval` | string | `30s` | Scrape interval for `/metrics`. |

## NetworkPolicy

| Key | Type | Default | Purpose |
|---|---|---|---|
| `networkPolicy.enabled` | boolean | `true` | Renders the NetworkPolicy. |
| `networkPolicy.dbCidrs` | array of strings | `[]` | Database CIDRs for egress. |
| `networkPolicy.dbPort` | integer | `5432` | Database port for egress. |
| `networkPolicy.albSourceCidrs` | array of strings | `[]` | ALB source CIDRs for ingress on `containerPort`. |

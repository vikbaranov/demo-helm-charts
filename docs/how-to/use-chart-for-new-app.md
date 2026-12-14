# Use the chart for a new app

This guide deploys a new service with the chart `app`.
The values are in the gitops repo, not in this repo.

## Prerequisites

- The service image is in ECR in the cluster account and region.
- The service serves `/healthz`, `/livez` and `/metrics` on `containerPort`.
- The service exports the metric `http_request_duration_seconds_count`.
- The image runs as a non-root user and writes files only to `/tmp`.

## Files in the gitops repo

The ApplicationSet `apps` (`bootstrap/appset-apps.yaml`) makes one Argo CD Application for each `release.yaml`.

| File | Content |
|---|---|
| `envs/<env>/apps/<app>/release.yaml` | `chartVersion`, `image.digest`, `migrations.digest` |
| `envs/<env>/apps/<app>/values.yaml` | Values for all clusters of the environment |
| `envs/<env>/clusters/<cluster>/apps/<app>/values.yaml` | Optional values for one cluster |

The directory name `<app>` becomes the Helm release name.
Argo CD sets `global.ecrRegistry`, `global.clusterName`, `image.digest` and `migrations.image.digest`.
Do not set these values in the values files.

## Procedure

1. Create `envs/<env>/apps/<app>/release.yaml`:

   ```yaml
   chartVersion: "<chart-version>"
   image:
     digest: "sha256:<digest>"
   ```

2. Create `envs/<env>/apps/<app>/values.yaml` with the minimum values:

   ```yaml
   image:
     name: <ecr-repository-name>
   ```

3. If the service listens on a port other than `8080`, set `containerPort`.
4. If the service needs plain environment variables, add them to `env`.
5. If the service needs secrets, set `externalSecret.enabled: true`.
6. If the ExternalSecret is enabled, add the secret keys to `externalSecret.data`.
7. If the ExternalSecret is disabled, set `envFromSecret` to an existing Secret.
8. If the service uses the database, add the database subnet CIDRs to `networkPolicy.dbCidrs`.
9. If the service needs traffic from the internet, set `ingress.enabled: true`.
10. If the Ingress is enabled, add the VPC CIDR to `networkPolicy.albSourceCidrs`.
11. If the service has database migrations, set `migrations.enabled: true`.
12. If migrations are enabled, set `migrations.image.name`.
13. If migrations are enabled, add `migrations.digest` to `release.yaml`.
14. Merge the change to `main` of the gitops repo.

> **Note:** The container always reads `envFrom` from a Secret.
> If the Secret does not exist, the pod does not start.

## Example

This example shows an app with secrets, a database and an Ingress:

```yaml
image:
  name: backend

migrations:
  enabled: true
  image:
    name: migrations

env:
  LOG_LEVEL: info

externalSecret:
  enabled: true
  data:
    - secretKey: JWT_KEY
      store: secrets-manager
      key: apps/backend
      property: jwt_key

ingress:
  enabled: true

networkPolicy:
  dbCidrs:
    - 10.0.16.0/24
  albSourceCidrs:
    - 10.0.0.0/16
```

For all values, see [Values](../reference/values.md).
For the rendered resources, see [Chart design](../explanation/chart-design.md).

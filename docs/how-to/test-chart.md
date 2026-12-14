# Test the chart

This guide runs the same checks as the workflow `.github/workflows/pr.yaml`.
The workflow runs for each pull request.
It runs `make lint`, `make validate` and `make test` in this sequence.

## Prerequisites

- `make`, `curl` and `tar`.
- Network access to download the tools and the JSON schemas.

`make` installs Helm `4.3.3` and kubeconform `0.8.0` into `.bin/` if the correct versions are not in `PATH`.
`make test` installs the plugin helm-unittest `1.3.0` if it is not installed.

## Procedure

1. Go to the root of the repository.
2. Run the lint:

   ```sh
   make lint
   ```

3. Validate the rendered manifests:

   ```sh
   make validate
   ```

4. Run the unit tests:

   ```sh
   make test
   ```

## What each target does

The targets run for each chart in `charts/`.

| Target | Command |
|---|---|
| `lint` | `helm lint --strict <chart> -f <chart>/ci/example-values.yaml` |
| `validate` | `helm template release <chart> -n demo -f <chart>/ci/example-values.yaml`, then `kubeconform -strict -summary -kubernetes-version 1.34.0` |
| `test` | `helm unittest <chart>` |

`validate` uses two schema locations, both pinned to a commit:

- `yannh/kubernetes-json-schema` for the Kubernetes resources.
- `datreeio/CRDs-catalog` for the CRDs: ScaledObject, ServiceMonitor and ExternalSecret.

The unit tests are in `charts/app/tests/`.
Each test suite uses the values in `charts/app/ci/example-values.yaml`.

## Add a test

1. Add a test case to the related file in `charts/app/tests/`.
2. If a new template has no test file, add `charts/app/tests/<template>_test.yaml`.
3. If the test needs other values, use `set` in the test case.
4. Run `make test`.

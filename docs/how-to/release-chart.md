# Publish a chart version

This guide publishes a new version of the chart `app` to AWS ECR.
The workflow `.github/workflows/release.yaml` pushes the chart to the ECR repository `charts/app`.

> **Warning:** ECR tags are immutable.
> You cannot replace a published chart version.
> If a published version is wrong, publish a new patch version.

## Procedure

1. Change the chart in a branch.
2. In `charts/app/Chart.yaml`, increase `version`.
3. Open a pull request to `main`.
4. When the pull request checks pass, merge the pull request.
5. Get the latest `main`:

   ```sh
   git fetch origin
   git switch main
   git pull --ff-only
   ```

6. Make sure that `main` contains your change and the new `version`:

   ```sh
   git log --oneline -3
   grep '^version:' charts/app/Chart.yaml
   ```

7. Put the tag `v<version>` on the merge commit of your pull request. For example, for version `0.3.1`:

   ```sh
   git tag v0.3.1 <merge-commit-sha>
   git push origin v0.3.1
   ```

8. In GitHub Actions, make sure that the workflow `release` is successful.

> **Warning:** Put the tag only on a commit in `main` that contains the change.
> The workflow does not check the branch of the tagged commit.
> A tag on a side branch once published a chart without the change.

## What the workflow does

The workflow starts for each pushed tag that matches `v*.*.*`.

1. It reads `version` from `charts/app/Chart.yaml`.
2. If the tag is not `v<version>`, the workflow stops with an error.
3. It gets AWS credentials through GitHub OIDC with the role in the repository variable `AWS_ECR_PUSH_ROLE_ARN`.
4. It packages the chart and pushes it to `oci://<account-id>.dkr.ecr.us-east-1.amazonaws.com/charts`.

## Deploy the new version

1. In the gitops repo, open `envs/<env>/apps/<app>/release.yaml`.
2. Set `chartVersion` to the new version, without the prefix `v`.
3. Merge the change to `main` of the gitops repo.

Argo CD then syncs the app with the new chart version.

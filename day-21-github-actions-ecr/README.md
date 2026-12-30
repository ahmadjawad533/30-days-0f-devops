# Day 21: Automating Docker Builds and Deployments Using GitHub Actions and Amazon ECR

## Purpose

Build and push a non-root Python container image (`Dockerfile`) to an immutable Amazon ECR repository (`lab21-app`) from GitHub Actions using short-lived OIDC federation (`sts:AssumeRoleWithWebIdentity`) with zero long-lived AWS secrets.

## Cost and Safety Statement

- **Billable resources**: Amazon ECR image storage and GitHub Actions runner minutes. Read https://aws.amazon.com/ecr/pricing/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `docker`, `gh`, or network commands.
- **OIDC safety**: `id-token: write` is scoped only to the `publish` job (skipped on PRs), and the IAM trust policy restricts `sub` to `repo:<owner>/<repo>:ref:refs/heads/main`.

## Prerequisites

- AWS CLI, Docker, `bash`, `python3`
- GitHub repository variables `AWS_ROLE_ARN` and `AWS_REGION` (see [docs/github-settings-checklist.md](docs/github-settings-checklist.md))

## Ordered Steps

1. Read [docs/oidc-flow.md](docs/oidc-flow.md) and [docs/threats-and-controls.md](docs/threats-and-controls.md).
2. Run `./static-checks.sh` inside `day-21-github-actions-ecr/`.
3. Run `./aws-lab/setup-ecr-oidc.sh` to create `lab21-app`, `lab21-ecr-push-policy`, `lab21-gha-ecr-push`, and (if absent) the OIDC provider.
4. Set `AWS_ROLE_ARN` and `AWS_REGION` in GitHub Repository Variables, push/merge to `main`, and verify with `./docker-lab/verify-from-ecr.sh`.
5. Run `./aws-lab/teardown-ecr-oidc.sh` afterwards.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, ARNs, registry hosts, or emails before committing.

## References

- IAM OIDC Providers: https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html
- Amazon ECR User Guide: https://docs.aws.amazon.com/AmazonECR/latest/userguide/
- GitHub OIDC in AWS: https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services

Article: [link TBD]

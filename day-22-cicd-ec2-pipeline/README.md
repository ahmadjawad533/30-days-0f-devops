# Day 22: Building an End-to-End CI/CD Pipeline for AWS EC2

## Purpose

Build an end-to-end GitHub Actions -> Amazon ECR -> AWS Systems Manager (`AWS-RunShellScript`) -> EC2 container deployment pipeline with zero SSH, three separate least-privilege IAM roles, GitHub Environment protection, and automatic rollback on `/health` failure.

## Cost and Safety Statement

- **Billable resources**: 1 EC2 instance, EBS root volume, public IPv4, ECR storage, and GitHub Actions minutes. `user-data` schedules `shutdown -P +@TTL_MINUTES@` with `terminate` shutdown behavior. Read https://aws.amazon.com/ec2/pricing/ first. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `docker`, `gh`, or network commands.
- **Exposure**: `lab22-app-sg` allows only `LAB22_APP_PORT` from your single `/32` CIDR. No SSH, no key pair.

## Prerequisites

- AWS CLI, `bash`, `python3`
- GitHub Environment `lab22-prod` and Repository Variables `AWS_PUSH_ROLE_ARN`, `AWS_DEPLOY_ROLE_ARN`, `AWS_REGION` (see [docs/github-environment-checklist.md](docs/github-environment-checklist.md))

## Ordered Steps

1. Read [docs/pipeline-flow.md](docs/pipeline-flow.md), [docs/identity-table.md](docs/identity-table.md), and [docs/what-this-is-not.md](docs/what-this-is-not.md).
2. Run `./static-checks.sh` inside `day-22-cicd-ec2-pipeline/`.
3. Run `./aws-lab/setup.sh`, configure GitHub Environment + Variables, push/merge to `main` to deploy, and run `./aws-lab/teardown.sh` afterwards.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, ARNs, instance IDs, or emails before committing.

## References

- AWS Systems Manager User Guide: https://docs.aws.amazon.com/systems-manager/latest/userguide/
- GitHub Environments: https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment
- Amazon ECR User Guide: https://docs.aws.amazon.com/AmazonECR/latest/userguide/

Article: [link TBD]

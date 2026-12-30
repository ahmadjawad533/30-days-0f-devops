# Day 23: Infrastructure as Code Explained — Getting Started with Terraform and AWS

## Purpose

Learn the core Terraform/OpenTofu workflow (`init -> fmt -> validate -> plan -out -> show -> apply <plan> -> destroy`) using saved plans only, first in a zero-AWS `local-lab/` and then in `aws-lab/` with a single private, versioned S3 bucket (`lab23-<hex>`).

## Cost and Safety Statement

- **Billable resources**: `local-lab/` is 100% local. `aws-lab/` creates ONE private S3 bucket (`lab23-<hex>`). **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `terraform`, `tofu`, or `aws`.
- **State hygiene**: Commit `.terraform.lock.hcl` files only — never commit `.tfstate`, `tfplan`, `backend.hcl`, `*.tfvars`, or `.terraform/`.

## Prerequisites

- Terraform or OpenTofu installed locally
- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/

## Ordered Steps

1. Read [docs/workflow.md](docs/workflow.md) and [docs/plan-reading-guide.md](docs/plan-reading-guide.md).
2. Run `./static-checks.sh` inside `day-23-terraform-getting-started/`.
3. Fill your verified tool/provider version constraints in `local-lab/versions.tf` and `aws-lab/versions.tf`.
4. Run `./scripts/run-local-lab.sh`, then `export LAB23_REGION="us-east-1"` and run `./scripts/run-aws-lab.sh`, then `./scripts/verify-destroyed.sh`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` to confirm no account IDs, bucket names, or secret values appear.

## References

- Terraform Language Docs: https://developer.hashicorp.com/terraform/language
- Terraform CLI Docs: https://developer.hashicorp.com/terraform/cli
- OpenTofu Docs: https://opentofu.org/docs/
- AWS Provider Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs

Article: [link TBD]

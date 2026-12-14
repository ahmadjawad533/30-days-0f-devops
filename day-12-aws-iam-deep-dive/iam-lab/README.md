# Day 12 IAM Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## What this lab does

`run-iam-lab.sh` modifies your AWS account using **IAM objects only** and requires a **non-root** identity with permissions to create/delete IAM roles and policies and call `sts:AssumeRole`.

It creates only these three `lab12-` objects, tagged `project=30days-lab12`:
1. Customer-managed policy: `lab12-ec2-describe-az`
2. IAM role: `lab12-ec2-readonly-auditor`
3. Inline policy on the role: `lab12-region-lock`

No IAM users, groups, access keys, or non-IAM resources are created. No broad or AWS managed policies are attached. Temporary credentials from `sts:AssumeRole` are kept only in a subshell environment, never printed or written to disk, and expire on their own. All identifiers written to `../outputs/` are passed through a redaction filter.

## Cost and safety

IAM is documented as free to use in AWS documentation, and this lab creates no EC2 instances or other billable resources. Confirm on the AWS Billing pages the next day. Budgets alert and do not stop spending.

## Prerequisites

- AWS CLI installed following the official AWS CLI documentation: https://docs.aws.amazon.com/cli/
- Non-root AWS identity configured (see `../docs/non-root-identity-checklist.md`)
- Export required variables (no defaults):
  ```bash
  export LAB12_REGION="us-east-1"   # your chosen Region
  export LAB12_MAX_MINUTES="10"     # wall-clock deadline in minutes
  ```

## Running and cleanup

```bash
cd day-12-aws-iam-deep-dive/iam-lab
./run-iam-lab.sh
```

`run-iam-lab.sh` automatically runs cleanup via an `EXIT`/`INT`/`TERM` trap. If you ever need to clean up manually:

```bash
./cleanup-iam-lab.sh
```

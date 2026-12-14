# Day 13: Amazon EC2 Explained — Launching and Managing Linux Cloud Servers

## Purpose

Launch a single hardened Amazon Linux 2023 EC2 instance (`--count 1`) in the default VPC using a public SSM AMI parameter, IMDSv2, an encrypted EBS root volume, a `/32` SSH security group, and an IAM instance profile, then verify host-key fingerprints, on-instance role credentials, stop/start IP behavior, and full cleanup.

## Cost and Safety Statement

- **Billable resources**: **1 EC2 instance** (`--count 1`), its encrypted EBS root volume, ephemeral public IPv4, and data transfer incur charges while running. Read https://aws.amazon.com/ec2/pricing/ and https://aws.amazon.com/free/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, `ssh`, or network commands. You run `ec2-lab/run-ec2-lab.sh` yourself using a non-root identity.
- **Exposure**: Inbound TCP 22 is restricted to your single `/32` IPv4 CIDR (`LAB13_SSH_CIDR`). No `0.0.0.0/0` or `::/0` rules are permitted.
- **Time box and cleanup**: `LAB13_MAX_MINUTES` is required; an `EXIT`/`INT`/`TERM` trap terminates the instance and deletes all `lab13-` resources.

## Prerequisites

- Non-root AWS identity (Day 12) and AWS CLI: https://docs.aws.amazon.com/cli/
- `ssh` and `ssh-keygen` installed locally
- `python3` and `bash` for local static checks

## Ordered Steps

1. Read [docs/ec2-anatomy.md](docs/ec2-anatomy.md) and [docs/lifecycle-billing-table.md](docs/lifecycle-billing-table.md).
2. Run `./static-checks.sh` inside `day-13-amazon-ec2/`.
3. Review `ec2-lab/run-ec2-lab.sh` and `ec2-lab/cleanup-ec2-lab.sh` line by line.
4. Export `LAB13_REGION`, `LAB13_INSTANCE_TYPE`, `LAB13_ARCH`, `LAB13_SSH_CIDR` (`/32`), and `LAB13_MAX_MINUTES`, then run `./ec2-lab/run-ec2-lab.sh`.
5. Review `outputs/` for any unredacted identifiers and confirm `outputs/06-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review all files in `outputs/` for any account IDs, ARNs, instance/volume/SG IDs, or IP addresses before committing.

## References

- EC2 User Guide: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/
- IMDSv2: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html
- IAM Roles for EC2: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/iam-roles-for-amazon-ec2.html
- AL2023 User Guide: https://docs.aws.amazon.com/linux/al2023/ug/

Article: [link TBD]

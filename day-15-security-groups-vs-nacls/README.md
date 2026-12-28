# Day 15: AWS Security Groups vs. Network ACLs

## Purpose

Prove the behavioral differences between stateful Security Groups (SG-to-SG references, automatic return traffic) and stateless Network ACLs (explicit ephemeral return ports `1024-65535`, ascending rule-number evaluation) using a two-subnet VPC lab (experiments E0–E5).

## Cost and Safety Statement

- **Billable resources**: 2 EC2 instances (`lab15-client` and `lab15-server`) + EBS root volumes. Read https://aws.amazon.com/vpc/pricing/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, `ssh`, or network commands.
- **Exposure**: Inbound SSH is restricted to your single `/32` CIDR on `lab15-client-sg`. `lab15-server` has no public IP, no key pair, and no SSH rule.
- **Time box and cleanup**: `LAB15_MAX_MINUTES` is required; an `EXIT`/`INT`/`TERM` trap restores the original NACL association and deletes all `lab15-` resources.

## Prerequisites

- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/
- `python3`, `bash`, `ssh`, `ssh-keygen`

## Ordered Steps

1. Read [docs/packet-path.md](docs/packet-path.md) and [docs/comparison-table.md](docs/comparison-table.md).
2. Run `./static-checks.sh` inside `day-15-security-groups-vs-nacls/`.
3. Review `sg-nacl-lab/run-sg-nacl-lab.sh` and `sg-nacl-lab/cleanup-sg-nacl-lab.sh` line by line.
4. Export `LAB15_REGION`, `LAB15_VPC_CIDR`, `LAB15_INSTANCE_TYPE`, `LAB15_ARCH`, `LAB15_SSH_CIDR`, `LAB15_MAX_MINUTES` and run `./sg-nacl-lab/run-sg-nacl-lab.sh`.
5. Confirm `outputs/03-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, VPC/subnet/instance/SG/NACL IDs, or IP addresses before committing.

## References

- Security Groups: https://docs.aws.amazon.com/vpc/latest/userguide/security-groups.html
- Network ACLs: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html
- NACL Ephemeral Ports: https://docs.aws.amazon.com/vpc/latest/userguide/nacl-ephemeral-ports.html

Article: [link TBD]

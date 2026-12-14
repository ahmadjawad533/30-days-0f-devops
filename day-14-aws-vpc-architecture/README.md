# Day 14: AWS VPC Architecture — Building Secure Public and Private Subnets

## Purpose

Design and build a two-AZ custom VPC (`lab14-vpc`) with non-overlapping RFC 1918 `/24` subnets, explicit public and private route tables, optional Tier 2 bastion/private EC2 access via `ProxyJump`, and optional Tier 3 NAT Gateway egress, without touching the default VPC.

## Cost and Safety Statement

- **Billable resources**: Tier 1 creates free VPC/subnet/IGW/route-table objects. Tier 2 adds 2 EC2 instances. Tier 3 adds an Elastic IP and a NAT Gateway (hourly + data charges). Read https://aws.amazon.com/vpc/pricing/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, `ssh`, or network commands.
- **Exposure**: Inbound SSH (Tier 2/3) is restricted to your single `/32` CIDR on `lab14-public-ssh`. `0.0.0.0/0` is used only for the IGW/NAT default route.
- **Time box and cleanup**: `LAB14_MAX_MINUTES` is required; an `EXIT`/`INT`/`TERM` trap deletes NAT/EIP first and tears down all `lab14-` resources.

## Prerequisites

- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/
- `python3`, `bash`, and (for Tier 2/3) `ssh` / `ssh-keygen`

## Ordered Steps

1. Read [docs/vpc-anatomy.md](docs/vpc-anatomy.md), [docs/route-tables.md](docs/route-tables.md), and [docs/traffic-flows.md](docs/traffic-flows.md).
2. Run `./static-checks.sh` inside `day-14-aws-vpc-architecture/`.
3. Review `vpc-lab/run-vpc-lab.sh` and `vpc-lab/cleanup-vpc-lab.sh` line by line.
4. Export `LAB14_TIER`, `LAB14_REGION`, `LAB14_VPC_CIDR`, `LAB14_MAX_MINUTES` (plus Tier 2/3 vars if needed), and run `./vpc-lab/run-vpc-lab.sh`.
5. Review `outputs/` and confirm `outputs/05-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, VPC/subnet/instance/NAT IDs, or IP addresses before committing.

## References

- VPC User Guide: https://docs.aws.amazon.com/vpc/latest/userguide/
- VPC CIDR Blocks: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-cidr-blocks.html
- Route Tables: https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Route_Tables.html
- NAT Gateways: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html
- VPC DNS: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-dns.html

Article: [link TBD]

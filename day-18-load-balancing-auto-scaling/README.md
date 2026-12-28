# Day 18: AWS Load Balancing and Auto Scaling

## Purpose

Deploy a two-AZ Application Load Balancer in public subnets forwarding to an Auto Scaling group (min/desired 2, max ≤ 3) in private subnets with ELB health checks, `ALBRequestCountPerTarget` target tracking, and reverse-order cleanup.

## Cost and Safety Statement

- **Billable resources (most expensive lab so far)**: 1 Application Load Balancer (hourly + LCU) and 2–3 EC2 instances + EBS root volumes. No NAT Gateway or EIP. Read https://aws.amazon.com/elasticloadbalancing/pricing/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, or network commands.
- **Exposure**: `lab18-alb-sg` allows port 80 (and 443 in `https` mode) from your single `/32` CIDR only. `lab18-app-sg` allows port 8080 from `lab18-alb-sg` only.
- **Time box and cleanup**: `LAB18_MAX_MINUTES` is required; an `EXIT`/`INT`/`TERM` trap tears down all `lab18-` resources in reverse order (service-linked roles are NOT deleted).

## Prerequisites

- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/
- `python3`, `bash`, `curl`, `base64`

## Ordered Steps

1. Read [docs/architecture.md](docs/architecture.md), [docs/cost-drivers.md](docs/cost-drivers.md), and [docs/failure-table.md](docs/failure-table.md).
2. Run `./static-checks.sh` inside `day-18-load-balancing-auto-scaling/`.
3. Review `stack-lab/run-stack-lab.sh` and `stack-lab/cleanup-stack-lab.sh` line by line.
4. Export required variables and run `./stack-lab/run-stack-lab.sh`.
5. Confirm `outputs/06-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, ARNs, VPC/instance/ALB/TG IDs, or IP addresses before committing.

## References

- Application Load Balancers: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/
- EC2 Auto Scaling User Guide: https://docs.aws.amazon.com/autoscaling/ec2/userguide/
- EC2 User Guide: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/

Article: [link TBD]

# Day 17: Deploying a Web Application on AWS EC2 with Nginx and HTTPS

## Purpose

Deploy a Flask + Gunicorn web app (bound to `127.0.0.1:8000` as a hardened `nologin` systemd service) behind Nginx with TLS (`selfsigned`, Let's Encrypt `staging`, or `production` gated by `tmp/state/staging-ok`).

## Cost and Safety Statement

- **Billable resources**: 1 EC2 instance, EBS root volume, public IPv4, data transfer. Read https://aws.amazon.com/ec2/pricing/ first. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, `ssh`, or network commands.
- **Exposure**: `lab17-web-sg` allows TCP 22 from your `/32` only and TCP 80/443 from `0.0.0.0/0` (the only day with world-open web ports).
- **Time box and cleanup**: `LAB17_MAX_MINUTES` is required; `EXIT`/`INT`/`TERM` trap tears down all `lab17-` resources and reminds you to remove any DNS `A` record.

## Prerequisites

- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/
- `python3`, `bash`, `ssh`, `scp`, `ssh-keygen`

## Ordered Steps

1. Read [docs/architecture.md](docs/architecture.md) and [docs/tls-modes.md](docs/tls-modes.md).
2. Run `./static-checks.sh` inside `day-17-ec2-nginx-https/`.
3. Review `web-lab/run-web-lab.sh` and `deploy/*.sh` line by line.
4. Export required variables and run `./web-lab/run-web-lab.sh`.
5. Confirm `outputs/04-cleanup-verify.txt` shows `none remaining`, and remove any DNS `A` record.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any account IDs, VPC/instance/SG IDs, IP addresses, domains, or emails before committing.

## References

- EC2 User Guide: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/
- AL2023 User Guide: https://docs.aws.amazon.com/linux/al2023/ug/
- Mozilla SSL Config Generator: https://ssl-config.mozilla.org/
- Let's Encrypt Docs: https://letsencrypt.org/docs/
- Nginx Docs: https://nginx.org/en/docs/

Article: [link TBD]

# Day 17 Web Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## What this lab does (BILLABLE)

Creates a VPC (`lab17-vpc`), 1 public subnet, IGW, route table, SG `lab17-web-sg` (TCP 22 from your `/32`; TCP 80/443 from `0.0.0.0/0`), key pair `lab17-key`, and 1 AL2023 EC2 instance (IMDSv2 required, no instance role). Deploys Flask + Gunicorn behind Nginx with TLS (`selfsigned`, `staging`, or `production`).

## Running

```bash
export LAB17_REGION="us-east-1"
export LAB17_VPC_CIDR="10.217.0.0/16"
export LAB17_INSTANCE_TYPE="t3.micro"
export LAB17_ARCH="x86_64"
export LAB17_SSH_CIDR="203.0.113.10/32"
export LAB17_TLS_MODE="selfsigned"      # selfsigned | staging | production
export LAB17_MAX_MINUTES="20"
# For staging/production also set:
# export LAB17_DOMAIN="sub.example.com"
# export LAB17_EMAIL="you@example.com"
# export LAB17_ACCEPT_LE_TOS="yes"

cd day-17-ec2-nginx-https/web-lab
./run-web-lab.sh
```

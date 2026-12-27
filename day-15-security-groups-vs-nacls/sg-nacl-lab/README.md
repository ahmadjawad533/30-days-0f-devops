# Day 15 Security Groups vs. Network ACLs Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## What this lab does (BILLABLE)

Creates a custom VPC (`lab15-vpc`), two `/24` subnets (`lab15-client-pub`, `lab15-server-priv`), `lab15-igw`, `lab15-client-sg`, `lab15-server-sg`, custom NACL `lab15-server-nacl` (applied only to `lab15-server-priv`), `lab15-key`, and 2 EC2 instances (`lab15-client` and `lab15-server` with no public IP, no key pair, no SSH rule, running Python HTTP on `:8080` via `systemd-run`). Runs experiments E0–E5 over SSH from `lab15-client`, restores the original NACL association, and deletes all `lab15-` objects.

## Cost and safety

- **Billable**: 2 EC2 instances + EBS root volumes. Read https://aws.amazon.com/vpc/pricing/ first. **Budgets alert and do not stop spending.** Check Billing the next day.

## Running

```bash
export LAB15_REGION="us-east-1"
export LAB15_VPC_CIDR="10.215.0.0/16"
export LAB15_INSTANCE_TYPE="t3.micro"
export LAB15_ARCH="x86_64"
export LAB15_SSH_CIDR="203.0.113.10/32"
export LAB15_MAX_MINUTES="20"

cd day-15-security-groups-vs-nacls/sg-nacl-lab
./run-sg-nacl-lab.sh
```

If interrupted, run `./cleanup-sg-nacl-lab.sh`.

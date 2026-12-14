# Day 13 EC2 Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## What this lab does (BILLABLE)

`run-ec2-lab.sh` creates **billable** AWS resources in your default VPC:
- **1 EC2 instance** (`--count 1`, Amazon Linux 2023 via public SSM parameter, IMDSv2 required, encrypted EBS root volume with `DeleteOnTermination=true`, shutdown behavior `terminate`)
- Security group `lab13-ssh` (TCP 22 from your `/32` IPv4 CIDR only)
- Imported ed25519 key pair `lab13-key` (private key generated in `../tmp/ssh/` mode 600, never committed)
- IAM policy `lab13-describe-az`, role `lab13-instance-role`, and instance profile `lab13-instance-profile`

All resources carry `lab13-` names and the tag `project=30days-lab13`.

## Cost and safety

- **Billable**: EC2 compute, EBS storage, public IPv4, and data transfer incur charges while running. Read https://aws.amazon.com/ec2/pricing/ and https://aws.amazon.com/free/ first. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Time box**: `LAB13_MAX_MINUTES` is required with no default; cleanup runs on exit, interrupt, error, or timeout.

## Prerequisites

- AWS CLI installed: https://docs.aws.amazon.com/cli/
- Non-root AWS identity configured (Day 12)
- `ssh` and `ssh-keygen` installed locally
- Export required variables (no defaults):
  ```bash
  export LAB13_REGION="us-east-1"
  export LAB13_INSTANCE_TYPE="t3.micro"   # or t4g.micro for arm64
  export LAB13_ARCH="x86_64"              # x86_64 or arm64
  export LAB13_SSH_CIDR="203.0.113.10/32" # your public IPv4 /32 only
  export LAB13_MAX_MINUTES="15"
  ```

## Running and cleanup

```bash
cd day-13-amazon-ec2/ec2-lab
./run-ec2-lab.sh
```

If interrupted, run:
```bash
./cleanup-ec2-lab.sh
```

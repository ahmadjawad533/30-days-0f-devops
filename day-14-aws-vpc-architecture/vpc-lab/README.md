# Day 14 VPC Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## Tiers (`LAB14_TIER`)

- **Tier 1 (`1`)**: Network objects only — custom `lab14-vpc`, 4 `/24` subnets across 2 AZs, `lab14-igw`, `lab14-public-rt` (`0.0.0.0/0 -> IGW`), `lab14-private-rt` (local only), explicit subnet associations, main route table untouched.
- **Tier 2 (`2`)**: Adds `lab14-public-ssh` (`/32` TCP 22), `lab14-private-ssh` (TCP 22 from `lab14-public-ssh`), `lab14-key` (ed25519 in `../tmp/ssh/`), and 2 EC2 instances (public + private with no public IP), tested via `ssh -J` (ProxyJump, no agent forwarding).
- **Tier 3 (`3`)**: Adds 1 Elastic IP + 1 NAT Gateway in `lab14-public-a` for a few minutes, tests outbound connectivity from the private instance, then deletes the NAT Gateway and releases the EIP FIRST.

## Cost and safety

- **T1** uses free VPC/subnet/IGW/route-table objects. **T2** adds 2 EC2 instances. **T3** adds a NAT Gateway (hourly + data) and Elastic IP. Read https://aws.amazon.com/vpc/pricing/ first. **Budgets alert and do not stop spending.** Check Billing the next day.
- Never touches your default VPC.

## Running

```bash
export LAB14_TIER="1"                # 1, 2, or 3
export LAB14_REGION="us-east-1"
export LAB14_VPC_CIDR="10.200.0.0/16"
export LAB14_MAX_MINUTES="20"
# For Tier 2 or 3 also set:
# export LAB14_INSTANCE_TYPE="t3.micro"
# export LAB14_ARCH="x86_64"
# export LAB14_SSH_CIDR="203.0.113.10/32"

cd day-14-aws-vpc-architecture/vpc-lab
./run-vpc-lab.sh
```

If interrupted, run `./cleanup-vpc-lab.sh`.

# Day 18 ALB + Auto Scaling Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## Cost and safety

- **Billable (most expensive lab so far)**: 1 Application Load Balancer + 2–3 EC2 instances + EBS root volumes. No NAT Gateway or EIP. Read https://aws.amazon.com/elasticloadbalancing/pricing/ first. **Budgets alert and do not stop spending.** Check Billing the next day.
- **Exposure**: `lab18-alb-sg` allows port 80 (and 443 in `https` mode) from your `/32` CIDR only. `lab18-app-sg` allows port 8080 from `lab18-alb-sg` only.

## Running

```bash
export LAB18_REGION="us-east-1"
export LAB18_VPC_CIDR="10.218.0.0/16"
export LAB18_INSTANCE_TYPE="t3.micro"
export LAB18_ARCH="x86_64"
export LAB18_CLIENT_CIDR="203.0.113.10/32"
export LAB18_MODE="http"                # http or https
export LAB18_GRACE_SECONDS="180"
export LAB18_TARGET_VALUE="50"
export LAB18_DEREG_DELAY="30"
export LAB18_MAX_MINUTES="25"

cd day-18-load-balancing-auto-scaling/stack-lab
./run-stack-lab.sh
```

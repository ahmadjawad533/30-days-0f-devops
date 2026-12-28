# Day 14 Cost and Cleanup Checklist

References:
- VPC Pricing: https://aws.amazon.com/vpc/pricing/
- NAT Gateway Docs: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html

- [ ] Read VPC and NAT Gateway pricing dimensions (hourly NAT Gateway fee, data processed, Elastic IP, EC2 compute/EBS in T2/T3) before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Use `LAB14_TIER=1` if you want a zero-EC2/zero-NAT network-only run; keep T3 NAT Gateway alive only for a few minutes.
- [ ] Verify NAT Gateway and Elastic IP are deleted FIRST in T3 cleanup.
- [ ] Verify `outputs/05-cleanup-verify.txt` reports `none remaining`.
- [ ] Check AWS Billing the next day.

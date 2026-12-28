# Day 15 Cost and Cleanup Checklist

References:
- VPC Pricing: https://aws.amazon.com/vpc/pricing/

- [ ] Read VPC and EC2 pricing dimensions (2 EC2 instances + EBS root volumes) before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Confirm `LAB15_MAX_MINUTES` is set to a short time box.
- [ ] Confirm original NACL association is restored on `lab15-server-priv` before deleting `lab15-server-nacl`.
- [ ] Verify `outputs/03-cleanup-verify.txt` reports `none remaining`.
- [ ] Check AWS Billing the next day.

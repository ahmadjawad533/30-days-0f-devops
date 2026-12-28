# Day 17 Cost and Cleanup Checklist

References:
- EC2 Pricing: https://aws.amazon.com/ec2/pricing/

- [ ] Read EC2 compute, EBS storage, public IPv4, and data transfer pricing before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] **Remove your DNS A record** immediately after teardown if you used `staging` or `production`.
- [ ] Verify `outputs/04-cleanup-verify.txt` reports `none remaining`.
- [ ] Check AWS Billing the next day.

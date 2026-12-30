# Day 22 Cost and Cleanup Checklist

References:
- EC2 Pricing: https://aws.amazon.com/ec2/pricing/

- [ ] Read EC2 + ECR pricing before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Note `user-data` schedules `shutdown -P +@TTL_MINUTES@` with `terminate` shutdown behavior as a safety net.
- [ ] Run `./aws-lab/teardown.sh` when done, and check AWS Billing the next day.

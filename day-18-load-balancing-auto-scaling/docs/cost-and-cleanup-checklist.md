# Day 18 Cost and Cleanup Checklist

References:
- ELB Pricing: https://aws.amazon.com/elasticloadbalancing/pricing/

- [ ] Read ALB + EC2 pricing dimensions before running (most expensive lab so far).
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Note: AWS Auto Scaling may implicitly create `AWSServiceRoleForAutoScaling` / `AWSServiceRoleForElasticLoadBalancing`; **do NOT delete service-linked roles**.
- [ ] If `https` mode was used, remove the ACM DNS validation CNAME record after teardown.
- [ ] Verify `outputs/06-cleanup-verify.txt` reports `none remaining`.
- [ ] Check AWS Billing the next day.

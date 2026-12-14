# Day 12 Cost and Cleanup Checklist

References:
- IAM User Guide: https://docs.aws.amazon.com/IAM/latest/UserGuide/
- IAM Best Practices: https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html

- [ ] Confirm no EC2 instances, NAT gateways, EBS volumes, or S3 buckets are created by this lab (IAM objects only).
- [ ] Confirm IAM is documented as free to use in AWS documentation, and verify on the Billing pages the next day.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Run `./iam-lab/cleanup-iam-lab.sh` if `run-iam-lab.sh` was interrupted or if any `lab12-` object remains.
- [ ] Verify `outputs/08-cleanup-verify.txt` reports `none remaining` for `lab12-ec2-readonly-auditor`, `lab12-ec2-describe-az`, and `lab12-region-lock`.
- [ ] Confirm temporary STS credentials have expired or the subshell has exited.
- [ ] Review all files in `outputs/` for any unredacted account IDs, ARNs, keys, or tokens before committing.

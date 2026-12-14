# Day 13 Cost and Cleanup Checklist

References:
- EC2 User Guide: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/
- EC2 Pricing: https://aws.amazon.com/ec2/pricing/
- AWS Free Tier: https://aws.amazon.com/free/

- [ ] Read the EC2 pricing dimensions (instance compute, EBS storage, data transfer, public IPv4) before running the lab.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Confirm `LAB13_MAX_MINUTES` is set to a short time box.
- [ ] Run `./ec2-lab/cleanup-ec2-lab.sh` if `run-ec2-lab.sh` was interrupted.
- [ ] Verify `outputs/06-cleanup-verify.txt` reports `none remaining` for instance, root EBS volume, security group `lab13-ssh`, key pair `lab13-key`, instance profile `lab13-instance-profile`, role `lab13-instance-role`, and policy `lab13-describe-az`.
- [ ] Check the AWS Billing console the next day to confirm zero unexpected charges.

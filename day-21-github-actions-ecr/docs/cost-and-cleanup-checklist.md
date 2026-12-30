# Day 21 Cost and Cleanup Checklist

References:
- ECR Pricing: https://aws.amazon.com/ecr/pricing/

- [ ] Read ECR storage and data transfer pricing before running.
- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Run `./aws-lab/teardown-ecr-oidc.sh` after completing the lab.
- [ ] Only delete the OIDC provider if this lab created it (`tmp/state/oidc-created-by-lab21`), `LAB21_DELETE_OIDC=yes`, and you type `delete-oidc-provider`.
- [ ] Check AWS Billing the next day.

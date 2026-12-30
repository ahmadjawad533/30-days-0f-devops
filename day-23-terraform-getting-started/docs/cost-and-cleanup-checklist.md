# Day 23 Cost and Cleanup Checklist

- [ ] Remember: AWS Budgets alert and do not stop spending.
- [ ] Commit `.terraform.lock.hcl` files only — NEVER commit `.tfstate`, `tfplan`, `backend.hcl`, `*.tfvars`, or `.terraform/`.
- [ ] Run `./scripts/verify-destroyed.sh` to confirm `none remaining`.
- [ ] Check AWS Billing the next day.

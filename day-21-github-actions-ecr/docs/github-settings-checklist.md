# GitHub Repository Settings Checklist (Author UI Steps)

- [ ] Open GitHub Repository -> **Settings** -> **Secrets and variables** -> **Actions** -> **Variables**.
- [ ] Add repository variable `AWS_ROLE_ARN` (from `setup-ecr-oidc.sh` terminal output — never commit it).
- [ ] Add repository variable `AWS_REGION` (your chosen AWS Region).
- [ ] Confirm **no** long-lived `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets exist.

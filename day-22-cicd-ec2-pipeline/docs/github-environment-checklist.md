# GitHub Environment Checklist (Author UI Steps)

Reference: https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment

- [ ] Open Repository -> **Settings** -> **Environments** -> create `lab22-prod` (or your `LAB22_ENV_NAME`).
- [ ] If your GitHub plan supports it, enable **Required reviewers** on the environment.
- [ ] Set Repository Variables: `AWS_PUSH_ROLE_ARN`, `AWS_DEPLOY_ROLE_ARN`, `AWS_REGION`.

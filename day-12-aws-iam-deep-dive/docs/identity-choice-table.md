# Choosing the Right AWS Identity

Reference: https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html
Identity Center reference: https://docs.aws.amazon.com/singlesignon/latest/userguide/

| Scenario / Job | Recommended Identity | Why | Status |
| :--- | :--- | :--- | :--- |
| Account setup, billing contact, emergency break-glass | Root user (MFA enabled, no access keys) | Full account authority; never use for daily work | TO VERIFY |
| Workforce / human operators across accounts | AWS IAM Identity Center (SSO) | Temporary credentials, centralized access, no long-term keys | TO VERIFY |
| Single learner in a personal AWS account | Non-root identity (Identity Center or single MFA-protected IAM user; assume roles for labs) | Separates daily operator from root and workload roles | TO VERIFY |
| Application running on EC2 / ECS / Lambda | IAM role (instance profile / execution role) | Automatic temporary credentials, no stored keys | TO VERIFY |
| External CI/CD (e.g., GitHub Actions) | IAM role via OIDC federation | Short-lived tokens per workflow run, no static secrets | TO VERIFY |
| Cross-account or third-party access | IAM role with scoped trust policy | Temporary credentials, revocable centrally | TO VERIFY |

# Day 22 Identity Separation (3 Least-Privilege Roles)

| Identity | Trust Policy | Permissions | Used By | Status |
| :--- | :--- | :--- | :--- | :--- |
| `lab22-gha-push` | OIDC `sub: repo:<owner>/<repo>:ref:refs/heads/main` | `ecr:GetAuthorizationToken` + push to `lab22-app` | `publish` job | TO VERIFY |
| `lab22-gha-deploy` | OIDC `sub: repo:<owner>/<repo>:environment:<env>` | `ssm:SendCommand` (`AWS-RunShellScript`, tag `project=30days-lab22`), `Get/ListCommandInvocations` | `deploy` job | TO VERIFY |
| `lab22-ec2-role` | `ec2.amazonaws.com` | Minimal SSM agent + ECR pull on `lab22-app` | EC2 instance profile | TO VERIFY |

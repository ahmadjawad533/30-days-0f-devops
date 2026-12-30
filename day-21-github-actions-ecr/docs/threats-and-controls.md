# Threats and Controls

| Threat | Control in Day 21 | Status |
| :--- | :--- | :--- |
| Long-lived AWS keys leaked in GitHub Secrets | OIDC federation (`sts:AssumeRoleWithWebIdentity`) with short-lived tokens | TO VERIFY |
| PR from fork or feature branch assuming push role | `StringEquals` on `sub: repo:<owner>/<repo>:ref:refs/heads/main` + `publish` skipped on PRs | TO VERIFY |
| Overwriting an existing image tag | ECR `imageTagMutability: IMMUTABLE` + full `github.sha` tags | TO VERIFY |
| Container running as root | Non-root numeric `USER 10001:10001` in `Dockerfile` | TO VERIFY |

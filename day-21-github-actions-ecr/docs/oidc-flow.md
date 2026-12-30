# GitHub Actions OIDC to Amazon ECR Flow

> Status: TO VERIFY against AWS IAM and GitHub OIDC documentation:
> https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html
> https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services

## 1. OIDC Federation Flow (Mermaid)

```mermaid
sequenceDiagram
    participant GHA as GitHub Actions (publish job, id-token: write)
    participant OIDC as GitHub OIDC Provider
    participant STS as AWS STS
    participant ECR as Amazon ECR (lab21-app, IMMUTABLE)

    GHA->>OIDC: Request signed JWT (sub=repo:owner/repo:ref:refs/heads/main)
    OIDC-->>GHA: Signed OIDC JWT
    GHA->>STS: AssumeRoleWithWebIdentity (vars.AWS_ROLE_ARN + JWT)
    STS->>STS: Verify trust policy (aud=sts.amazonaws.com, exact sub)
    STS-->>GHA: Short-lived AWS credentials
    GHA->>ECR: get-login-password | docker login --password-stdin
    GHA->>ECR: docker push :<full-commit-sha>
```

## 2. OIDC Federation Flow (ASCII Fallback)

```text
GitHub Actions (publish job, id-token: write)
  --[1. JWT: aud=sts.amazonaws.com, sub=repo:owner/repo:ref:refs/heads/main]--> AWS STS
  <-[2. Temporary credentials for lab21-gha-ecr-push]-----------------------------
  --[3. docker login --password-stdin + docker push :<github.sha>]------------> Amazon ECR (lab21-app, IMMUTABLE)
```

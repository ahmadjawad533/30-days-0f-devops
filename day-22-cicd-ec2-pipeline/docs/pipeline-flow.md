# Day 22 End-to-End CI/CD Pipeline Flow

> Status: TO VERIFY against GitHub Actions and AWS Systems Manager documentation:
> https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment
> https://docs.aws.amazon.com/systems-manager/latest/userguide/

## 1. Pipeline Flow (Mermaid)

```mermaid
flowchart LR
    BT["1. build-test<br/>(no AWS)"] --> PUB["2. publish<br/>(OIDC push role, ref:main)<br/>ECR push -> digest"]
    PUB --> DEP["3. deploy<br/>(Environment: lab22-prod,<br/>OIDC deploy role)"]
    DEP -->|"SSM SendCommand<br/>AWS-RunShellScript"| EC2["EC2 Instance (no SSH)<br/>deploy.sh pull by digest<br/>+ health + auto-rollback"]
```

## 2. Pipeline Flow (ASCII Fallback)

```text
[1. build-test (no AWS)]
  --> [2. publish (OIDC ref:main -> push to lab22-app -> output digest)]
  --> [3. deploy (Environment lab22-prod -> OIDC env role -> SSM SendCommand)]
        --> EC2 (no SSH, IMDSv2, instance role pulls by digest + runs hardened container)
              |-- /health ok -> exit 0 (deployed) + verify
              '-- /health fail -> auto-rollback to previous digest -> exit 10 (rolled-back)
```

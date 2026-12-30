# Terraform Core Workflow

> Status: TO VERIFY against Terraform / OpenTofu documentation:
> https://developer.hashicorp.com/terraform/cli

## 1. Saved-Plan Workflow (Mermaid)

```mermaid
flowchart LR
    Init["init"] --> Fmt["fmt -check & validate"]
    Fmt --> Plan["plan -out=tfplan"]
    Plan --> Show["show tfplan (review)"]
    Show --> Apply["apply tfplan (exact file)"]
    Apply --> Destroy["plan -destroy -out=tfplan-destroy & apply"]
```

## 2. Saved-Plan Workflow (ASCII Fallback)

```text
init -> fmt -check -> validate -> plan -out=tfplan -> show tfplan -> apply tfplan
```

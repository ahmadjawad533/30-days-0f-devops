# GitHub Actions CI Workflow Flow

> Status: TO VERIFY against GitHub Actions documentation:
> https://docs.github.com/en/actions

## 1. Workflow DAG (Mermaid)

```mermaid
flowchart LR
    Trig["Trigger: pull_request / push(main) / dispatch"] --> Lint["Job: lint<br/>(contents: read, persist-credentials: false)"]
    Trig --> Test["Job: test<br/>(Python matrix)"]
    Lint --> Pkg["Job: package<br/>(Day 19 pipeline.sh + upload-artifact)"]
    Test --> Pkg
```

## 2. Workflow DAG (ASCII Fallback)

```text
Trigger (pull_request, push to main paths, workflow_dispatch)
  |--> [lint] (bash -n, static-checks) --------+
  |--> [test] (Python matrix unittest) --------+--> [package] (Day 19 pipeline + upload-artifact)
```

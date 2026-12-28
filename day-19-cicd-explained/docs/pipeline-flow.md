# CI/CD Pipeline Flow

> Status: TO VERIFY

## 1. Six-Stage Pipeline (Mermaid)

```mermaid
flowchart LR
    S1["1. Validate<br/>(exit 1)"] --> S2["2. Test<br/>(exit 2)"]
    S2 --> S3["3. Package<br/>(deterministic tar.gz + sha256, exit 3)"]
    S3 --> S4["4. Verify Artifact<br/>(sha256 + repro, exit 4)"]
    S4 --> S5["5. Release<br/>(immutable releases/ dir)"]
    S5 --> S6["6. Atomic Symlink + Health<br/>(auto-rollback on fail, exit 5)"]
```

## 2. Six-Stage Pipeline (ASCII Fallback)

```text
[1. validate (exit 1)] -> [2. test (exit 2)] -> [3. package (exit 3)]
  -> [4. verify-artifact (exit 4)] -> [5. release (immutable dir)]
  -> [6. atomic symlink switch + /health check]
        '-- if /health fails -> automatic rollback to previous symlink (exit 5)
```

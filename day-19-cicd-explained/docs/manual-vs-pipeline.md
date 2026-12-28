# Manual Deployments vs. Automated Pipelines

| Dimension | Manual Deployment | Automated Pipeline | Status |
| :--- | :--- | :--- | :--- |
| Repeatability | Depends on operator memory | Fixed scripted stages | TO VERIFY |
| Gate enforcement | Optional / easy to skip | Failing test or checksum halts release | TO VERIFY |
| Artifact traceability | Unclear which commit is running | Versioned directory + SHA-256 | TO VERIFY |
| Rollback safety | Error-prone manual restore | Atomic switch to previous verified release | TO VERIFY |

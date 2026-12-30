# Day 23 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Saved plans drive local lifecycle | `run-local-lab.sh`: init, plan, apply, no-op (`-detailed-exitcode`), update, replace, drift, destroy | No-op exits 0; `pet_length` change forces `-/+`; drift restored | `03-local-lab.txt` (author-run) | TO VERIFY |
| E2 | AWS S3 bucket hardened & drift-converged | `run-aws-lab.sh`: create `lab23-<hex>`, verify BPA/versioning, add CLI tag, converge, destroy | Drift tag removed; `verify-destroyed.sh` prints `none remaining` | `04-aws-lab.txt` (author-run) | TO VERIFY |

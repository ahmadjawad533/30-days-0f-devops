# Day 22 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | End-to-end deploy succeeds without SSH | Push to `main` -> `publish` -> `deploy` -> `verify` | `Outcome: deployed`, `/health` returns 200 | `08-gh-run-summary.txt` | TO VERIFY |
| E2 | Broken release triggers automatic rollback | `make-broken-release.sh` (`APP_MODE=broken`) | `deploy.sh` exits 10 (`rolled-back`), previous digest stays healthy | `08-gh-run-summary.txt` | TO VERIFY |
| E3 | Teardown removes all `lab22-` resources | Run `aws-lab/teardown.sh` | `none remaining` | `09-cleanup-verify.txt` | TO VERIFY |

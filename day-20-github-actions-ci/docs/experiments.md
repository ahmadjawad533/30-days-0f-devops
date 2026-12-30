# Day 20 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Workflow passes static security audit | Run `python3 workflow_audit.py` | `lab20-ci.yml` passes; all anti-patterns rejected | `02-workflow-audit.txt` | TO VERIFY |
| E2 | PR runs `lint`, `test`, and `package` on GitHub | Open PR to `main` | All 3 jobs pass and upload `lab20-app-package` | `08-gh-run-summary.txt` (author-run) | TO VERIFY |
| E3 | Failing test blocks PR merge | Push `make-failing-branch.sh` branch as PR | `test` job fails; branch protection blocks merge | `08-gh-run-summary.txt` (author-run) | TO VERIFY |

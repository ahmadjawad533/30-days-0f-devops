# Day 22 Anti-Patterns — NEVER APPLY THESE

1. `cancel-deploy-in-progress.yml.txt` — Cancelling an in-progress deploy (`cancel-in-progress: true` on `lab22-deploy`) can leave container state half-swapped.
2. `ssm-wildcard.json.txt` — Granting `ssm:*` on all instances without tag condition.
3. `untagged-send-command.json.txt` — Granting `ssm:SendCommand` on `instance/*` without `aws:ResourceTag/project=30days-lab22`.

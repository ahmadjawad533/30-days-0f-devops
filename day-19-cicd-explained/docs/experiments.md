# Day 19 Local CI/CD Experiments (E1–E5)

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Happy path deploys cleanly | Run `pipeline.sh` twice (`1.0.0`, `1.0.1`) | Exit 0, `/health` returns `ok` | `02-experiments.txt` | TO VERIFY |
| E2 | Failing test stops pipeline | Temporarily fail unit test, run `pipeline.sh` | Stops at stage 2 (exit 2), `current` unchanged | `02-experiments.txt` | TO VERIFY |
| E3 | Failed health check triggers automatic rollback | Run `pipeline.sh` with `FAIL_HEALTH=1` | Exit 5, `current` rolled back to healthy release | `02-experiments.txt` | TO VERIFY |
| E4 | Manual rollback restores previous release | Run `rollback.sh` | Switches symlink back and `/health` returns 200 | `02-experiments.txt` | TO VERIFY |
| E5 | Deterministic tar matches SHA-256; non-deterministic differs | Compare 2 deterministic builds vs 1 without `--mtime` | Deterministic hashes match; non-deterministic differs | `02-experiments.txt` | TO VERIFY |

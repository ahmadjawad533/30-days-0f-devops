# Unsafe CI/CD Examples — NEVER RUN THESE

1. `unpinned-rm.sh.txt` — Runs `rm -rf` without checking `realpath` under `lab-workdir`.
2. `no-health-check-deploy.sh.txt` — Switches the `current` symlink without verifying `/health` or rolling back on failure.

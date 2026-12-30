# Day 21 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Local build & non-root container works | Run `docker-lab/local-build-test.sh` | Container runs as UID 10001, `/health` returns 200 | `03-local-docker.txt` (author-run) | TO VERIFY |
| E2 | PR runs `build-test` only (no AWS) | Open PR | `build-test` passes, `publish` skipped | `08-gh-run-summary.txt` (author-run) | TO VERIFY |
| E3 | Push to `main` publishes immutable image via OIDC | Merge to `main` or `workflow_dispatch` | Image pushed by SHA, summary shows repo+SHA+digest | `08-gh-run-summary.txt` (author-run) | TO VERIFY |
| E4 | Pull by digest from ECR works with temp `DOCKER_CONFIG` | Run `docker-lab/verify-from-ecr.sh` | Pulls by digest, runs on `127.0.0.1:18210`, revision label matches | `04-ecr-verify.txt` (author-run) | TO VERIFY |

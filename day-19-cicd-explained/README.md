# Day 19: CI/CD Explained — From Manual Deployments to Automation

## Purpose

Build and run a 6-stage local CI/CD pipeline (`validate -> test -> package -> verify-artifact -> release -> atomic symlink + health check + automatic rollback`) bound to `127.0.0.1:18190`, proving deterministic builds, failing-test gates, and automatic/manual rollback.

## Cost and Safety Statement

- **Billable resources**: None (100% local on `127.0.0.1:18190`). Still, **budgets alert and do not stop spending**—keep checking AWS Billing if earlier labs were run.
- **Execution boundary**: Local-only (`no sudo`, no network beyond loopback, guarded `rm` strictly inside `lab-workdir/releases/release-*`).
- **Exposure**: Bound to `127.0.0.1:18190` only.

## Prerequisites

- `bash`, `python3` (stdlib), GNU `tar` (verified 1.35), `gzip` (verified 1.15), `flock`, `sha256sum`

## Ordered Steps

1. Read [docs/pipeline-flow.md](docs/pipeline-flow.md), [docs/definitions.md](docs/definitions.md), and [docs/deployment-strategies.md](docs/deployment-strategies.md).
2. Run `./static-checks.sh` inside `day-19-cicd-explained/`.
3. Run `./experiments/run-experiments.sh` to execute E1–E5 locally and inspect `outputs/02-experiments.txt`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` to confirm no local paths or identifiers appear.

## References

- Reproducible Builds (Archives): https://reproducible-builds.org/docs/archives/
- GNU tar Manual: https://www.gnu.org/software/tar/manual/

Article: [link TBD]

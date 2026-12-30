# Day 20: GitHub Actions — Building Your First Automated CI Pipeline

## Purpose

Create a hardened GitHub Actions CI workflow (`.github/workflows/lab20-ci.yml`) with least-privilege `contents: read` permissions, SHA-pinned `actions/*` steps, `persist-credentials: false`, Python matrix unit tests, and Day 19 deterministic artifact packaging.

## Cost and Safety Statement

- **Billable resources**: GitHub Actions runner minutes (mitigated via narrow `paths:` filters, `concurrency` cancellation, `timeout-minutes`, and short `retention-days`). No AWS resources. **Budgets alert and do not stop spending.**
- **Execution boundary**: The agent never runs `gh` or network commands; `workflow_audit.py` audits `.github/workflows/lab20-ci.yml` locally and self-tests against `anti-patterns/`.

## Prerequisites

- GitHub repository with Actions enabled
- `bash` and `python3` for local static checks

## Ordered Steps

1. Read [docs/workflow-flow.md](docs/workflow-flow.md), [docs/sha-pinning-notes.md](docs/sha-pinning-notes.md), and [docs/branch-protection-checklist.md](docs/branch-protection-checklist.md).
2. Run `./static-checks.sh` inside `day-20-github-actions-ci/`.
3. Open a PR to `main` and verify `lint`, `test`, and `package` pass on GitHub Actions.
4. Optionally run `./experiments/make-failing-branch.sh` locally (never merge) to verify branch protection blocks failing PRs.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` to confirm no tokens or emails appear.

## References

- GitHub Actions Docs: https://docs.github.com/en/actions
- Security Hardening for GitHub Actions: https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions
- Protected Branches: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches

Article: [link TBD]

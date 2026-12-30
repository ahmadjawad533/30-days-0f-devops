# GitHub Actions Anti-Patterns — NEVER APPLY THESE

1. `unpinned-action.yml.txt` — Using a mutable tag (`@v4` or `@main`) instead of a 40-hex commit SHA.
2. `write-all-permissions.yml.txt` — Using `permissions: write-all` instead of `contents: read`.
3. `pull-request-target.yml.txt` — Using `pull_request_target` with PR head checkout (exposes repo context to untrusted forks).
4. `script-injection.yml.txt` — Interpolating `${{ github.event.pull_request.title }}` directly inside `run:`.
5. `corrected-workflow.yml.txt` — Top-level `permissions: contents: read`, `persist-credentials: false`, 40-hex SHA-pinned `actions/*` actions, no event interpolation in `run:`.

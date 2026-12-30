# Day 21 Anti-Patterns — NEVER APPLY THESE

1. `top-level-id-token.yml.txt` — Setting `id-token: write` at top-level permissions instead of job level on `publish` only.
2. `wildcard-oidc-sub.yml.txt` — Using `StringLike` / `*` in `token.actions.githubusercontent.com:sub` (allows any branch or any repo to assume the role).
3. `mutable-ecr-tag.json.txt` — Setting `imageTagMutability: "MUTABLE"` on ECR repository.
4. `ecr-wildcard-push.json.txt` — Granting `ecr:*` on `Resource: "*"`.
5. `corrected-oidc-trust.json.txt` — Exact `StringEquals` on `aud` and `sub` for one repo and `refs/heads/main`.

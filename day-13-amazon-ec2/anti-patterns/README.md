# EC2 Anti-Patterns — NEVER APPLY THESE

This directory contains intentionally unsafe EC2 configurations stored as `.txt` files:

1. `open-ssh-sg.json.txt` — Opens TCP 22 (SSH) to `0.0.0.0/0` (the entire internet).
2. `secrets-in-userdata.sh.txt` — Embeds static AWS credentials inside instance user data (readable via metadata/console).
3. `imdsv1-enabled.json.txt` — Leaves `HttpTokens` as `optional`, allowing unauthenticated IMDSv1 requests.
4. `corrected-metadata.json.txt` — Enforces IMDSv2 (`HttpTokens: "required"`).

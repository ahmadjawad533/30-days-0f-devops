# TLS Modes (`LAB17_TLS_MODE`)

Reference: https://letsencrypt.org/docs/

| Mode | Certificate Source | Prerequisites | Notes | Status |
| :--- | :--- | :--- | :--- | :--- |
| `selfsigned` | Local `openssl` x509 | No domain required | Verifies Nginx TLS & Gunicorn proxy (`curl -k`) | TO VERIFY |
| `staging` | Let's Encrypt staging (`--staging`) | Domain DNS A record + `LAB17_ACCEPT_LE_TOS=yes` | Writes `tmp/state/staging-ok` on success | TO VERIFY |
| `production` | Let's Encrypt production | `tmp/state/staging-ok` MUST exist first | Refused unless staging succeeded first | TO VERIFY |

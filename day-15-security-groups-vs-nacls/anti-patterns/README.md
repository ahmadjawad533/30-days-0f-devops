# Security Group & NACL Anti-Patterns — NEVER APPLY THESE

1. `open-ssh-sg.json.txt` — Opening TCP 22 to `0.0.0.0/0`.
2. `default-sg-for-workloads.txt` — Using the VPC default security group for application instances.
3. `nacl-missing-return-rule.txt` — Allowing inbound port 8080 on a stateless NACL without allowing outbound ephemeral return traffic (`1024-65535`).
4. `nacl-deny-after-allow.txt` — Placing a `DENY` rule at a higher rule number (e.g., 120) than an `ALLOW` rule (e.g., 100); NACL evaluation stops at the first match.
5. `corrected-nacl-rules.txt` — Placing `DENY` at rule 90 before `ALLOW` at rule 100, and allowing outbound ephemeral ports `1024-65535`.

# IAM Anti-Patterns — NEVER APPLY THESE

This directory contains intentionally unsafe IAM policy examples stored as `.txt` files so they cannot be applied directly.

1. `overly-broad-allow.json.txt` — Grants `Action: "*"` on `Resource: "*"` (full admin / write-all equivalent).
2. `service-wildcard-allow.json.txt` — Grants `Action: "ec2:*"` on `Resource: "*"` when only read-only Describe calls are needed.
3. `iam-wildcard-allow.json.txt` — Grants `Action: "iam:*"` on `Resource: "*"` (privilege-escalation risk).
4. `not-action-allow.json.txt` — Uses `NotAction` in an `Allow` statement, granting everything except the excluded actions.
5. `principal-star.json.txt` — Uses `Principal: "*"` in a resource-based policy `Allow` statement without conditions.
6. `corrected-policy.json.txt` — The narrowed equivalent for this lab (`ec2:DescribeRegions` and `ec2:DescribeAvailabilityZones` on `"*"`).

Operational anti-patterns (never do these):
- Long-term IAM user access keys for workloads or daily human use when temporary credentials (IAM Identity Center or IAM roles) are available.
- Sharing a single IAM user or credentials among multiple people.
- Attaching `AdministratorAccess` to silence an `AccessDenied` error.

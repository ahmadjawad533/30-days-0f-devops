# S3 Anti-Patterns — NEVER APPLY THESE

1. `public-read-acl.json.txt` — Public-read ACL / `AllUsers` grant on a bucket or object.
2. `s3-star-policy.json.txt` — `Action: "s3:*"` on `Resource: "*"`.
3. `bpa-disabled.json.txt` — Disabling S3 Block Public Access flags (`false`).
4. `secrets-in-keys.txt` — Embedding tokens or secrets inside S3 object keys (object keys appear in logs and URLs).
5. `corrected-bucket-policy.json.txt` — All Block Public Access flags `true`, `BucketOwnerEnforced`, and TLS-only bucket policy.

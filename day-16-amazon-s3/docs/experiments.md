# Day 16 S3 Lab Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Bucket defaults & hardening | Record defaults, then enable BPA (all true) + `BucketOwnerEnforced` | All 4 BPA flags true, ACLs disabled | `01-bucket-hardening.txt` | TO VERIFY |
| E2 | Unauthenticated access denied; presigned URL works then expires | `curl` unsigned URL -> 403; presigned URL -> 200; wait past expiry -> 403 | Unsigned & expired return 403; valid presigned returns 200 | `02-presign-tests.txt` | TO VERIFY |
| E3 | TLS-only bucket policy blocks HTTP | Apply `tls-only-bucket-policy`, test `http://` vs `https://` | HTTP denied (403); HTTPS works | `03-tls-policy.txt` | TO VERIFY |
| E4 | Versioning & delete marker restore | Upload v1 & v2, delete (creates delete marker), remove marker to restore | Object restored cleanly | `04-versioning.txt` | TO VERIFY |
| E5 | Lifecycle & multipart abort | Put lifecycle config, create multipart upload, list, abort | Lifecycle applied; multipart aborted | `05-lifecycle-multipart.txt` | TO VERIFY |
| E6 | Optional prefix-reader role + explicit deny | If `LAB16_WITH_ROLE=yes`, assume `lab16-prefix-reader`, test `logs/` vs other prefix & denied key | `logs/` allowed; other prefix & explicit-deny key fail | `06-role-tests.txt` | TO VERIFY |
| E7 | Cleanup deletes all versions, markers, uploads, bucket & IAM | Use `delete_versions.py` + abort multipart + delete bucket/IAM | `none remaining` | `07-cleanup-verify.txt` | TO VERIFY |

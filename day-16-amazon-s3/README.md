# Day 16: Amazon S3 Deep Dive

## Purpose

Create a single private, versioned S3 bucket (`lab16-<hex>`) with Block Public Access, `BucketOwnerEnforced`, TLS-only bucket policy, lifecycle rules, presigned URL testing, multipart upload abort, and optional IAM prefix-reader role (`s3:prefix` + explicit deny on one key).

## Cost and Safety Statement

- **Billable resources**: S3 storage and API requests for one small bucket (tiny test objects). Read https://aws.amazon.com/s3/pricing/ before running. **Budgets alert and do not stop spending.** Check AWS Billing the next day.
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, or network commands.
- **Exposure**: Never public, never ACLs, never `--acl`, never Block Public Access `false`. Presigned URLs are kept only in variables and never printed.
- **Time box and cleanup**: `LAB16_MAX_MINUTES` is required; an `EXIT`/`INT`/`TERM` trap deletes all object versions, delete markers, multipart uploads, the bucket, and any `lab16-` IAM objects.

## Prerequisites

- Non-root AWS identity and AWS CLI: https://docs.aws.amazon.com/cli/
- `python3`, `bash`, `curl`

## Ordered Steps

1. Read [docs/s3-security-layers.md](docs/s3-security-layers.md).
2. Run `./static-checks.sh` inside `day-16-amazon-s3/`.
3. Review `s3-lab/run-s3-lab.sh` and `s3-lab/cleanup-s3-lab.sh` line by line.
4. Export `LAB16_REGION`, `LAB16_WITH_ROLE`, `LAB16_MAX_MINUTES` and run `./s3-lab/run-s3-lab.sh`.
5. Confirm `outputs/07-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

## Before You Publish

Review `outputs/` for any bucket names, account IDs, ARNs, or tokens before committing.

## References

- Amazon S3 User Guide: https://docs.aws.amazon.com/AmazonS3/latest/userguide/
- Block Public Access: https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html
- Object Ownership: https://docs.aws.amazon.com/AmazonS3/latest/userguide/about-object-ownership.html
- Versioning: https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html
- Lifecycle: https://docs.aws.amazon.com/AmazonS3/latest/userguide/object-lifecycle-mgmt.html
- Presigned URLs: https://docs.aws.amazon.com/AmazonS3/latest/userguide/ShareObjectPreSignedURL.html

Article: [link TBD]

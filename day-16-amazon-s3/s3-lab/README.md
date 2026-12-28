# Day 16 S3 Lab

Review the scripts line by line before running them. Run cleanup afterwards.

## What this lab does

Creates ONE private S3 bucket (`lab16-<random-hex>`) tagged `project=30days-lab16` (and optionally IAM role `lab16-prefix-reader` + policy `lab16-prefix-reader-policy` when `LAB16_WITH_ROLE=yes`). Uses `s3api` only (plus `aws s3 presign`), never uses ACLs, never disables Block Public Access, keeps presigned URLs only in variables, and cleans up all versions, delete markers, multipart uploads, bucket, and IAM objects.

## Running

```bash
export LAB16_REGION="us-east-1"
export LAB16_WITH_ROLE="yes"    # yes or no
export LAB16_MAX_MINUTES="15"

cd day-16-amazon-s3/s3-lab
./run-s3-lab.sh
```

If interrupted, run `./cleanup-s3-lab.sh`.

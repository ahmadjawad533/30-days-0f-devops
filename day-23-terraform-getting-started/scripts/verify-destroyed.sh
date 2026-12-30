#!/usr/bin/env bash
set -u
# Read-only verification that no lab23- S3 bucket remains.
[[ -n "${LAB23_REGION:-}" ]] || { echo "Error: LAB23_REGION required." >&2; exit 1; }
REM="$(aws s3api list-buckets --query 'Buckets[?starts_with(Name, `lab23-`)].Name' --output text 2>/dev/null || true)"
if [[ -z "${REM}" ]]; then
  echo "none remaining"
else
  echo "REMAINING: ${REM}"
fi

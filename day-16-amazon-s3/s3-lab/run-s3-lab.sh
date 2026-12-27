#!/usr/bin/env bash
set -u

# Day 16 S3 Lab: ONE private versioned bucket lab16-<hex> tagged project=30days-lab16.
# Uses s3api only (except aws s3 presign). Never prints or writes presigned URLs.
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
POLICY_DIR="${DAY_DIR}/policies"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"

TAG_KEY="project"
TAG_VALUE="30days-lab16"
ROLE_NAME="lab16-prefix-reader"
POLICY_NAME="lab16-prefix-reader-policy"
ASSUME_DURATION=900

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws python3 curl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

if [[ -z "${LAB16_REGION:-}" ]] || [[ -z "${LAB16_WITH_ROLE:-}" ]] || [[ -z "${LAB16_MAX_MINUTES:-}" ]]; then
  echo "Error: LAB16_REGION, LAB16_WITH_ROLE (yes/no), and LAB16_MAX_MINUTES must be set (no defaults)." >&2
  exit 1
fi

if [[ "${LAB16_WITH_ROLE}" != "yes" ]] && [[ "${LAB16_WITH_ROLE}" != "no" ]]; then
  echo "Error: LAB16_WITH_ROLE must be 'yes' or 'no'." >&2
  exit 1
fi

if ! [[ "${LAB16_MAX_MINUTES}" =~ ^[0-9]+$ ]] || [[ "${LAB16_MAX_MINUTES}" -lt 1 ]]; then
  echo "Error: LAB16_MAX_MINUTES must be a positive integer." >&2
  exit 1
fi

printf "This lab creates ONE private S3 bucket (and optional IAM role=%s) in %s.\n" "${LAB16_WITH_ROLE}" "${LAB16_REGION}"
printf "Type 'yes' to continue: "
read -r USER_CONFIRM
if [[ "${USER_CONFIRM}" != "yes" ]]; then
  echo "Aborted." >&2
  exit 1
fi

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
if [[ -z "${CALLER_ARN}" ]] || [[ "${CALLER_ARN}" == *":root" ]] || ! [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]]; then
  echo "Error: Invalid or root AWS caller identity." >&2
  exit 1
fi

RAND_HEX="$(python3 -c 'import secrets; print(secrets.token_hex(6))')"
BUCKET="lab16-${RAND_HEX}"
BUCKET_ARN="arn:aws:s3:::${BUCKET}"
POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"

redact_stream() {
  sed -E \
    -e "s/${BUCKET}/<redacted-bucket>/g" \
    -e 's/[0-9]{12}/<redacted-account-id>/g' \
    -e 's/(AKIA|ASIA)[A-Z0-9]{16}/<redacted-key>/g' \
    -e 's/[A-Za-z0-9+/=_-]{100,}/<redacted-token>/g' \
    -e 's/arn:aws(-[a-z]+)?:[^[:space:]"'"'"']+/<redacted-arn>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  {
    printf "# %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "$1"
}

verify_bucket_prefix() { [[ "$1" == lab16-* ]]; }

cleanup() {
  set +u
  if verify_bucket_prefix "${BUCKET}" && aws s3api head-bucket --bucket "${BUCKET}" --region "${LAB16_REGION}" 2>/dev/null; then
    for uid in $(aws s3api list-multipart-uploads --bucket "${BUCKET}" --region "${LAB16_REGION}" --query 'Uploads[].[Key,UploadId]' --output text 2>/dev/null | tr '\t' '|' || true); do
      local mkey="${uid%%|*}"
      local mup="${uid#*|}"
      [[ -n "${mkey}" ]] && [[ -n "${mup}" ]] && aws s3api abort-multipart-upload --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "${mkey}" --upload-id "${mup}" 2>/dev/null || true
    done

    aws s3api list-object-versions --bucket "${BUCKET}" --region "${LAB16_REGION}" --output json 2>/dev/null \
      | python3 "${DAY_DIR}/delete_versions.py" --bucket "${BUCKET}" 2>/dev/null \
      | while IFS= read -r batch_json; do
          [[ -n "${batch_json}" ]] && aws s3api delete-objects --bucket "${BUCKET}" --region "${LAB16_REGION}" --delete "${batch_json}" >/dev/null 2>&1 || true
        done

    aws s3api delete-bucket --bucket "${BUCKET}" --region "${LAB16_REGION}" 2>/dev/null || true
  fi

  if [[ "${LAB16_WITH_ROLE}" == "yes" ]]; then
    aws iam detach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}" 2>/dev/null || true
    aws iam delete-policy --policy-arn "${POLICY_ARN}" 2>/dev/null || true
    aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null || true
  fi
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}"
chmod 700 "${TMP_DIR}"

# --- 01: Create bucket, record defaults, enforce BPA + BucketOwnerEnforced ---
OUT_01="${OUTPUT_DIR}/01-bucket-hardening.txt"
write_header "${OUT_01}" "Day 16 Step 01: Bucket Creation and Hardening"

verify_bucket_prefix "${BUCKET}"
if [[ "${LAB16_REGION}" == "us-east-1" ]]; then
  aws s3api create-bucket --bucket "${BUCKET}" --region "${LAB16_REGION}" >/dev/null
else
  aws s3api create-bucket --bucket "${BUCKET}" --region "${LAB16_REGION}" --create-bucket-configuration "LocationConstraint=${LAB16_REGION}" >/dev/null
fi
aws s3api put-bucket-tagging --bucket "${BUCKET}" --region "${LAB16_REGION}" --tagging "TagSet=[{Key=${TAG_KEY},Value=${TAG_VALUE}}]"

{
  printf "Default PublicAccessBlock:\n"
  aws s3api get-public-access-block --bucket "${BUCKET}" --region "${LAB16_REGION}" 2>&1 || true
  aws s3api put-public-access-block --bucket "${BUCKET}" --region "${LAB16_REGION}" \
    --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
  aws s3api put-bucket-ownership-controls --bucket "${BUCKET}" --region "${LAB16_REGION}" \
    --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]'
  printf "Hardened PublicAccessBlock & OwnershipControls applied.\n"
} | redact_stream >> "${OUT_01}"

# Upload sample objects under 5 prefixes
printf "sample-data\n" > "${TMP_DIR}/sample.txt"
for pfx in logs data config archive tmp-lab; do
  aws s3api put-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "${pfx}/item.txt" --body "${TMP_DIR}/sample.txt" >/dev/null
done
printf "secret-note\n" > "${TMP_DIR}/secret.txt"
aws s3api put-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "logs/denied.txt" --body "${TMP_DIR}/secret.txt" >/dev/null

# --- 02: Unauthenticated denial & presigned URL lifecycle ---
OUT_02="${OUTPUT_DIR}/02-presign-tests.txt"
write_header "${OUT_02}" "Day 16 Step 02: Unauthenticated vs Presigned URL"
{
  printf "Unsigned GET status: "
  curl -sS -o /dev/null -w "%{http_code}\n" "https://${BUCKET}.s3.${LAB16_REGION}.amazonaws.com/logs/item.txt" || true

  PRESIGNED_URL="$(aws s3 presign "s3://${BUCKET}/logs/item.txt" --region "${LAB16_REGION}" --expires-in 5)"
  printf "Presigned GET (valid) status: "
  curl -sS -o /dev/null -w "%{http_code}\n" "${PRESIGNED_URL}" || true
  sleep 7
  printf "Presigned GET (expired) status: "
  curl -sS -o /dev/null -w "%{http_code}\n" "${PRESIGNED_URL}" || true
  unset PRESIGNED_URL
} >> "${OUT_02}"

# --- 03: TLS-only bucket policy ---
OUT_03="${OUTPUT_DIR}/03-tls-policy.txt"
write_header "${OUT_03}" "Day 16 Step 03: TLS-Only Bucket Policy"
sed -e "s|@BUCKET_ARN@|${BUCKET_ARN}|g" "${POLICY_DIR}/tls-only-bucket-policy.json.template" > "${TMP_DIR}/tls.json"
aws s3api put-bucket-policy --bucket "${BUCKET}" --region "${LAB16_REGION}" --policy "file://${TMP_DIR}/tls.json"
printf "TLS-only bucket policy applied.\n" >> "${OUT_03}"

# --- 04: Versioning & delete marker restore ---
OUT_04="${OUTPUT_DIR}/04-versioning.txt"
write_header "${OUT_04}" "Day 16 Step 04: Versioning and Delete Marker"
aws s3api put-bucket-versioning --bucket "${BUCKET}" --region "${LAB16_REGION}" --versioning-configuration "Status=Enabled"
aws s3api put-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "data/vtest.txt" --body "${TMP_DIR}/sample.txt" >/dev/null
DEL_MARKER_VID="$(aws s3api delete-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "data/vtest.txt" --query 'VersionId' --output text)"
aws s3api delete-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "data/vtest.txt" --version-id "${DEL_MARKER_VID}" >/dev/null
aws s3api head-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "data/vtest.txt" --query 'VersionId' --output text | redact_stream >> "${OUT_04}"

# --- 05: Lifecycle & multipart abort ---
OUT_05="${OUTPUT_DIR}/05-lifecycle-multipart.txt"
write_header "${OUT_05}" "Day 16 Step 05: Lifecycle and Multipart Abort"
aws s3api put-bucket-lifecycle-configuration --bucket "${BUCKET}" --region "${LAB16_REGION}" --lifecycle-configuration "file://${POLICY_DIR}/lifecycle.json.template"
UPLOAD_ID="$(aws s3api create-multipart-upload --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "archive/mp.bin" --query 'UploadId' --output text)"
aws s3api list-multipart-uploads --bucket "${BUCKET}" --region "${LAB16_REGION}" --query 'length(Uploads)' --output text >> "${OUT_05}"
aws s3api abort-multipart-upload --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "archive/mp.bin" --upload-id "${UPLOAD_ID}"
printf "Multipart upload aborted.\n" >> "${OUT_05}"

# --- 06: Optional prefix-reader role & explicit deny ---
OUT_06="${OUTPUT_DIR}/06-role-tests.txt"
write_header "${OUT_06}" "Day 16 Step 06: Optional Prefix-Reader Role"
if [[ "${LAB16_WITH_ROLE}" == "yes" ]]; then
  sed -e "s|@ACCOUNT_ID@|${ACCOUNT_ID}|g" "${POLICY_DIR}/role-trust.json.template" > "${TMP_DIR}/trust.json"
  sed -e "s|@BUCKET_ARN@|${BUCKET_ARN}|g" "${POLICY_DIR}/prefix-reader-policy.json.template" > "${TMP_DIR}/prefix.json"
  sed -e "s|@BUCKET_ARN@|${BUCKET_ARN}|g" -e "s|@DENIED_KEY@|logs/denied.txt|g" "${POLICY_DIR}/bucket-deny-one-key.json.template" > "${TMP_DIR}/deny-key.json"

  aws iam create-policy --policy-name "${POLICY_NAME}" --policy-document "file://${TMP_DIR}/prefix.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  aws iam create-role --role-name "${ROLE_NAME}" --assume-role-policy-document "file://${TMP_DIR}/trust.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  aws iam attach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}"
  aws s3api put-bucket-policy --bucket "${BUCKET}" --region "${LAB16_REGION}" --policy "file://${TMP_DIR}/deny-key.json"

  sleep 10
  CREDS="$(aws sts assume-role --role-arn "${ROLE_ARN}" --role-session-name "lab16-session" --duration-seconds "${ASSUME_DURATION}" --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text 2>/dev/null || true)"
  if [[ -n "${CREDS}" ]]; then
    (
      trap 'unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN' EXIT
      IFS=$'\t' read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<< "${CREDS}"
      export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
      unset AWS_PROFILE AWS_DEFAULT_PROFILE

      printf "List logs/ (expected success): "
      aws s3api list-objects-v2 --bucket "${BUCKET}" --region "${LAB16_REGION}" --prefix "logs/" --query 'KeyCount' --output text 2>&1 || true
      printf "List data/ (expected denied): "
      aws s3api list-objects-v2 --bucket "${BUCKET}" --region "${LAB16_REGION}" --prefix "data/" 2>&1 >/dev/null || true
      printf "Get logs/denied.txt (expected explicit deny): "
      aws s3api get-object --bucket "${BUCKET}" --region "${LAB16_REGION}" --key "logs/denied.txt" "${TMP_DIR}/out.txt" 2>&1 || true
    ) | redact_stream >> "${OUT_06}"
  fi
else
  printf "Skipped (LAB16_WITH_ROLE=no).\n" >> "${OUT_06}"
fi

# --- 07: Cleanup & verify ---
cleanup
trap - EXIT INT TERM

OUT_07="${OUTPUT_DIR}/07-cleanup-verify.txt"
write_header "${OUT_07}" "Day 16 Step 07: Cleanup Verification"
if aws s3api head-bucket --bucket "${BUCKET}" --region "${LAB16_REGION}" 2>/dev/null; then
  printf "REMAINING: bucket\n" >> "${OUT_07}"
else
  printf "Remaining lab16- bucket count: 0\nnone remaining\n" >> "${OUT_07}"
fi

echo "Day 16 S3 lab complete."

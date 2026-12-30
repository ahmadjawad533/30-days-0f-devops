#!/usr/bin/env bash
set -u

# Day 23 AWS Terraform Lab: saved plans only, non-root guard, drift test + destroy.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
LAB_DIR="${DAY_DIR}/aws-lab"
OUTPUT_DIR="${DAY_DIR}/outputs"
TF="${LAB23_TF_BIN:-terraform}"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
for cmd in aws "${TF}"; do
  command -v "${cmd}" >/dev/null 2>&1 || { echo "Error: '${cmd}' not found." >&2; exit 1; }
done
[[ -n "${LAB23_REGION:-}" ]] || { echo "Error: LAB23_REGION must be set." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

mkdir -p "${OUTPUT_DIR}" "${LAB_DIR}/tmp"
cd "${LAB_DIR}" || exit 1

"${TF}" init -input=false
"${TF}" fmt -check
"${TF}" validate
"${TF}" plan -input=false -var="aws_region=${LAB23_REGION}" -out=tfplan
"${TF}" show -no-color tfplan

printf "Review the plan above. Type 'apply-saved-plan' to apply: "
read -r CONFIRM
[[ "${CONFIRM}" == "apply-saved-plan" ]] || { rm -f tfplan; echo "Aborted."; exit 1; }

"${TF}" apply -input=false tfplan
rm -f tfplan

BUCKET="$("${TF}" output -raw bucket_name)"
OUT="${OUTPUT_DIR}/04-aws-lab.txt"
{
  printf "# Command: run-aws-lab.sh\n# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  aws s3api get-public-access-block --bucket "${BUCKET}" --region "${LAB23_REGION}"
  aws s3api get-bucket-versioning --bucket "${BUCKET}" --region "${LAB23_REGION}"

  echo "=== Drift experiment: add tag via CLI, then converge ==="
  aws s3api put-bucket-tagging --bucket "${BUCKET}" --region "${LAB23_REGION}" --tagging 'TagSet=[{Key=project,Value=30days-lab23},{Key=drift,Value=manual}]'
  "${TF}" plan -input=false -var="aws_region=${LAB23_REGION}" -out=tfplan-drift
  "${TF}" apply -input=false tfplan-drift
  rm -f tfplan-drift

  echo "=== Saved destroy plan ==="
  "${TF}" plan -destroy -input=false -var="aws_region=${LAB23_REGION}" -out=tfplan-destroy
  "${TF}" apply -input=false tfplan-destroy
  rm -f tfplan-destroy
} | sed -E 's/[0-9]{12}/<redacted-account-id>/g' > "${OUT}" 2>&1

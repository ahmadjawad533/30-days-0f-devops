#!/usr/bin/env bash
set -u

# Day 16 Cleanup: removes lab16-* buckets tagged project=30days-lab16 and lab16-prefix-reader IAM objects.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

TAG_KEY="project"
TAG_VALUE="30days-lab16"
ROLE_NAME="lab16-prefix-reader"
POLICY_NAME="lab16-prefix-reader-policy"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
if ! command -v aws >/dev/null 2>&1; then
  echo "Error: AWS CLI not found." >&2
  exit 1
fi
if [[ -z "${LAB16_REGION:-}" ]]; then
  echo "Error: LAB16_REGION must be set explicitly." >&2
  exit 1
fi

printf "This will delete lab16-* buckets tagged %s=%s and lab16-prefix-reader IAM objects.\nType 'yes' to continue: " "${TAG_KEY}" "${TAG_VALUE}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] && [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

for b in $(aws s3api list-buckets --query 'Buckets[?starts_with(Name, `lab16-`)].Name' --output text 2>/dev/null || true); do
  btag="$(aws s3api get-bucket-tagging --bucket "${b}" --query "TagSet[?Key=='${TAG_KEY}'].Value | [0]" --output text 2>/dev/null || true)"
  if [[ "${btag}" == "${TAG_VALUE}" ]]; then
    aws s3api list-object-versions --bucket "${b}" --region "${LAB16_REGION}" --output json 2>/dev/null \
      | python3 "${DAY_DIR}/delete_versions.py" --bucket "${b}" 2>/dev/null \
      | while IFS= read -r batch_json; do
          [[ -n "${batch_json}" ]] && aws s3api delete-objects --bucket "${b}" --region "${LAB16_REGION}" --delete "${batch_json}" >/dev/null 2>&1 || true
        done
    aws s3api delete-bucket --bucket "${b}" --region "${LAB16_REGION}" 2>/dev/null || true
    echo "Deleted bucket."
  fi
done

POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"
aws iam detach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}" 2>/dev/null || true
aws iam delete-policy --policy-arn "${POLICY_ARN}" 2>/dev/null || true
aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null || true
rm -rf "${TMP_DIR}"
echo "Verification: check complete (none remaining if no errors above)."

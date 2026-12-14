#!/usr/bin/env bash
set -u

# Day 12 IAM Lab Cleanup: deletes only lab12- objects tagged project=30days-lab12.
# Review this script line by line before running.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

ROLE_NAME="lab12-ec2-readonly-auditor"
POLICY_NAME="lab12-ec2-describe-az"
INLINE_POLICY_NAME="lab12-region-lock"
TAG_KEY="project"
TAG_VALUE="30days-lab12"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
  echo "AWS CLI not installed; see https://docs.aws.amazon.com/cli/" >&2
  exit 1
fi

printf "This will delete lab12- IAM objects tagged %s=%s.\n" "${TAG_KEY}" "${TAG_VALUE}"
printf "Type 'yes' to continue: "
read -r USER_CONFIRM
if [[ "${USER_CONFIRM}" != "yes" ]]; then
  echo "Aborted." >&2
  exit 1
fi

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
if [[ -z "${CALLER_ARN}" ]] || [[ "${CALLER_ARN}" == *":root" ]] || ! [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]]; then
  echo "Error: Invalid or root caller identity." >&2
  exit 1
fi

POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"

verify_prefix() {
  local name="$1"
  [[ "${name}" == lab12-* ]]
}

verify_role_tag() {
  local role="$1"
  local tag_val
  tag_val="$(aws iam list-role-tags --role-name "${role}" --query "Tags[?Key=='${TAG_KEY}'].Value | [0]" --output text 2>/dev/null || true)"
  [[ "${tag_val}" == "${TAG_VALUE}" ]]
}

verify_policy_tag() {
  local pol_arn="$1"
  local tag_val
  tag_val="$(aws iam list-policy-tags --policy-arn "${pol_arn}" --query "Tags[?Key=='${TAG_KEY}'].Value | [0]" --output text 2>/dev/null || true)"
  [[ "${tag_val}" == "${TAG_VALUE}" ]]
}

cleanup_inline_policy() {
  local role="$1"
  local inline_name="$2"
  verify_prefix "${role}" && verify_prefix "${inline_name}" || return 1
  if aws iam get-role-policy --role-name "${role}" --policy-name "${inline_name}" >/dev/null 2>&1; then
    verify_role_tag "${role}" || { echo "Tag mismatch on ${role}; skipping inline delete." >&2; return 1; }
    aws iam delete-role-policy --role-name "${role}" --policy-name "${inline_name}"
    echo "Removed inline policy: ${inline_name}"
  else
    echo "Left alone (not present): ${inline_name}"
  fi
}

cleanup_managed_policy() {
  local role="$1"
  local pol_name="$2"
  local pol_arn="$3"
  verify_prefix "${role}" && verify_prefix "${pol_name}" || return 1
  if aws iam get-policy --policy-arn "${pol_arn}" >/dev/null 2>&1; then
    verify_policy_tag "${pol_arn}" || { echo "Tag mismatch on ${pol_name}; skipping." >&2; return 1; }
    local other_entities
    other_entities="$(aws iam list-entities-for-policy --policy-arn "${pol_arn}" --query '[PolicyUsers[].UserName,PolicyGroups[].GroupName,PolicyRoles[].RoleName]' --output text | tr '\t' '\n' | grep -v "^$" | grep -v "^${ROLE_NAME}$" || true)"
    if [[ -n "${other_entities}" ]]; then
      echo "Aborting policy deletion: non-lab12 entities still attached." >&2
      return 1
    fi
    aws iam detach-role-policy --role-name "${role}" --policy-arn "${pol_arn}" 2>/dev/null || true
    aws iam delete-policy --policy-arn "${pol_arn}"
    echo "Detached and deleted managed policy: ${pol_name}"
  else
    echo "Left alone (not present): ${pol_name}"
  fi
}

cleanup_role() {
  local role="$1"
  verify_prefix "${role}" || return 1
  if aws iam get-role --role-name "${role}" >/dev/null 2>&1; then
    verify_role_tag "${role}" || { echo "Tag mismatch on ${role}; skipping." >&2; return 1; }
    aws iam delete-role --role-name "${role}"
    echo "Deleted role: ${role}"
  else
    echo "Left alone (not present): ${role}"
  fi
}

cleanup_inline_policy "${ROLE_NAME}" "${INLINE_POLICY_NAME}"
cleanup_managed_policy "${ROLE_NAME}" "${POLICY_NAME}" "${POLICY_ARN}"
cleanup_role "${ROLE_NAME}"

if [[ -d "${TMP_DIR}" ]]; then
  rm -rf "${TMP_DIR}"
  echo "Removed tmp directory: ${TMP_DIR}"
fi

REMAINING=()
aws iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1 && REMAINING+=("${ROLE_NAME}")
aws iam get-policy --policy-arn "${POLICY_ARN}" >/dev/null 2>&1 && REMAINING+=("${POLICY_NAME}")

if [[ ${#REMAINING[@]} -eq 0 ]]; then
  echo "Verification: 0 remaining (none remaining)"
else
  echo "Verification: ${#REMAINING[@]} remaining — REMAINING: ${REMAINING[*]}"
fi

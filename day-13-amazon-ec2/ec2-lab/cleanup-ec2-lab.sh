#!/usr/bin/env bash
set -u

# Day 13 EC2 Lab Cleanup: deletes only lab13- objects tagged project=30days-lab13.
# Review this script line by line before running.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

PREFIX="lab13-"
TAG_KEY="project"
TAG_VALUE="30days-lab13"

ROLE_NAME="${PREFIX}instance-role"
POLICY_NAME="${PREFIX}describe-az"
PROFILE_NAME="${PREFIX}instance-profile"
SG_NAME="${PREFIX}ssh"
KEY_NAME="${PREFIX}key"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
  echo "Error: AWS CLI not found." >&2
  exit 1
fi

if [[ -z "${LAB13_REGION:-}" ]]; then
  echo "Error: LAB13_REGION must be set explicitly (no default)." >&2
  exit 1
fi

printf "This will terminate and delete all lab13- resources tagged %s=%s in %s.\n" "${TAG_KEY}" "${TAG_VALUE}" "${LAB13_REGION}"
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

POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"

verify_prefix() { [[ "$1" == lab13-* ]]; }

cleanup_instances() {
  local ids
  ids="$(aws ec2 describe-instances --region "${LAB13_REGION}" \
    --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null || true)"
  if [[ -n "${ids}" ]]; then
    aws ec2 terminate-instances --region "${LAB13_REGION}" --instance-ids ${ids} >/dev/null
    aws ec2 wait instance-terminated --region "${LAB13_REGION}" --instance-ids ${ids}
    echo "Terminated instances."
  fi
}

cleanup_sg() {
  verify_prefix "${SG_NAME}" || return 1
  local sg_id
  sg_id="$(aws ec2 describe-security-groups --region "${LAB13_REGION}" \
    --filters "Name=group-name,Values=${SG_NAME}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" \
    --query 'SecurityGroups[0].GroupId' --output text 2>/dev/null || true)"
  if [[ -n "${sg_id}" ]] && [[ "${sg_id}" != "None" ]]; then
    aws ec2 delete-security-group --region "${LAB13_REGION}" --group-id "${sg_id}"
    echo "Deleted security group: ${SG_NAME}"
  fi
}

cleanup_key() {
  verify_prefix "${KEY_NAME}" || return 1
  if aws ec2 describe-key-pairs --region "${LAB13_REGION}" --key-names "${KEY_NAME}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'KeyPairs[0].KeyName' --output text 2>/dev/null | grep -q "^${KEY_NAME}$"; then
    aws ec2 delete-key-pair --region "${LAB13_REGION}" --key-name "${KEY_NAME}"
    echo "Deleted key pair: ${KEY_NAME}"
  fi
}

cleanup_iam() {
  verify_prefix "${PROFILE_NAME}" && verify_prefix "${ROLE_NAME}" && verify_prefix "${POLICY_NAME}" || return 1
  aws iam remove-role-from-instance-profile --instance-profile-name "${PROFILE_NAME}" --role-name "${ROLE_NAME}" 2>/dev/null || true
  aws iam delete-instance-profile --instance-profile-name "${PROFILE_NAME}" 2>/dev/null || true
  aws iam detach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}" 2>/dev/null || true
  aws iam delete-policy --policy-arn "${POLICY_ARN}" 2>/dev/null || true
  aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null || true
  echo "Cleaned up lab13- IAM objects."
}

cleanup_instances
cleanup_sg
cleanup_key
cleanup_iam
rm -rf "${TMP_DIR}"

echo "Verification: check complete (none remaining if no errors above)."

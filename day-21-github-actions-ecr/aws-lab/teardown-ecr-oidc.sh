#!/usr/bin/env bash
set -u

# Day 21 AWS Teardown: deletes lab21-app, lab21-ecr-push-policy, lab21-gha-ecr-push.
# Deletes OIDC provider ONLY if created by this lab AND LAB21_DELETE_OIDC=yes AND typed "delete-oidc-provider".

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
STATE_DIR="${DAY_DIR}/tmp/state"

REPO_NAME="lab21-app"
ROLE_NAME="lab21-gha-ecr-push"
POLICY_NAME="lab21-ecr-push-policy"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI not found." >&2; exit 1; }
[[ -n "${LAB21_REGION:-}" ]] || { echo "Error: LAB21_REGION must be set." >&2; exit 1; }

printf "This will delete ECR repo %s and IAM objects %s / %s in %s.\nType 'yes' to continue: " "${REPO_NAME}" "${ROLE_NAME}" "${POLICY_NAME}" "${LAB21_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] && [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"
OIDC_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"

aws ecr delete-repository --region "${LAB21_REGION}" --repository-name "${REPO_NAME}" --force 2>/dev/null || true
aws iam detach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}" 2>/dev/null || true
aws iam delete-policy --policy-arn "${POLICY_ARN}" 2>/dev/null || true
aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null || true

if [[ -f "${STATE_DIR}/oidc-created-by-lab21" ]] && [[ "${LAB21_DELETE_OIDC:-no}" == "yes" ]]; then
  printf "Type 'delete-oidc-provider' to confirm deleting the GitHub OIDC provider: "
  read -r OIDC_CONFIRM
  if [[ "${OIDC_CONFIRM}" == "delete-oidc-provider" ]]; then
    aws iam delete-open-id-connect-provider --open-id-connect-provider-arn "${OIDC_ARN}" 2>/dev/null || true
    rm -f "${STATE_DIR}/oidc-created-by-lab21"
    echo "Deleted OIDC provider."
  fi
fi

echo "Day 21 teardown complete."

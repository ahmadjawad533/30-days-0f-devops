#!/usr/bin/env bash
set -u

# Day 21 AWS Setup: creates ECR repo lab21-app (IMMUTABLE + scanOnPush + lifecycle),
# lab21-ecr-push-policy, lab21-gha-ecr-push, and GitHub OIDC provider ONLY if absent.
# Review line by line before running.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"
STATE_DIR="${TMP_DIR}/state"

TAG_KEY="project"
TAG_VALUE="30days-lab21"
REPO_NAME="lab21-app"
ROLE_NAME="lab21-gha-ecr-push"
POLICY_NAME="lab21-ecr-push-policy"
OIDC_URL="https://token.actions.githubusercontent.com"
OIDC_THUMBPRINT="6938fd4d98bab03faadb97b34396831e3780aea1"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
for cmd in aws python3; do
  command -v "${cmd}" >/dev/null 2>&1 || { echo "Error: '${cmd}' not found." >&2; exit 1; }
done

for var in LAB21_REGION LAB21_GH_OWNER LAB21_GH_REPO LAB21_KEEP_COUNT; do
  if [[ -z "${!var:-}" ]]; then
    echo "Error: ${var} must be set explicitly (no defaults)." >&2
    exit 1
  fi
done

printf "This creates ECR repo %s and OIDC IAM role %s in %s.\nType 'yes' to continue: " "${REPO_NAME}" "${ROLE_NAME}" "${LAB21_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] && [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

mkdir -p "${TMP_DIR}" "${STATE_DIR}"
chmod 700 "${TMP_DIR}"

OIDC_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "${OIDC_ARN}" >/dev/null 2>&1; then
  aws iam create-open-id-connect-provider \
    --url "${OIDC_URL}" \
    --client-id-list "sts.amazonaws.com" \
    --thumbprint-list "${OIDC_THUMBPRINT}" \
    --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  touch "${STATE_DIR}/oidc-created-by-lab21"
fi

ECR_ARN="$(aws ecr create-repository --region "${LAB21_REGION}" \
  --repository-name "${REPO_NAME}" \
  --image-tag-mutability IMMUTABLE \
  --image-scanning-configuration scanOnPush=true \
  --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" \
  --query 'repository.repositoryArn' --output text)"

python3 "${DAY_DIR}/render_templates.py" \
  --oidc-arn "${OIDC_ARN}" \
  --ecr-arn "${ECR_ARN}" \
  --owner "${LAB21_GH_OWNER}" \
  --repo "${LAB21_GH_REPO}" \
  --keep-count "${LAB21_KEEP_COUNT}" \
  --out-dir "${TMP_DIR}/rendered"

aws ecr put-lifecycle-policy --region "${LAB21_REGION}" --repository-name "${REPO_NAME}" --lifecycle-policy-text "file://${TMP_DIR}/rendered/lifecycle.json" >/dev/null
POLICY_ARN="$(aws iam create-policy --policy-name "${POLICY_NAME}" --policy-document "file://${TMP_DIR}/rendered/ecr-push.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Policy.Arn' --output text)"
ROLE_ARN="$(aws iam create-role --role-name "${ROLE_NAME}" --assume-role-policy-document "file://${TMP_DIR}/rendered/oidc-trust.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Role.Arn' --output text)"
aws iam attach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}"

rm -rf "${TMP_DIR}/rendered"
printf "Setup complete. Set GitHub variable AWS_ROLE_ARN to (tty only):\n%s\n" "${ROLE_ARN}" > /dev/tty

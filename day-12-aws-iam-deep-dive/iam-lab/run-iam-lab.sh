#!/usr/bin/env bash
set -u

# Day 12 IAM Lab: creates IAM objects only (lab12-* tagged project=30days-lab12).
# Run only with a NON-ROOT identity. Review this script line by line before running.
# NEVER enable shell tracing. NEVER print or write temporary credentials, account IDs, or ARNs.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
POLICY_DIR="${DAY_DIR}/policies"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"

ROLE_NAME="lab12-ec2-readonly-auditor"
POLICY_NAME="lab12-ec2-describe-az"
INLINE_POLICY_NAME="lab12-region-lock"
TAG_KEY="project"
TAG_VALUE="30days-lab12"
ASSUME_ROLE_DURATION=900

# --- Pre-flight guards ---
if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
  echo "AWS CLI not installed; see https://docs.aws.amazon.com/cli/" >&2
  exit 1
fi

if [[ -z "${LAB12_REGION:-}" ]]; then
  echo "Error: LAB12_REGION must be set explicitly (no default)." >&2
  exit 1
fi

if [[ -z "${LAB12_MAX_MINUTES:-}" ]] || ! [[ "${LAB12_MAX_MINUTES}" =~ ^[0-9]+$ ]] || [[ "${LAB12_MAX_MINUTES}" -lt 1 ]]; then
  echo "Error: LAB12_MAX_MINUTES must be set to a positive integer (wall-clock deadline)." >&2
  exit 1
fi

DEADLINE_EPOCH=$(( $(date +%s) + LAB12_MAX_MINUTES * 60 ))

check_deadline() {
  if [[ $(date +%s) -ge $DEADLINE_EPOCH ]]; then
    echo "Error: Wall-clock deadline (${LAB12_MAX_MINUTES} minutes) reached." >&2
    return 1
  fi
  return 0
}

printf "This lab will create temporary lab12- IAM objects in your AWS account.\n"
printf "Type 'yes' to continue: "
read -r USER_CONFIRM
if [[ "${USER_CONFIRM}" != "yes" ]]; then
  echo "Aborted: confirmation 'yes' not received." >&2
  exit 1
fi

# --- Caller identity guard (never write raw ARN or Account ID to disk) ---
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"

if [[ -z "${CALLER_ARN}" ]] || [[ -z "${ACCOUNT_ID}" ]]; then
  echo "Error: Unable to determine AWS caller identity." >&2
  exit 1
fi

if [[ "${CALLER_ARN}" == *":root" ]]; then
  echo "Error: Root credentials must not be used. Configure a non-root identity first." >&2
  exit 1
fi

if [[ "${CALLER_ARN}" == *":assumed-role/lab12-"* ]]; then
  echo "Error: Caller is already an assumed lab12- role." >&2
  exit 1
fi

if ! [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]]; then
  echo "Error: Unexpected account ID format." >&2
  exit 1
fi

ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"
POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"

# --- Name guard: ensure lab12- objects do not already exist ---
if aws iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1; then
  echo "Error: Role ${ROLE_NAME} already exists. Run cleanup-iam-lab.sh first." >&2
  exit 1
fi
if aws iam get-policy --policy-arn "${POLICY_ARN}" >/dev/null 2>&1; then
  echo "Error: Policy ${POLICY_NAME} already exists. Run cleanup-iam-lab.sh first." >&2
  exit 1
fi

# --- Redaction filter ---
redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<redacted-account-id>/g' \
    -e 's/(AKIA|ASIA)[A-Z0-9]{16}/<redacted-key>/g' \
    -e 's/[A-Za-z0-9+/=_-]{100,}/<redacted-token>/g' \
    -e 's/arn:aws(-[a-z]+)?:[^:]*:[^:]*:[^:]*:(user|role|assumed-role|federated-user)\/(lab12-[A-Za-z0-9+=,.@_-]+)/arn:aws\1:iam::<redacted-account-id>:\2\/\3/g' \
    -e 's/arn:aws(-[a-z]+)?:[^[:space:]"'"'"']+/<redacted-arn>/g' \
    -e 's/\b(vpc|subnet|i|sg|vol|snap|ami)-[0-9a-f]{8,17}\b/<redacted-resource-id>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  local outfile="$1"
  local title="$2"
  {
    printf "# %s\n" "${title}"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "${outfile}"
}

# --- Guarded prefix & tag verification helpers ---
verify_prefix() {
  local name="$1"
  if [[ "${name}" != lab12-* ]]; then
    echo "Error: Refusing operation on '${name}' without lab12- prefix." >&2
    return 1
  fi
  return 0
}

verify_role_tag() {
  local role="$1"
  local tag_val
  tag_val="$(aws iam list-role-tags --role-name "${role}" --query "Tags[?Key=='${TAG_KEY}'].Value | [0]" --output text 2>/dev/null || true)"
  if [[ "${tag_val}" != "${TAG_VALUE}" ]]; then
    echo "Error: Role '${role}' is missing required tag ${TAG_KEY}=${TAG_VALUE}." >&2
    return 1
  fi
  return 0
}

verify_policy_tag() {
  local pol_arn="$1"
  local tag_val
  tag_val="$(aws iam list-policy-tags --policy-arn "${pol_arn}" --query "Tags[?Key=='${TAG_KEY}'].Value | [0]" --output text 2>/dev/null || true)"
  if [[ "${tag_val}" != "${TAG_VALUE}" ]]; then
    echo "Error: Policy '${pol_arn}' is missing required tag ${TAG_KEY}=${TAG_VALUE}." >&2
    return 1
  fi
  return 0
}

# --- Guarded mutating helpers ---
guarded_create_policy() {
  local pol_name="$1"
  local doc_path="$2"
  verify_prefix "${pol_name}" || return 1
  aws iam create-policy \
    --policy-name "${pol_name}" \
    --policy-document "file://${doc_path}" \
    --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
}

guarded_create_role() {
  local role="$1"
  local trust_path="$2"
  verify_prefix "${role}" || return 1
  aws iam create-role \
    --role-name "${role}" \
    --assume-role-policy-document "file://${trust_path}" \
    --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
}

guarded_attach_role_policy() {
  local role="$1"
  local pol_arn="$2"
  verify_prefix "${role}" || return 1
  verify_role_tag "${role}" || return 1
  verify_policy_tag "${pol_arn}" || return 1
  aws iam attach-role-policy --role-name "${role}" --policy-arn "${pol_arn}"
}

guarded_put_role_policy() {
  local role="$1"
  local inline_name="$2"
  local doc_path="$3"
  verify_prefix "${role}" || return 1
  verify_prefix "${inline_name}" || return 1
  verify_role_tag "${role}" || return 1
  aws iam put-role-policy \
    --role-name "${role}" \
    --policy-name "${inline_name}" \
    --policy-document "file://${doc_path}"
}

guarded_delete_role_policy() {
  local role="$1"
  local inline_name="$2"
  verify_prefix "${role}" || return 1
  verify_prefix "${inline_name}" || return 1
  verify_role_tag "${role}" || return 1
  aws iam delete-role-policy --role-name "${role}" --policy-name "${inline_name}" 2>/dev/null || true
}

guarded_detach_and_delete_policy() {
  local role="$1"
  local pol_name="$2"
  local pol_arn="$3"
  verify_prefix "${role}" || return 1
  verify_prefix "${pol_name}" || return 1
  if aws iam get-policy --policy-arn "${pol_arn}" >/dev/null 2>&1; then
    verify_policy_tag "${pol_arn}" || return 1
    aws iam detach-role-policy --role-name "${role}" --policy-arn "${pol_arn}" 2>/dev/null || true
    aws iam delete-policy --policy-arn "${pol_arn}" 2>/dev/null || true
  fi
}

guarded_delete_role() {
  local role="$1"
  verify_prefix "${role}" || return 1
  if aws iam get-role --role-name "${role}" >/dev/null 2>&1; then
    verify_role_tag "${role}" || return 1
    aws iam delete-role --role-name "${role}" 2>/dev/null || true
  fi
}

# --- Cleanup & verification ---
cleanup() {
  set +u
  guarded_delete_role_policy "${ROLE_NAME}" "${INLINE_POLICY_NAME}"
  guarded_detach_and_delete_policy "${ROLE_NAME}" "${POLICY_NAME}" "${POLICY_ARN}"
  guarded_delete_role "${ROLE_NAME}"
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}"
chmod 700 "${TMP_DIR}"

# --- Render templates into tmp/ (mode 600) ---
TRUST_RENDERED="${TMP_DIR}/trust-policy.json"
ALLOW_RENDERED="${TMP_DIR}/ec2-describe-az.json"
DENY_RENDERED="${TMP_DIR}/region-lock-deny.json"

sed -e "s/@ACCOUNT_ID@/${ACCOUNT_ID}/g" "${POLICY_DIR}/trust-policy.json.template" > "${TRUST_RENDERED}"
cp "${POLICY_DIR}/ec2-describe-az.json.template" "${ALLOW_RENDERED}"
sed -e "s/@LAB_REGION@/${LAB12_REGION}/g" "${POLICY_DIR}/region-lock-deny.json.template" > "${DENY_RENDERED}"
chmod 600 "${TRUST_RENDERED}" "${ALLOW_RENDERED}" "${DENY_RENDERED}"

if grep -q "@" "${TRUST_RENDERED}" "${ALLOW_RENDERED}" "${DENY_RENDERED}"; then
  echo "Error: Unresolved @ placeholder found in rendered policy." >&2
  exit 1
fi

# --- 01: Versions and caller type ---
OUT_01="${OUTPUT_DIR}/01-caller-and-version.txt"
write_header "${OUT_01}" "Day 12 Step 01: CLI Version and Caller Type"
{
  aws --version 2>&1
  printf "caller type: not root\n"
  printf "account id: <redacted-account-id>\n"
} | redact_stream >> "${OUT_01}"

# --- 02: Create managed policy ---
OUT_02="${OUTPUT_DIR}/02-create-policy.txt"
write_header "${OUT_02}" "Day 12 Step 02: Create Managed Policy"
guarded_create_policy "${POLICY_NAME}" "${ALLOW_RENDERED}"
printf "Created managed policy: %s (tag: %s=%s)\n" "${POLICY_NAME}" "${TAG_KEY}" "${TAG_VALUE}" >> "${OUT_02}"

# --- 03: Create role & attach policy ---
OUT_03="${OUTPUT_DIR}/03-create-role.txt"
write_header "${OUT_03}" "Day 12 Step 03: Create Role and Attach Policy"
guarded_create_role "${ROLE_NAME}" "${TRUST_RENDERED}"
guarded_attach_role_policy "${ROLE_NAME}" "${POLICY_ARN}"
{
  printf "Attached policies:\n"
  aws iam list-attached-role-policies --role-name "${ROLE_NAME}" --query 'AttachedPolicies[].PolicyName' --output text
  printf "\nTrust policy:\n"
  aws iam get-role --role-name "${ROLE_NAME}" --query 'Role.AssumeRolePolicyDocument' --output json
} | redact_stream >> "${OUT_03}"

# --- 04: Propagation wait + AssumeRole tests ---
OUT_04="${OUTPUT_DIR}/04-assume-role-tests.txt"
write_header "${OUT_04}" "Day 12 Step 04: AssumeRole and Permission Tests"

CREDS_OUT=""
while check_deadline; do
  if CREDS_OUT="$(aws sts assume-role \
    --role-arn "${ROLE_ARN}" \
    --role-session-name "lab12-session" \
    --duration-seconds "${ASSUME_ROLE_DURATION}" \
    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
    --output text 2>/dev/null)"; then
    break
  fi
  sleep 3
done

if [[ -z "${CREDS_OUT}" ]]; then
  printf "Error: Timed out waiting to assume role %s.\n" "${ROLE_NAME}" >> "${OUT_04}"
  exit 1
fi

# Note: AWS CLI credential precedence places environment variables above shared profile files.
(
  trap 'unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN' EXIT
  IFS=$'\t' read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<< "${CREDS_OUT}"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  unset AWS_PROFILE AWS_DEFAULT_PROFILE

  ASSUMED_ARN="$(aws sts get-caller-identity --query Arn --output text 2>&1 || true)"
  if [[ "${ASSUMED_ARN}" == *":assumed-role/${ROLE_NAME}/"* ]]; then
    printf "caller type: assumed role (%s)\n\n" "${ROLE_NAME}"
  else
    printf "caller type: unexpected\n\n"
  fi

  printf "--- ec2 describe-availability-zones (expected success) ---\n"
  aws ec2 describe-availability-zones --region "${LAB12_REGION}" --query 'AvailabilityZones[].[ZoneName,ZoneId,State]' --output text 2>&1 || true

  printf "\n--- ec2 describe-instances (expected denial) ---\n"
  aws ec2 describe-instances --region "${LAB12_REGION}" 2>&1 >/dev/null || true

  printf "\n--- iam list-roles (expected denial) ---\n"
  aws iam list-roles 2>&1 >/dev/null || true
) | redact_stream >> "${OUT_04}"
unset CREDS_OUT

# --- 05: IAM Policy Simulator ---
OUT_05="${OUTPUT_DIR}/05-policy-simulator.txt"
write_header "${OUT_05}" "Day 12 Step 05: IAM Policy Simulator"
{
  aws iam simulate-principal-policy \
    --policy-source-arn "${ROLE_ARN}" \
    --action-names ec2:DescribeAvailabilityZones ec2:DescribeInstances ec2:RunInstances \
    --query 'EvaluationResults[].[EvalActionName,EvalDecision]' \
    --output text 2>&1 || true
} | redact_stream >> "${OUT_05}"

# --- 06: Explicit deny (region-lock) ---
OUT_06="${OUTPUT_DIR}/06-explicit-deny.txt"
write_header "${OUT_06}" "Day 12 Step 06: Explicit Deny Region Lock"
guarded_put_role_policy "${ROLE_NAME}" "${INLINE_POLICY_NAME}" "${DENY_RENDERED}"

SECOND_REGION="$(aws ec2 describe-regions --filters "Name=opt-in-status,Values=opt-in-not-required" --query 'Regions[].RegionName' --output text 2>/dev/null | tr '\t' '\n' | grep -v "^${LAB12_REGION}$" | head -n 1 || true)"

if [[ -z "${SECOND_REGION}" ]]; then
  printf "Could not determine a second non-opt-in Region.\n" >> "${OUT_06}"
else
  # Bounded propagation retry for inline policy
  DENY_OBSERVED=""
  CREDS_OUT=""
  CREDS_OUT="$(aws sts assume-role \
    --role-arn "${ROLE_ARN}" \
    --role-session-name "lab12-deny-test" \
    --duration-seconds "${ASSUME_ROLE_DURATION}" \
    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
    --output text 2>/dev/null || true)"

  if [[ -n "${CREDS_OUT}" ]]; then
    (
      trap 'unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN' EXIT
      IFS=$'\t' read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<< "${CREDS_OUT}"
      export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
      unset AWS_PROFILE AWS_DEFAULT_PROFILE

      printf "--- Allowed Region (%s) ---\n" "${LAB12_REGION}"
      aws ec2 describe-availability-zones --region "${LAB12_REGION}" --query 'AvailabilityZones[].[ZoneName,ZoneId,State]' --output text 2>&1 || true

      printf "\n--- Second Region (%s, expected explicit deny) ---\n" "${SECOND_REGION}"
      while check_deadline; do
        DENY_OUTPUT="$(aws ec2 describe-availability-zones --region "${SECOND_REGION}" 2>&1 >/dev/null || true)"
        if echo "${DENY_OUTPUT}" | grep -qi "explicit deny"; then
          printf "%s\n" "${DENY_OUTPUT}"
          DENY_OBSERVED="yes"
          break
        fi
        sleep 3
      done
      if [[ -z "${DENY_OBSERVED}" ]]; then
        printf "%s\n" "${DENY_OUTPUT:-Timed out waiting for explicit deny}"
      fi
    ) | redact_stream >> "${OUT_06}"
    unset CREDS_OUT
  fi
fi

# --- 07: Access Analyzer validate-policy (optional) ---
OUT_07="${OUTPUT_DIR}/07-validate-policy.txt"
write_header "${OUT_07}" "Day 12 Step 07: Access Analyzer Policy Validation"
if VALIDATE_OUT="$(aws accessanalyzer validate-policy --policy-type IDENTITY_POLICY --policy-document "file://${ALLOW_RENDERED}" --query 'findings[].[issueCode,findingType,learnMoreLink]' --output text 2>&1)"; then
  printf "%s\n" "${VALIDATE_OUT}" | redact_stream >> "${OUT_07}"
else
  printf "skipped: %s\n" "${VALIDATE_OUT}" | redact_stream >> "${OUT_07}"
fi

# --- 08: Cleanup and final read-only verification ---
cleanup
trap - EXIT INT TERM

OUT_08="${OUTPUT_DIR}/08-cleanup-verify.txt"
write_header "${OUT_08}" "Day 12 Step 08: Cleanup Verification"
REMAINING=()
if aws iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1; then
  REMAINING+=("${ROLE_NAME}")
fi
if aws iam get-policy --policy-arn "${POLICY_ARN}" >/dev/null 2>&1; then
  REMAINING+=("${POLICY_NAME}")
fi

if [[ ${#REMAINING[@]} -eq 0 ]]; then
  printf "Remaining lab12- objects count: 0\nnone remaining\n" >> "${OUT_08}"
else
  printf "Remaining lab12- objects count: %d\nREMAINING: %s\n" "${#REMAINING[@]}" "${REMAINING[*]}" >> "${OUT_08}"
fi

for f in "${OUT_01}" "${OUT_02}" "${OUT_03}" "${OUT_04}" "${OUT_05}" "${OUT_06}" "${OUT_07}" "${OUT_08}"; do
  printf "\nNote: Temporary STS credentials expire automatically after %s seconds.\n" "${ASSUME_ROLE_DURATION}" >> "${f}"
done

echo "Day 12 IAM lab complete. Review outputs/ before committing."

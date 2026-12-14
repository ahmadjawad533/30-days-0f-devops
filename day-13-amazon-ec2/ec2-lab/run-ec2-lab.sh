#!/usr/bin/env bash
set -u

# Day 13 EC2 Lab: launches ONE billable EC2 instance (lab13-* tagged project=30days-lab13).
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
POLICY_DIR="${DAY_DIR}/policies"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"
TMP_SSH_DIR="${TMP_DIR}/ssh"

PREFIX="lab13-"
TAG_KEY="project"
TAG_VALUE="30days-lab13"

ROLE_NAME="${PREFIX}instance-role"
POLICY_NAME="${PREFIX}describe-az"
PROFILE_NAME="${PREFIX}instance-profile"
SG_NAME="${PREFIX}ssh"
KEY_NAME="${PREFIX}key"
INSTANCE_NAME="${PREFIX}al2023"
SSH_USER="ec2-user"

# --- Pre-flight guards ---
if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws ssh ssh-keygen; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

if [[ -z "${LAB13_REGION:-}" ]] || [[ -z "${LAB13_INSTANCE_TYPE:-}" ]] || [[ -z "${LAB13_ARCH:-}" ]] || [[ -z "${LAB13_SSH_CIDR:-}" ]]; then
  echo "Error: LAB13_REGION, LAB13_INSTANCE_TYPE, LAB13_ARCH, and LAB13_SSH_CIDR must all be set (no defaults)." >&2
  exit 1
fi

if [[ "${LAB13_ARCH}" != "x86_64" ]] && [[ "${LAB13_ARCH}" != "arm64" ]]; then
  echo "Error: LAB13_ARCH must be 'x86_64' or 'arm64'." >&2
  exit 1
fi

if [[ "${LAB13_SSH_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB13_SSH_CIDR}" == "::/0" ]] || ! [[ "${LAB13_SSH_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: LAB13_SSH_CIDR must be a single IPv4 /32 CIDR (e.g. 203.0.113.10/32)." >&2
  exit 1
fi

if [[ -z "${LAB13_MAX_MINUTES:-}" ]] || ! [[ "${LAB13_MAX_MINUTES}" =~ ^[0-9]+$ ]] || [[ "${LAB13_MAX_MINUTES}" -lt 1 ]]; then
  echo "Error: LAB13_MAX_MINUTES must be a positive integer." >&2
  exit 1
fi

DEADLINE_EPOCH=$(( $(date +%s) + LAB13_MAX_MINUTES * 60 ))
check_deadline() {
  if [[ $(date +%s) -ge $DEADLINE_EPOCH ]]; then
    echo "Error: Wall-clock deadline (${LAB13_MAX_MINUTES} minutes) reached." >&2
    return 1
  fi
  return 0
}

printf "WARNING: This lab creates BILLABLE EC2 resources in %s (%s).\n" "${LAB13_REGION}" "${LAB13_INSTANCE_TYPE}"
printf "Type 'yes' to continue: "
read -r USER_CONFIRM
if [[ "${USER_CONFIRM}" != "yes" ]]; then
  echo "Aborted." >&2
  exit 1
fi

# --- Caller identity guard ---
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
if [[ -z "${CALLER_ARN}" ]] || [[ "${CALLER_ARN}" == *":root" ]] || ! [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]]; then
  echo "Error: Invalid or root AWS caller identity." >&2
  exit 1
fi

POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/${POLICY_NAME}"
SSM_AMI_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB13_ARCH}"

# --- Redaction filter ---
redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<redacted-account-id>/g' \
    -e 's/(AKIA|ASIA)[A-Z0-9]{16}/<redacted-key>/g' \
    -e 's/[A-Za-z0-9+/=_-]{100,}/<redacted-token>/g' \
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

verify_prefix() {
  [[ "$1" == lab13-* ]]
}

# --- Tracked IDs for cleanup ---
INSTANCE_ID=""
ROOT_VOL_ID=""
SG_ID=""

# --- Guarded create/delete helpers ---
guarded_create_iam() {
  verify_prefix "${POLICY_NAME}" && verify_prefix "${ROLE_NAME}" && verify_prefix "${PROFILE_NAME}" || return 1
  aws iam create-policy --policy-name "${POLICY_NAME}" --policy-document "file://${POLICY_DIR}/ec2-describe-az.json.template" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  aws iam create-role --role-name "${ROLE_NAME}" --assume-role-policy-document "file://${POLICY_DIR}/ec2-trust-policy.json.template" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  aws iam attach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}"
  aws iam create-instance-profile --instance-profile-name "${PROFILE_NAME}" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  aws iam add-role-to-instance-profile --instance-profile-name "${PROFILE_NAME}" --role-name "${ROLE_NAME}"
}

guarded_create_sg() {
  local vpc_id="$1"
  verify_prefix "${SG_NAME}" || return 1
  SG_ID="$(aws ec2 create-security-group --region "${LAB13_REGION}" \
    --group-name "${SG_NAME}" \
    --description "Day 13 SSH from single /32" \
    --vpc-id "${vpc_id}" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${SG_NAME}},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" \
    --query 'GroupId' --output text)"
  aws ec2 authorize-security-group-ingress --region "${LAB13_REGION}" \
    --group-id "${SG_ID}" --protocol tcp --port 22 --cidr "${LAB13_SSH_CIDR}" >/dev/null
}

guarded_import_key() {
  verify_prefix "${KEY_NAME}" || return 1
  mkdir -p "${TMP_SSH_DIR}"
  chmod 700 "${TMP_SSH_DIR}"
  ssh-keygen -t ed25519 -N "" -f "${TMP_SSH_DIR}/lab13-key" -C "lab13-temp" >/dev/null
  chmod 600 "${TMP_SSH_DIR}/lab13-key"
  aws ec2 import-key-pair --region "${LAB13_REGION}" \
    --key-name "${KEY_NAME}" \
    --public-key-material "fileb://${TMP_SSH_DIR}/lab13-key.pub" \
    --tag-specifications "ResourceType=key-pair,Tags=[{Key=Name,Value=${KEY_NAME}},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" >/dev/null
}

guarded_launch_instance() {
  verify_prefix "${INSTANCE_NAME}" || return 1
  local root_dev
  root_dev="/dev/xvda"
  INSTANCE_ID="$(aws ec2 run-instances --region "${LAB13_REGION}" \
    --count 1 \
    --image-id "resolve:ssm:${SSM_AMI_PARAM}" \
    --instance-type "${LAB13_INSTANCE_TYPE}" \
    --key-name "${KEY_NAME}" \
    --security-group-ids "${SG_ID}" \
    --iam-instance-profile "Name=${PROFILE_NAME}" \
    --metadata-options "HttpTokens=required,HttpEndpoint=enabled" \
    --instance-initiated-shutdown-behavior "terminate" \
    --block-device-mappings "[{\"DeviceName\":\"${root_dev}\",\"Ebs\":{\"DeleteOnTermination\":true,\"Encrypted\":true}}]" \
    --user-data "file://${DAY_DIR}/user-data/init-marker.sh" \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${INSTANCE_NAME}},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" "ResourceType=volume,Tags=[{Key=Name,Value=${INSTANCE_NAME}-root},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" \
    --query 'Instances[0].InstanceId' --output text)"
}

guarded_delete_all() {
  set +u
  if [[ -n "${INSTANCE_ID}" ]]; then
    local inst_tag
    inst_tag="$(aws ec2 describe-tags --region "${LAB13_REGION}" --filters "Name=resource-id,Values=${INSTANCE_ID}" "Name=key,Values=${TAG_KEY}" --query 'Tags[0].Value' --output text 2>/dev/null || true)"
    if [[ "${inst_tag}" == "${TAG_VALUE}" ]]; then
      aws ec2 terminate-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" >/dev/null 2>&1 || true
      aws ec2 wait instance-terminated --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" 2>/dev/null || true
    fi
  fi
  if [[ -n "${SG_ID}" ]]; then
    aws ec2 delete-security-group --region "${LAB13_REGION}" --group-id "${SG_ID}" 2>/dev/null || true
  fi
  verify_prefix "${KEY_NAME}" && aws ec2 delete-key-pair --region "${LAB13_REGION}" --key-name "${KEY_NAME}" 2>/dev/null || true
  verify_prefix "${PROFILE_NAME}" && verify_prefix "${ROLE_NAME}" && aws iam remove-role-from-instance-profile --instance-profile-name "${PROFILE_NAME}" --role-name "${ROLE_NAME}" 2>/dev/null || true
  verify_prefix "${PROFILE_NAME}" && aws iam delete-instance-profile --instance-profile-name "${PROFILE_NAME}" 2>/dev/null || true
  verify_prefix "${ROLE_NAME}" && aws iam detach-role-policy --role-name "${ROLE_NAME}" --policy-arn "${POLICY_ARN}" 2>/dev/null || true
  verify_prefix "${POLICY_NAME}" && aws iam delete-policy --policy-arn "${POLICY_ARN}" 2>/dev/null || true
  verify_prefix "${ROLE_NAME}" && aws iam delete-role --role-name "${ROLE_NAME}" 2>/dev/null || true
  rm -rf "${TMP_DIR}"
}

trap guarded_delete_all EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}"
chmod 700 "${TMP_DIR}"

# --- 01: Caller identity ---
OUT_01="${OUTPUT_DIR}/01-caller.txt"
write_header "${OUT_01}" "Day 13 Step 01: Caller Verification"
printf "caller type: not root\naccount id: <redacted-account-id>\nregion: %s\n" "${LAB13_REGION}" >> "${OUT_01}"

# --- 02: Create IAM, SG, Key, and Instance ---
DEFAULT_VPC_ID="$(aws ec2 describe-vpcs --region "${LAB13_REGION}" --filters "Name=isDefault,Values=true" --query 'Vpcs[0].VpcId' --output text)"
if [[ -z "${DEFAULT_VPC_ID}" ]] || [[ "${DEFAULT_VPC_ID}" == "None" ]]; then
  echo "Error: No default VPC found in ${LAB13_REGION}." >&2
  exit 1
fi

guarded_create_iam
# Brief wait for IAM instance profile propagation
sleep 10
guarded_create_sg "${DEFAULT_VPC_ID}"
guarded_import_key
guarded_launch_instance

OUT_02="${OUTPUT_DIR}/02-launch.txt"
write_header "${OUT_02}" "Day 13 Step 02: Instance Launch"
{
  printf "Launched instance (count=1), waiting for status ok...\n"
  while check_deadline; do
    STATE="$(aws ec2 describe-instance-status --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" --query 'InstanceStatuses[0].InstanceStatus.Status' --output text 2>/dev/null || true)"
    if [[ "${STATE}" == "ok" ]]; then
      break
    fi
    sleep 10
  done
  ROOT_VOL_ID="$(aws ec2 describe-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" --query 'Reservations[0].Instances[0].BlockDeviceMappings[0].Ebs.VolumeId' --output text)"
  aws ec2 describe-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" \
    --query 'Reservations[0].Instances[0].{State:State.Name,Type:InstanceType,Metadata:MetadataOptions.HttpTokens,Shutdown:InstanceInitiatedShutdownBehavior}' --output json
} | redact_stream >> "${OUT_02}"

PUBLIC_IP="$(aws ec2 describe-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
printf "Instance Public IP (terminal only, not written to disk): %s\n" "${PUBLIC_IP}" > /dev/tty

# --- 03: Host-key fingerprint check ---
OUT_03="${OUTPUT_DIR}/03-host-key-verify.txt"
write_header "${OUT_03}" "Day 13 Step 03: Console Host-Key Fingerprint"
aws ec2 get-console-output --region "${LAB13_REGION}" --instance-id "${INSTANCE_ID}" --query 'Output' --output text 2>/dev/null \
  | grep -E "SSH HOST KEY FINGERPRINTS|ssh-ed25519" | redact_stream >> "${OUT_03}" || true

ssh-keyscan -t ed25519 "${PUBLIC_IP}" 2>/dev/null > "${TMP_SSH_DIR}/known_hosts" || true
ssh-keygen -lf "${TMP_SSH_DIR}/known_hosts" 2>/dev/null | redact_stream >> "${OUT_03}" || true

# --- 04: On-instance read-only checks (no agent forwarding) ---
OUT_04="${OUTPUT_DIR}/04-on-instance-checks.txt"
write_header "${OUT_04}" "Day 13 Step 04: On-Instance Checks (IMDSv2 + Role)"
ssh -i "${TMP_SSH_DIR}/lab13-key" \
  -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" \
  -o StrictHostKeyChecking=yes \
  -o ForwardAgent=no \
  -o ConnectTimeout=15 \
  "${SSH_USER}@${PUBLIC_IP}" \
  "cat /var/tmp/lab13-ready && TOKEN=\$(curl -s -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 60') && curl -s -H \"X-aws-ec2-metadata-token: \$TOKEN\" http://169.254.169.254/latest/meta-data/instance-type && echo && aws sts get-caller-identity --query Arn --output text && aws ec2 describe-availability-zones --region ${LAB13_REGION} --query 'AvailabilityZones[].ZoneName' --output text" \
  2>&1 | redact_stream >> "${OUT_04}" || true

# --- 05: Stop / Start public IP behavior ---
OUT_05="${OUTPUT_DIR}/05-stop-start-ip.txt"
write_header "${OUT_05}" "Day 13 Step 05: Stop and Start Public IP Behavior"
aws ec2 stop-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" >/dev/null
aws ec2 wait instance-stopped --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}"
aws ec2 start-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" >/dev/null
aws ec2 wait instance-running --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}"
NEW_IP="$(aws ec2 describe-instances --region "${LAB13_REGION}" --instance-ids "${INSTANCE_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
if [[ "${PUBLIC_IP}" != "${NEW_IP}" ]]; then
  printf "Public IP changed after stop/start (values redacted).\n" >> "${OUT_05}"
else
  printf "Public IP remained the same after stop/start.\n" >> "${OUT_05}"
fi

# --- 06: Terminate & verify cleanup ---
guarded_delete_all
trap - EXIT INT TERM

OUT_06="${OUTPUT_DIR}/06-cleanup-verify.txt"
write_header "${OUT_06}" "Day 13 Step 06: Cleanup Verification"
REMAINING=()
if [[ -n "${ROOT_VOL_ID}" ]]; then
  VOL_STATE="$(aws ec2 describe-volumes --region "${LAB13_REGION}" --volume-ids "${ROOT_VOL_ID}" --query 'Volumes[0].State' --output text 2>/dev/null || echo "deleted")"
  printf "Root volume state: %s\n" "${VOL_STATE}" >> "${OUT_06}"
  [[ "${VOL_STATE}" != "deleted" ]] && [[ "${VOL_STATE}" != "None" ]] && REMAINING+=("volume")
fi
aws ec2 describe-security-groups --region "${LAB13_REGION}" --filters "Name=group-name,Values=${SG_NAME}" --query 'SecurityGroups[0].GroupId' --output text 2>/dev/null | grep -qv "^None$" && REMAINING+=("${SG_NAME}")
aws iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1 && REMAINING+=("${ROLE_NAME}")
aws iam get-policy --policy-arn "${POLICY_ARN}" >/dev/null 2>&1 && REMAINING+=("${POLICY_NAME}")

if [[ ${#REMAINING[@]} -eq 0 ]]; then
  printf "Remaining lab13- objects count: 0\nnone remaining\n" >> "${OUT_06}"
else
  printf "Remaining lab13- objects count: %d\nREMAINING: %s\n" "${#REMAINING[@]}" "${REMAINING[*]}" >> "${OUT_06}"
fi

echo "Day 13 EC2 lab complete. Review outputs/ before committing."

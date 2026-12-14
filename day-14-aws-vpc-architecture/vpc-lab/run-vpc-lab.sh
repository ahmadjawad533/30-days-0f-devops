#!/usr/bin/env bash
set -u

# Day 14 VPC Lab: Tier 1 (network), Tier 2 (+bastion/private EC2), Tier 3 (+NAT Gateway).
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"
TMP_SSH_DIR="${TMP_DIR}/ssh"

PREFIX="lab14-"
TAG_KEY="project"
TAG_VALUE="30days-lab14"
SSH_USER="ec2-user"

# --- Pre-flight guards ---
if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws python3; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

if [[ -z "${LAB14_TIER:-}" ]] || [[ -z "${LAB14_REGION:-}" ]] || [[ -z "${LAB14_VPC_CIDR:-}" ]] || [[ -z "${LAB14_MAX_MINUTES:-}" ]]; then
  echo "Error: LAB14_TIER, LAB14_REGION, LAB14_VPC_CIDR, and LAB14_MAX_MINUTES must be set (no defaults)." >&2
  exit 1
fi

if [[ "${LAB14_TIER}" != "1" ]] && [[ "${LAB14_TIER}" != "2" ]] && [[ "${LAB14_TIER}" != "3" ]]; then
  echo "Error: LAB14_TIER must be 1, 2, or 3." >&2
  exit 1
fi

if ! [[ "${LAB14_MAX_MINUTES}" =~ ^[0-9]+$ ]] || [[ "${LAB14_MAX_MINUTES}" -lt 1 ]]; then
  echo "Error: LAB14_MAX_MINUTES must be a positive integer." >&2
  exit 1
fi

if [[ "${LAB14_TIER}" -ge 2 ]]; then
  for cmd in ssh ssh-keygen; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
      echo "Error: Required command '${cmd}' not found for Tier ${LAB14_TIER}." >&2
      exit 1
    fi
  done
  if [[ -z "${LAB14_INSTANCE_TYPE:-}" ]] || [[ -z "${LAB14_ARCH:-}" ]] || [[ -z "${LAB14_SSH_CIDR:-}" ]]; then
    echo "Error: LAB14_INSTANCE_TYPE, LAB14_ARCH, and LAB14_SSH_CIDR are required for Tier ${LAB14_TIER}." >&2
    exit 1
  fi
  if [[ "${LAB14_ARCH}" != "x86_64" ]] && [[ "${LAB14_ARCH}" != "arm64" ]]; then
    echo "Error: LAB14_ARCH must be 'x86_64' or 'arm64'." >&2
    exit 1
  fi
  if [[ "${LAB14_SSH_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB14_SSH_CIDR}" == "::/0" ]] || ! [[ "${LAB14_SSH_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
    echo "Error: LAB14_SSH_CIDR must be a single IPv4 /32 CIDR." >&2
    exit 1
  fi
fi

DEADLINE_EPOCH=$(( $(date +%s) + LAB14_MAX_MINUTES * 60 ))
check_deadline() {
  if [[ $(date +%s) -ge $DEADLINE_EPOCH ]]; then
    echo "Error: Wall-clock deadline (${LAB14_MAX_MINUTES} minutes) reached." >&2
    return 1
  fi
  return 0
}

printf "This lab will run Tier %s in %s (VPC CIDR %s).\n" "${LAB14_TIER}" "${LAB14_REGION}" "${LAB14_VPC_CIDR}"
if [[ "${LAB14_TIER}" -ge 2 ]]; then
  printf "WARNING: Tier %s creates BILLABLE EC2/NAT resources.\n" "${LAB14_TIER}"
fi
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

redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<redacted-account-id>/g' \
    -e 's/(AKIA|ASIA)[A-Z0-9]{16}/<redacted-key>/g' \
    -e 's/[A-Za-z0-9+/=_-]{100,}/<redacted-token>/g' \
    -e 's/arn:aws(-[a-z]+)?:[^[:space:]"'"'"']+/<redacted-arn>/g' \
    -e 's/\b(vpc|subnet|i|sg|vol|snap|ami|igw|rtb|rtbassoc|nat|eipalloc)-[0-9a-f]{8,17}\b/<redacted-resource-id>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  {
    printf "# %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "$1"
}

verify_prefix() { [[ "$1" == lab14-* ]]; }

# Tracked IDs
VPC_ID=""
IGW_ID=""
PUB_A_ID=""
PUB_B_ID=""
PRIV_A_ID=""
PRIV_B_ID=""
PUB_RT_ID=""
PRIV_RT_ID=""
ASSOC_IDS=()
PUB_SG_ID=""
PRIV_SG_ID=""
PUB_INST_ID=""
PRIV_INST_ID=""
NAT_ID=""
EIP_ALLOC_ID=""

delete_nat_and_eip() {
  if [[ -n "${NAT_ID}" ]]; then
    aws ec2 delete-nat-gateway --region "${LAB14_REGION}" --nat-gateway-id "${NAT_ID}" >/dev/null 2>&1 || true
    while check_deadline 2>/dev/null; do
      NSTATE="$(aws ec2 describe-nat-gateways --region "${LAB14_REGION}" --nat-gateway-ids "${NAT_ID}" --query 'NatGateways[0].State' --output text 2>/dev/null || echo "deleted")"
      [[ "${NSTATE}" == "deleted" ]] && break
      sleep 5
    done
    NAT_ID=""
  fi
  if [[ -n "${EIP_ALLOC_ID}" ]]; then
    aws ec2 release-address --region "${LAB14_REGION}" --allocation-id "${EIP_ALLOC_ID}" 2>/dev/null || true
    EIP_ALLOC_ID=""
  fi
}

cleanup() {
  set +u
  delete_nat_and_eip

  local inst_ids=()
  [[ -n "${PUB_INST_ID}" ]] && inst_ids+=("${PUB_INST_ID}")
  [[ -n "${PRIV_INST_ID}" ]] && inst_ids+=("${PRIV_INST_ID}")
  if [[ ${#inst_ids[@]} -gt 0 ]]; then
    aws ec2 terminate-instances --region "${LAB14_REGION}" --instance-ids "${inst_ids[@]}" >/dev/null 2>&1 || true
    aws ec2 wait instance-terminated --region "${LAB14_REGION}" --instance-ids "${inst_ids[@]}" 2>/dev/null || true
  fi

  [[ -n "${PRIV_SG_ID}" ]] && aws ec2 delete-security-group --region "${LAB14_REGION}" --group-id "${PRIV_SG_ID}" 2>/dev/null || true
  [[ -n "${PUB_SG_ID}" ]] && aws ec2 delete-security-group --region "${LAB14_REGION}" --group-id "${PUB_SG_ID}" 2>/dev/null || true
  verify_prefix "${PREFIX}key" && aws ec2 delete-key-pair --region "${LAB14_REGION}" --key-name "${PREFIX}key" 2>/dev/null || true

  for aid in "${ASSOC_IDS[@]}"; do
    aws ec2 disassociate-route-table --region "${LAB14_REGION}" --association-id "${aid}" 2>/dev/null || true
  done
  [[ -n "${PUB_RT_ID}" ]] && aws ec2 delete-route-table --region "${LAB14_REGION}" --route-table-id "${PUB_RT_ID}" 2>/dev/null || true
  [[ -n "${PRIV_RT_ID}" ]] && aws ec2 delete-route-table --region "${LAB14_REGION}" --route-table-id "${PRIV_RT_ID}" 2>/dev/null || true
  for sid in "${PUB_A_ID}" "${PUB_B_ID}" "${PRIV_A_ID}" "${PRIV_B_ID}"; do
    [[ -n "${sid}" ]] && aws ec2 delete-subnet --region "${LAB14_REGION}" --subnet-id "${sid}" 2>/dev/null || true
  done
  if [[ -n "${IGW_ID}" ]] && [[ -n "${VPC_ID}" ]]; then
    aws ec2 detach-internet-gateway --region "${LAB14_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB14_REGION}" --internet-gateway-id "${IGW_ID}" 2>/dev/null || true
  fi
  if [[ -n "${VPC_ID}" ]]; then
    local vtag
    vtag="$(aws ec2 describe-tags --region "${LAB14_REGION}" --filters "Name=resource-id,Values=${VPC_ID}" "Name=key,Values=${TAG_KEY}" --query 'Tags[0].Value' --output text 2>/dev/null || true)"
    [[ "${vtag}" == "${TAG_VALUE}" ]] && aws ec2 delete-vpc --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" 2>/dev/null || true
  fi
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}"
chmod 700 "${TMP_DIR}"

# --- 01: CIDR plan (non-overlapping with existing VPCs) ---
OUT_01="${OUTPUT_DIR}/01-cidr-plan.txt"
write_header "${OUT_01}" "Day 14 Step 01: CIDR Plan"
EXISTING_CIDRS="$(aws ec2 describe-vpcs --region "${LAB14_REGION}" --query 'Vpcs[].CidrBlock' --output text)"
PLAN_JSON="$(printf "%s\n" "${EXISTING_CIDRS}" | python3 "${DAY_DIR}/cidr_plan.py" --vpc-cidr "${LAB14_VPC_CIDR}" --existing-cidrs-stdin)"
printf "%s\n" "${PLAN_JSON}" >> "${OUT_01}"

PUB_A_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["public_a"])')"
PUB_B_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["public_b"])')"
PRIV_A_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["private_a"])')"
PRIV_B_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["private_b"])')"

# --- 02: Tier 1 Network ---
OUT_02="${OUTPUT_DIR}/02-network-t1.txt"
write_header "${OUT_02}" "Day 14 Step 02: Tier 1 Network Objects"

AZ_LIST=($(aws ec2 describe-availability-zones --region "${LAB14_REGION}" --filters "Name=state,Values=available" --query 'AvailabilityZones[0:2].ZoneName' --output text))
AZ_A="${AZ_LIST[0]}"
AZ_B="${AZ_LIST[1]}"

verify_prefix "${PREFIX}vpc"
VPC_ID="$(aws ec2 create-vpc --region "${LAB14_REGION}" --cidr-block "${LAB14_VPC_CIDR}" \
  --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PREFIX}vpc},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" \
  --query 'Vpc.VpcId' --output text)"

# Separate calls required: enable-dns-support first, then enable-dns-hostnames
aws ec2 modify-vpc-attribute --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --enable-dns-support
aws ec2 modify-vpc-attribute --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --enable-dns-hostnames

PUB_A_ID="$(aws ec2 create-subnet --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PUB_A_CIDR}" --availability-zone "${AZ_A}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}public-a},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PUB_B_ID="$(aws ec2 create-subnet --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PUB_B_CIDR}" --availability-zone "${AZ_B}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}public-b},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PRIV_A_ID="$(aws ec2 create-subnet --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PRIV_A_CIDR}" --availability-zone "${AZ_A}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}private-a},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PRIV_B_ID="$(aws ec2 create-subnet --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PRIV_B_CIDR}" --availability-zone "${AZ_B}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}private-b},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"

IGW_ID="$(aws ec2 create-internet-gateway --region "${LAB14_REGION}" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PREFIX}igw},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'InternetGateway.InternetGatewayId' --output text)"
aws ec2 attach-internet-gateway --region "${LAB14_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"

PUB_RT_ID="$(aws ec2 create-route-table --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}public-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
PRIV_RT_ID="$(aws ec2 create-route-table --region "${LAB14_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}private-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"

aws ec2 create-route --region "${LAB14_REGION}" --route-table-id "${PUB_RT_ID}" --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null

ASSOC_IDS+=("$(aws ec2 associate-route-table --region "${LAB14_REGION}" --route-table-id "${PUB_RT_ID}" --subnet-id "${PUB_A_ID}" --query 'AssociationId' --output text)")
ASSOC_IDS+=("$(aws ec2 associate-route-table --region "${LAB14_REGION}" --route-table-id "${PUB_RT_ID}" --subnet-id "${PUB_B_ID}" --query 'AssociationId' --output text)")
ASSOC_IDS+=("$(aws ec2 associate-route-table --region "${LAB14_REGION}" --route-table-id "${PRIV_RT_ID}" --subnet-id "${PRIV_A_ID}" --query 'AssociationId' --output text)")
ASSOC_IDS+=("$(aws ec2 associate-route-table --region "${LAB14_REGION}" --route-table-id "${PRIV_RT_ID}" --subnet-id "${PRIV_B_ID}" --query 'AssociationId' --output text)")

printf "Created VPC, 4 subnets (%s, %s), IGW, public-rt, private-rt (main RT untouched).\n" "${AZ_A}" "${AZ_B}" >> "${OUT_02}"

# --- Tier 2: Bastion + Private EC2 + ProxyJump ---
if [[ "${LAB14_TIER}" -ge 2 ]]; then
  OUT_03="${OUTPUT_DIR}/03-compute-t2.txt"
  write_header "${OUT_03}" "Day 14 Step 03: Tier 2 Bastion and Private EC2"

  PUB_SG_ID="$(aws ec2 create-security-group --region "${LAB14_REGION}" --group-name "${PREFIX}public-ssh" --description "Public SSH from /32" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}public-ssh},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
  aws ec2 authorize-security-group-ingress --region "${LAB14_REGION}" --group-id "${PUB_SG_ID}" --protocol tcp --port 22 --cidr "${LAB14_SSH_CIDR}" >/dev/null

  PRIV_SG_ID="$(aws ec2 create-security-group --region "${LAB14_REGION}" --group-name "${PREFIX}private-ssh" --description "Private SSH from public SG" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}private-ssh},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
  aws ec2 authorize-security-group-ingress --region "${LAB14_REGION}" --group-id "${PRIV_SG_ID}" --protocol tcp --port 22 --source-group "${PUB_SG_ID}" >/dev/null

  mkdir -p "${TMP_SSH_DIR}"
  chmod 700 "${TMP_SSH_DIR}"
  ssh-keygen -t ed25519 -N "" -f "${TMP_SSH_DIR}/lab14-key" -C "lab14-temp" >/dev/null
  chmod 600 "${TMP_SSH_DIR}/lab14-key"
  aws ec2 import-key-pair --region "${LAB14_REGION}" --key-name "${PREFIX}key" --public-key-material "fileb://${TMP_SSH_DIR}/lab14-key.pub" --tag-specifications "ResourceType=key-pair,Tags=[{Key=Name,Value=${PREFIX}key},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" >/dev/null

  SSM_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB14_ARCH}"
  PUB_INST_ID="$(aws ec2 run-instances --region "${LAB14_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB14_INSTANCE_TYPE}" --key-name "${PREFIX}key" --subnet-id "${PUB_A_ID}" --security-group-ids "${PUB_SG_ID}" --associate-public-ip-address --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}public-ec2},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Instances[0].InstanceId' --output text)"
  PRIV_INST_ID="$(aws ec2 run-instances --region "${LAB14_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB14_INSTANCE_TYPE}" --key-name "${PREFIX}key" --subnet-id "${PRIV_A_ID}" --security-group-ids "${PRIV_SG_ID}" --no-associate-public-ip-address --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}private-ec2},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Instances[0].InstanceId' --output text)"

  aws ec2 wait instance-status-ok --region "${LAB14_REGION}" --instance-ids "${PUB_INST_ID}" "${PRIV_INST_ID}"
  PUB_IP="$(aws ec2 describe-instances --region "${LAB14_REGION}" --instance-ids "${PUB_INST_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
  PRIV_IP="$(aws ec2 describe-instances --region "${LAB14_REGION}" --instance-ids "${PRIV_INST_ID}" --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
  printf "Public IP (tty only): %s | Private IP (tty only): %s\n" "${PUB_IP}" "${PRIV_IP}" > /dev/tty

  ssh -i "${TMP_SSH_DIR}/lab14-key" \
    -o StrictHostKeyChecking=accept-new \
    -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" \
    -o ForwardAgent=no \
    -J "${SSH_USER}@${PUB_IP}" \
    "${SSH_USER}@${PRIV_IP}" \
    "hostname -s && ip -4 addr show scope global | head -n 4" 2>&1 | redact_stream >> "${OUT_03}" || true

  # --- Tier 3: NAT Gateway ---
  if [[ "${LAB14_TIER}" -eq 3 ]]; then
    OUT_04="${OUTPUT_DIR}/04-nat-t3.txt"
    write_header "${OUT_04}" "Day 14 Step 04: Tier 3 NAT Gateway"

    EIP_ALLOC_ID="$(aws ec2 allocate-address --region "${LAB14_REGION}" --domain vpc --tag-specifications "ResourceType=elastic-ip,Tags=[{Key=Name,Value=${PREFIX}nat-eip},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'AllocationId' --output text)"
    NAT_ID="$(aws ec2 create-nat-gateway --region "${LAB14_REGION}" --subnet-id "${PUB_A_ID}" --allocation-id "${EIP_ALLOC_ID}" --tag-specifications "ResourceType=natgateway,Tags=[{Key=Name,Value=${PREFIX}nat},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'NatGateway.NatGatewayId' --output text)"

    while check_deadline; do
      NSTATE="$(aws ec2 describe-nat-gateways --region "${LAB14_REGION}" --nat-gateway-ids "${NAT_ID}" --query 'NatGateways[0].State' --output text)"
      [[ "${NSTATE}" == "available" ]] && break
      sleep 10
    done

    aws ec2 create-route --region "${LAB14_REGION}" --route-table-id "${PRIV_RT_ID}" --destination-cidr-block "0.0.0.0/0" --nat-gateway-id "${NAT_ID}" >/dev/null
    ssh -i "${TMP_SSH_DIR}/lab14-key" \
      -o StrictHostKeyChecking=accept-new \
      -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" \
      -o ForwardAgent=no \
      -J "${SSH_USER}@${PUB_IP}" \
      "${SSH_USER}@${PRIV_IP}" \
      "curl -sI --max-time 10 https://aws.amazon.com | head -n 1" 2>&1 | redact_stream >> "${OUT_04}" || true

    # Delete NAT path first
    aws ec2 delete-route --region "${LAB14_REGION}" --route-table-id "${PRIV_RT_ID}" --destination-cidr-block "0.0.0.0/0" 2>/dev/null || true
    delete_nat_and_eip
    printf "Deleted NAT Gateway and released EIP first.\n" >> "${OUT_04}"
  fi
fi

# --- Cleanup & final verification ---
cleanup
trap - EXIT INT TERM

OUT_05="${OUTPUT_DIR}/05-cleanup-verify.txt"
write_header "${OUT_05}" "Day 14 Step 05: Cleanup Verification"
REMAINING_VPC="$(aws ec2 describe-vpcs --region "${LAB14_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true)"
if [[ -z "${REMAINING_VPC}" ]]; then
  printf "Remaining lab14- VPC count: 0\nnone remaining\n" >> "${OUT_05}"
else
  printf "REMAINING: %s\n" "${REMAINING_VPC}" | redact_stream >> "${OUT_05}"
fi

echo "Day 14 VPC lab complete."

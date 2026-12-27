#!/usr/bin/env bash
set -u

# Day 15 SG vs NACL Lab (experiments E0-E5).
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"
TMP_SSH_DIR="${TMP_DIR}/ssh"

PREFIX="lab15-"
TAG_KEY="project"
TAG_VALUE="30days-lab15"
SSH_USER="ec2-user"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws python3 ssh ssh-keygen; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

if [[ -z "${LAB15_REGION:-}" ]] || [[ -z "${LAB15_VPC_CIDR:-}" ]] || [[ -z "${LAB15_INSTANCE_TYPE:-}" ]] || [[ -z "${LAB15_ARCH:-}" ]] || [[ -z "${LAB15_SSH_CIDR:-}" ]] || [[ -z "${LAB15_MAX_MINUTES:-}" ]]; then
  echo "Error: LAB15_REGION, LAB15_VPC_CIDR, LAB15_INSTANCE_TYPE, LAB15_ARCH, LAB15_SSH_CIDR, LAB15_MAX_MINUTES are all required (no defaults)." >&2
  exit 1
fi

if [[ "${LAB15_ARCH}" != "x86_64" ]] && [[ "${LAB15_ARCH}" != "arm64" ]]; then
  echo "Error: LAB15_ARCH must be 'x86_64' or 'arm64'." >&2
  exit 1
fi

if [[ "${LAB15_SSH_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB15_SSH_CIDR}" == "::/0" ]] || ! [[ "${LAB15_SSH_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: LAB15_SSH_CIDR must be a single IPv4 /32 CIDR." >&2
  exit 1
fi

if ! [[ "${LAB15_MAX_MINUTES}" =~ ^[0-9]+$ ]] || [[ "${LAB15_MAX_MINUTES}" -lt 1 ]]; then
  echo "Error: LAB15_MAX_MINUTES must be a positive integer." >&2
  exit 1
fi

printf "WARNING: This lab creates 2 BILLABLE EC2 instances in %s.\n" "${LAB15_REGION}"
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
    -e 's/\b(vpc|subnet|i|sg|vol|snap|ami|igw|rtb|rtbassoc|acl|aclassoc)-[0-9a-f]{8,17}\b/<redacted-resource-id>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  {
    printf "# %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "$1"
}

verify_prefix() { [[ "$1" == lab15-* ]]; }

VPC_ID="" IGW_ID="" PUB_SUB_ID="" PRIV_SUB_ID="" PUB_RT_ID="" PRIV_RT_ID=""
ASSOC_PUB="" ASSOC_PRIV=""
CLIENT_SG_ID="" SERVER_SG_ID=""
CUSTOM_NACL_ID="" DEFAULT_NACL_ID="" CUR_NACL_ASSOC_ID=""
CLIENT_INST_ID="" SERVER_INST_ID=""

restore_default_nacl() {
  if [[ -n "${CUR_NACL_ASSOC_ID}" ]] && [[ -n "${DEFAULT_NACL_ID}" ]]; then
    aws ec2 replace-network-acl-association --region "${LAB15_REGION}" --association-id "${CUR_NACL_ASSOC_ID}" --network-acl-id "${DEFAULT_NACL_ID}" >/dev/null 2>&1 || true
    CUR_NACL_ASSOC_ID=""
  fi
}

cleanup() {
  set +u
  restore_default_nacl
  [[ -n "${CUSTOM_NACL_ID}" ]] && aws ec2 delete-network-acl --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" 2>/dev/null || true

  local insts=()
  [[ -n "${CLIENT_INST_ID}" ]] && insts+=("${CLIENT_INST_ID}")
  [[ -n "${SERVER_INST_ID}" ]] && insts+=("${SERVER_INST_ID}")
  if [[ ${#insts[@]} -gt 0 ]]; then
    aws ec2 terminate-instances --region "${LAB15_REGION}" --instance-ids "${insts[@]}" >/dev/null 2>&1 || true
    aws ec2 wait instance-terminated --region "${LAB15_REGION}" --instance-ids "${insts[@]}" 2>/dev/null || true
  fi

  [[ -n "${SERVER_SG_ID}" ]] && aws ec2 delete-security-group --region "${LAB15_REGION}" --group-id "${SERVER_SG_ID}" 2>/dev/null || true
  [[ -n "${CLIENT_SG_ID}" ]] && aws ec2 delete-security-group --region "${LAB15_REGION}" --group-id "${CLIENT_SG_ID}" 2>/dev/null || true
  verify_prefix "${PREFIX}key" && aws ec2 delete-key-pair --region "${LAB15_REGION}" --key-name "${PREFIX}key" 2>/dev/null || true

  [[ -n "${ASSOC_PUB}" ]] && aws ec2 disassociate-route-table --region "${LAB15_REGION}" --association-id "${ASSOC_PUB}" 2>/dev/null || true
  [[ -n "${ASSOC_PRIV}" ]] && aws ec2 disassociate-route-table --region "${LAB15_REGION}" --association-id "${ASSOC_PRIV}" 2>/dev/null || true
  [[ -n "${PUB_RT_ID}" ]] && aws ec2 delete-route-table --region "${LAB15_REGION}" --route-table-id "${PUB_RT_ID}" 2>/dev/null || true
  [[ -n "${PRIV_RT_ID}" ]] && aws ec2 delete-route-table --region "${LAB15_REGION}" --route-table-id "${PRIV_RT_ID}" 2>/dev/null || true
  [[ -n "${PUB_SUB_ID}" ]] && aws ec2 delete-subnet --region "${LAB15_REGION}" --subnet-id "${PUB_SUB_ID}" 2>/dev/null || true
  [[ -n "${PRIV_SUB_ID}" ]] && aws ec2 delete-subnet --region "${LAB15_REGION}" --subnet-id "${PRIV_SUB_ID}" 2>/dev/null || true
  if [[ -n "${IGW_ID}" ]] && [[ -n "${VPC_ID}" ]]; then
    aws ec2 detach-internet-gateway --region "${LAB15_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB15_REGION}" --internet-gateway-id "${IGW_ID}" 2>/dev/null || true
  fi
  if [[ -n "${VPC_ID}" ]]; then
    aws ec2 delete-vpc --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" 2>/dev/null || true
  fi
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}" "${TMP_SSH_DIR}"
chmod 700 "${TMP_DIR}" "${TMP_SSH_DIR}"

# --- 01: Setup network, SGs, custom NACL, and instances ---
OUT_01="${OUTPUT_DIR}/01-setup.txt"
write_header "${OUT_01}" "Day 15 Step 01: Network, SGs, Custom NACL, and Instances"

EXISTING_CIDRS="$(aws ec2 describe-vpcs --region "${LAB15_REGION}" --query 'Vpcs[].CidrBlock' --output text)"
PLAN_JSON="$(printf "%s\n" "${EXISTING_CIDRS}" | python3 "${DAY_DIR}/cidr_plan.py" --vpc-cidr "${LAB15_VPC_CIDR}" --existing-cidrs-stdin)"
CLIENT_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["client_public"])')"
SERVER_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["server_private"])')"

VPC_ID="$(aws ec2 create-vpc --region "${LAB15_REGION}" --cidr-block "${LAB15_VPC_CIDR}" --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PREFIX}vpc},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Vpc.VpcId' --output text)"
AZ="$(aws ec2 describe-availability-zones --region "${LAB15_REGION}" --filters "Name=state,Values=available" --query 'AvailabilityZones[0].ZoneName' --output text)"

PUB_SUB_ID="$(aws ec2 create-subnet --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${CLIENT_CIDR}" --availability-zone "${AZ}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}client-pub},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PRIV_SUB_ID="$(aws ec2 create-subnet --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${SERVER_CIDR}" --availability-zone "${AZ}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}server-priv},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"

IGW_ID="$(aws ec2 create-internet-gateway --region "${LAB15_REGION}" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PREFIX}igw},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'InternetGateway.InternetGatewayId' --output text)"
aws ec2 attach-internet-gateway --region "${LAB15_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"

PUB_RT_ID="$(aws ec2 create-route-table --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}public-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
PRIV_RT_ID="$(aws ec2 create-route-table --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}private-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
aws ec2 create-route --region "${LAB15_REGION}" --route-table-id "${PUB_RT_ID}" --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null
ASSOC_PUB="$(aws ec2 associate-route-table --region "${LAB15_REGION}" --route-table-id "${PUB_RT_ID}" --subnet-id "${PUB_SUB_ID}" --query 'AssociationId' --output text)"
ASSOC_PRIV="$(aws ec2 associate-route-table --region "${LAB15_REGION}" --route-table-id "${PRIV_RT_ID}" --subnet-id "${PRIV_SUB_ID}" --query 'AssociationId' --output text)"

CLIENT_SG_ID="$(aws ec2 create-security-group --region "${LAB15_REGION}" --group-name "${PREFIX}client-sg" --description "Client SSH from /32" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}client-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
aws ec2 authorize-security-group-ingress --region "${LAB15_REGION}" --group-id "${CLIENT_SG_ID}" --protocol tcp --port 22 --cidr "${LAB15_SSH_CIDR}" >/dev/null

SERVER_SG_ID="$(aws ec2 create-security-group --region "${LAB15_REGION}" --group-name "${PREFIX}server-sg" --description "Server SG (no SSH)" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}server-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"

# Record original default NACL association for server subnet, then attach lab15-server-nacl
DEFAULT_NACL_ID="$(aws ec2 describe-network-acls --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${VPC_ID}" "Name=default,Values=true" --query 'NetworkAcls[0].NetworkAclId' --output text)"
ORIG_ASSOC_ID="$(aws ec2 describe-network-acls --region "${LAB15_REGION}" --network-acl-ids "${DEFAULT_NACL_ID}" --query "NetworkAcls[0].Associations[?SubnetId=='${PRIV_SUB_ID}'].NetworkAclAssociationId | [0]" --output text)"

verify_prefix "${PREFIX}server-nacl"
CUSTOM_NACL_ID="$(aws ec2 create-network-acl --region "${LAB15_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=network-acl,Tags=[{Key=Name,Value=${PREFIX}server-nacl},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'NetworkAcl.NetworkAclId' --output text)"
aws ec2 create-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --ingress --rule-number 100 --protocol 6 --rule-action allow --cidr-block "${CLIENT_CIDR}" --port-range "From=8080,To=8080"
aws ec2 create-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --egress --rule-number 100 --protocol 6 --rule-action allow --cidr-block "${CLIENT_CIDR}" --port-range "From=1024,To=65535"
CUR_NACL_ASSOC_ID="$(aws ec2 replace-network-acl-association --region "${LAB15_REGION}" --association-id "${ORIG_ASSOC_ID}" --network-acl-id "${CUSTOM_NACL_ID}" --query 'NewAssociationId' --output text)"

ssh-keygen -t ed25519 -N "" -f "${TMP_SSH_DIR}/lab15-key" -C "lab15-temp" >/dev/null
chmod 600 "${TMP_SSH_DIR}/lab15-key"
aws ec2 import-key-pair --region "${LAB15_REGION}" --key-name "${PREFIX}key" --public-key-material "fileb://${TMP_SSH_DIR}/lab15-key.pub" --tag-specifications "ResourceType=key-pair,Tags=[{Key=Name,Value=${PREFIX}key},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" >/dev/null

SSM_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB15_ARCH}"
CLIENT_INST_ID="$(aws ec2 run-instances --region "${LAB15_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB15_INSTANCE_TYPE}" --key-name "${PREFIX}key" --subnet-id "${PUB_SUB_ID}" --security-group-ids "${CLIENT_SG_ID}" --associate-public-ip-address --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}client},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Instances[0].InstanceId' --output text)"
SERVER_INST_ID="$(aws ec2 run-instances --region "${LAB15_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB15_INSTANCE_TYPE}" --subnet-id "${PRIV_SUB_ID}" --security-group-ids "${SERVER_SG_ID}" --no-associate-public-ip-address --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --user-data "file://${DAY_DIR}/user-data/server-http.sh" --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}server},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Instances[0].InstanceId' --output text)"

aws ec2 wait instance-status-ok --region "${LAB15_REGION}" --instance-ids "${CLIENT_INST_ID}" "${SERVER_INST_ID}"
CLIENT_PUB_IP="$(aws ec2 describe-instances --region "${LAB15_REGION}" --instance-ids "${CLIENT_INST_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
SERVER_PRIV_IP="$(aws ec2 describe-instances --region "${LAB15_REGION}" --instance-ids "${SERVER_INST_ID}" --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
printf "Setup complete in %s.\n" "${LAB15_REGION}" >> "${OUT_01}"

run_probe() {
  ssh -i "${TMP_SSH_DIR}/lab15-key" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" -o ForwardAgent=no "${SSH_USER}@${CLIENT_PUB_IP}" \
    "curl -sS --max-time 5 http://${SERVER_PRIV_IP}:8080/ 2>&1 || echo CURL_FAILED"
}

# --- 02: Experiments E0-E5 ---
OUT_02="${OUTPUT_DIR}/02-experiments.txt"
write_header "${OUT_02}" "Day 15 Step 02: Experiments E0-E5"
{
  printf "=== E0: No inbound 8080 rule (expected blocked) ===\n"
  run_probe

  printf "\n=== E1: Allow 8080 from client SG (expected lab15-ok) ===\n"
  aws ec2 authorize-security-group-ingress --region "${LAB15_REGION}" --group-id "${SERVER_SG_ID}" --protocol tcp --port 8080 --source-group "${CLIENT_SG_ID}" >/dev/null
  run_probe

  printf "\n=== E2: Revoke server SG egress temporarily (stateful proof) ===\n"
  aws ec2 revoke-security-group-egress --region "${LAB15_REGION}" --group-id "${SERVER_SG_ID}" --ip-permissions '[{"IpProtocol":"-1","IpRanges":[{"CidrIp":"0.0.0.0/0"}]}]' >/dev/null || true
  run_probe
  aws ec2 authorize-security-group-egress --region "${LAB15_REGION}" --group-id "${SERVER_SG_ID}" --ip-permissions '[{"IpProtocol":"-1","IpRanges":[{"CidrIp":"0.0.0.0/0"}]}]' >/dev/null || true

  printf "\n=== E3: Delete NACL outbound ephemeral rule (stateless proof) ===\n"
  aws ec2 delete-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --egress --rule-number 100
  run_probe
  aws ec2 create-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --egress --rule-number 100 --protocol 6 --rule-action allow --cidr-block "${CLIENT_CIDR}" --port-range "From=1024,To=65535"
  run_probe

  printf "\n=== E4: NACL rule 90 DENY vs rule 120 DENY (ordering proof) ===\n"
  aws ec2 create-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --ingress --rule-number 90 --protocol 6 --rule-action deny --cidr-block "${CLIENT_CIDR}" --port-range "From=8080,To=8080"
  run_probe
  aws ec2 delete-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --ingress --rule-number 90
  aws ec2 create-network-acl-entry --region "${LAB15_REGION}" --network-acl-id "${CUSTOM_NACL_ID}" --ingress --rule-number 120 --protocol 6 --rule-action deny --cidr-block "${CLIENT_CIDR}" --port-range "From=8080,To=8080"
  run_probe

  printf "\n=== E5: Summary complete ===\n"
} | redact_stream >> "${OUT_02}"

# --- 03: Cleanup & verification ---
cleanup
trap - EXIT INT TERM

OUT_03="${OUTPUT_DIR}/03-cleanup-verify.txt"
write_header "${OUT_03}" "Day 15 Step 03: Cleanup Verification"
REMAINING_VPC="$(aws ec2 describe-vpcs --region "${LAB15_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true)"
if [[ -z "${REMAINING_VPC}" ]]; then
  printf "Remaining lab15- VPC count: 0\nnone remaining\n" >> "${OUT_03}"
else
  printf "REMAINING: %s\n" "${REMAINING_VPC}" | redact_stream >> "${OUT_03}"
fi

echo "Day 15 SG vs NACL lab complete."

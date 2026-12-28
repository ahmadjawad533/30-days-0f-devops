#!/usr/bin/env bash
set -u

# Day 17 Web Lab: EC2 + Nginx + Gunicorn + TLS.
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"
TMP_SSH_DIR="${TMP_DIR}/ssh"
STATE_DIR="${TMP_DIR}/state"

PREFIX="lab17-"
TAG_KEY="project"
TAG_VALUE="30days-lab17"
SSH_USER="ec2-user"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws python3 ssh scp ssh-keygen; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

if [[ -z "${LAB17_REGION:-}" ]] || [[ -z "${LAB17_VPC_CIDR:-}" ]] || [[ -z "${LAB17_INSTANCE_TYPE:-}" ]] || [[ -z "${LAB17_ARCH:-}" ]] || [[ -z "${LAB17_SSH_CIDR:-}" ]] || [[ -z "${LAB17_TLS_MODE:-}" ]] || [[ -z "${LAB17_MAX_MINUTES:-}" ]]; then
  echo "Error: LAB17_REGION, LAB17_VPC_CIDR, LAB17_INSTANCE_TYPE, LAB17_ARCH, LAB17_SSH_CIDR, LAB17_TLS_MODE, LAB17_MAX_MINUTES are required." >&2
  exit 1
fi

if [[ "${LAB17_ARCH}" != "x86_64" ]] && [[ "${LAB17_ARCH}" != "arm64" ]]; then
  echo "Error: LAB17_ARCH must be x86_64 or arm64." >&2
  exit 1
fi

if [[ "${LAB17_SSH_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB17_SSH_CIDR}" == "::/0" ]] || ! [[ "${LAB17_SSH_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: LAB17_SSH_CIDR must be a single IPv4 /32 CIDR." >&2
  exit 1
fi

if [[ "${LAB17_TLS_MODE}" != "selfsigned" ]] && [[ "${LAB17_TLS_MODE}" != "staging" ]] && [[ "${LAB17_TLS_MODE}" != "production" ]]; then
  echo "Error: LAB17_TLS_MODE must be selfsigned, staging, or production." >&2
  exit 1
fi

if [[ "${LAB17_TLS_MODE}" == "production" ]] && [[ ! -f "${STATE_DIR}/staging-ok" ]]; then
  echo "Error: Refusing production TLS mode until tmp/state/staging-ok exists from a successful staging run." >&2
  exit 1
fi

if [[ "${LAB17_TLS_MODE}" == "staging" ]] || [[ "${LAB17_TLS_MODE}" == "production" ]]; then
  if [[ -z "${LAB17_DOMAIN:-}" ]] || [[ -z "${LAB17_EMAIL:-}" ]] || [[ "${LAB17_ACCEPT_LE_TOS:-}" != "yes" ]]; then
    echo "Error: LAB17_DOMAIN, LAB17_EMAIL, and LAB17_ACCEPT_LE_TOS=yes are required for ${LAB17_TLS_MODE}." >&2
    exit 1
  fi
fi

printf "WARNING: This lab creates a BILLABLE EC2 instance with ports 80/443 open in %s.\nType 'yes' to continue: " "${LAB17_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

redact_stream() {
  sed -E \
    -e 's/[0-9]{12}/<redacted-account-id>/g' \
    -e 's/(AKIA|ASIA)[A-Z0-9]{16}/<redacted-key>/g' \
    -e 's/[A-Za-z0-9+/=_-]{100,}/<redacted-token>/g' \
    -e 's/arn:aws(-[a-z]+)?:[^[:space:]"'"'"']+/<redacted-arn>/g' \
    -e 's/\b(vpc|subnet|i|sg|vol|snap|ami|igw|rtb|rtbassoc)-[0-9a-f]{8,17}\b/<redacted-resource-id>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  {
    printf "# %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "$1"
}

VPC_ID="" IGW_ID="" SUB_ID="" RT_ID="" ASSOC_ID="" SG_ID="" INST_ID=""

cleanup() {
  set +u
  if [[ -n "${INST_ID}" ]]; then
    aws ec2 terminate-instances --region "${LAB17_REGION}" --instance-ids "${INST_ID}" >/dev/null 2>&1 || true
    aws ec2 wait instance-terminated --region "${LAB17_REGION}" --instance-ids "${INST_ID}" 2>/dev/null || true
  fi
  [[ -n "${SG_ID}" ]] && aws ec2 delete-security-group --region "${LAB17_REGION}" --group-id "${SG_ID}" 2>/dev/null || true
  aws ec2 delete-key-pair --region "${LAB17_REGION}" --key-name "${PREFIX}key" 2>/dev/null || true
  [[ -n "${ASSOC_ID}" ]] && aws ec2 disassociate-route-table --region "${LAB17_REGION}" --association-id "${ASSOC_ID}" 2>/dev/null || true
  [[ -n "${RT_ID}" ]] && aws ec2 delete-route-table --region "${LAB17_REGION}" --route-table-id "${RT_ID}" 2>/dev/null || true
  [[ -n "${SUB_ID}" ]] && aws ec2 delete-subnet --region "${LAB17_REGION}" --subnet-id "${SUB_ID}" 2>/dev/null || true
  if [[ -n "${IGW_ID}" ]] && [[ -n "${VPC_ID}" ]]; then
    aws ec2 detach-internet-gateway --region "${LAB17_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB17_REGION}" --internet-gateway-id "${IGW_ID}" 2>/dev/null || true
  fi
  [[ -n "${VPC_ID}" ]] && aws ec2 delete-vpc --region "${LAB17_REGION}" --vpc-id "${VPC_ID}" 2>/dev/null || true
  rm -rf "${TMP_SSH_DIR}" "${TMP_DIR}/stage"
  printf "\n**REMINDER: If you created a DNS A record, REMOVE IT NOW.**\n" > /dev/tty || true
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}" "${TMP_SSH_DIR}" "${STATE_DIR}" "${TMP_DIR}/stage"
chmod 700 "${TMP_DIR}" "${TMP_SSH_DIR}"

EXISTING_CIDRS="$(aws ec2 describe-vpcs --region "${LAB17_REGION}" --query 'Vpcs[].CidrBlock' --output text)"
PLAN_JSON="$(printf "%s\n" "${EXISTING_CIDRS}" | python3 "${DAY_DIR}/cidr_plan.py" --vpc-cidr "${LAB17_VPC_CIDR}" --existing-cidrs-stdin)"
PUB_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["public_subnet"])')"

VPC_ID="$(aws ec2 create-vpc --region "${LAB17_REGION}" --cidr-block "${LAB17_VPC_CIDR}" --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PREFIX}vpc},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Vpc.VpcId' --output text)"
AZ="$(aws ec2 describe-availability-zones --region "${LAB17_REGION}" --filters "Name=state,Values=available" --query 'AvailabilityZones[0].ZoneName' --output text)"
SUB_ID="$(aws ec2 create-subnet --region "${LAB17_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PUB_CIDR}" --availability-zone "${AZ}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}pub},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
IGW_ID="$(aws ec2 create-internet-gateway --region "${LAB17_REGION}" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PREFIX}igw},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'InternetGateway.InternetGatewayId' --output text)"
aws ec2 attach-internet-gateway --region "${LAB17_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"
RT_ID="$(aws ec2 create-route-table --region "${LAB17_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
aws ec2 create-route --region "${LAB17_REGION}" --route-table-id "${RT_ID}" --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null
ASSOC_ID="$(aws ec2 associate-route-table --region "${LAB17_REGION}" --route-table-id "${RT_ID}" --subnet-id "${SUB_ID}" --query 'AssociationId' --output text)"

SG_ID="$(aws ec2 create-security-group --region "${LAB17_REGION}" --group-name "${PREFIX}web-sg" --description "SSH /32 and HTTP/HTTPS" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}web-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
aws ec2 authorize-security-group-ingress --region "${LAB17_REGION}" --group-id "${SG_ID}" --protocol tcp --port 22 --cidr "${LAB17_SSH_CIDR}" >/dev/null
aws ec2 authorize-security-group-ingress --region "${LAB17_REGION}" --group-id "${SG_ID}" --protocol tcp --port 80 --cidr "0.0.0.0/0" >/dev/null
aws ec2 authorize-security-group-ingress --region "${LAB17_REGION}" --group-id "${SG_ID}" --protocol tcp --port 443 --cidr "0.0.0.0/0" >/dev/null

ssh-keygen -t ed25519 -N "" -f "${TMP_SSH_DIR}/lab17-key" -C "lab17-temp" >/dev/null
chmod 600 "${TMP_SSH_DIR}/lab17-key"
aws ec2 import-key-pair --region "${LAB17_REGION}" --key-name "${PREFIX}key" --public-key-material "fileb://${TMP_SSH_DIR}/lab17-key.pub" --tag-specifications "ResourceType=key-pair,Tags=[{Key=Name,Value=${PREFIX}key},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" >/dev/null

SSM_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB17_ARCH}"
INST_ID="$(aws ec2 run-instances --region "${LAB17_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB17_INSTANCE_TYPE}" --key-name "${PREFIX}key" --subnet-id "${SUB_ID}" --security-group-ids "${SG_ID}" --associate-public-ip-address --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}web},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Instances[0].InstanceId' --output text)"
aws ec2 wait instance-status-ok --region "${LAB17_REGION}" --instance-ids "${INST_ID}"

PUB_IP="$(aws ec2 describe-instances --region "${LAB17_REGION}" --instance-ids "${INST_ID}" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
printf "Instance Public IP (tty only): %s\n" "${PUB_IP}" > /dev/tty

SNAME="${LAB17_DOMAIN:-_}"
sed -e "s|@SERVER_NAME@|${SNAME}|g" "${DAY_DIR}/deploy/nginx-http-bootstrap.conf.template" > "${TMP_DIR}/stage/nginx-http-bootstrap.conf"
cp "${DAY_DIR}/app/app.py" "${DAY_DIR}/deploy/lab17-app.service" "${DAY_DIR}/deploy/nginx-tls.conf.template" "${DAY_DIR}/deploy/remote-setup.sh" "${DAY_DIR}/deploy/remote-tls.sh" "${DAY_DIR}/deploy/remote-verify.sh" "${TMP_DIR}/stage/"

scp -i "${TMP_SSH_DIR}/lab17-key" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" -r "${TMP_DIR}/stage" "${SSH_USER}@${PUB_IP}:/tmp/lab17-stage" >/dev/null

OUT_02="${OUTPUT_DIR}/02-setup.txt"
write_header "${OUT_02}" "Day 17 Step 02: App & Nginx Bootstrap"
ssh -i "${TMP_SSH_DIR}/lab17-key" -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" -o ForwardAgent=no "${SSH_USER}@${PUB_IP}" \
  "sudo bash /tmp/lab17-stage/remote-setup.sh" 2>&1 | redact_stream >> "${OUT_02}"

if [[ "${LAB17_TLS_MODE}" != "selfsigned" ]]; then
  printf "Point your DNS A record for your domain to %s, then press Enter to continue..." "${PUB_IP}" > /dev/tty
  read -r _
fi

OUT_03="${OUTPUT_DIR}/03-tls-verify.txt"
write_header "${OUT_03}" "Day 17 Step 03: TLS Configuration & Verify (${LAB17_TLS_MODE})"
if ssh -i "${TMP_SSH_DIR}/lab17-key" -o UserKnownHostsFile="${TMP_SSH_DIR}/known_hosts" -o ForwardAgent=no "${SSH_USER}@${PUB_IP}" \
  "sudo bash /tmp/lab17-stage/remote-tls.sh '${LAB17_TLS_MODE}' '${LAB17_DOMAIN:-}' '${LAB17_EMAIL:-}' '${LAB17_ACCEPT_LE_TOS:-no}' && sudo bash /tmp/lab17-stage/remote-verify.sh" 2>&1 | redact_stream >> "${OUT_03}"; then
  if [[ "${LAB17_TLS_MODE}" == "staging" ]]; then
    touch "${STATE_DIR}/staging-ok"
  fi
fi

cleanup
trap - EXIT INT TERM

OUT_04="${OUTPUT_DIR}/04-cleanup-verify.txt"
write_header "${OUT_04}" "Day 17 Step 04: Cleanup Verification"
REMAINING_VPC="$(aws ec2 describe-vpcs --region "${LAB17_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true)"
if [[ -z "${REMAINING_VPC}" ]]; then
  printf "Remaining lab17- VPC count: 0\nnone remaining\n" >> "${OUT_04}"
else
  printf "REMAINING: %s\n" "${REMAINING_VPC}" | redact_stream >> "${OUT_04}"
fi

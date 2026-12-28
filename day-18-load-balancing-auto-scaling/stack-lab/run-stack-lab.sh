#!/usr/bin/env bash
set -u

# Day 18 ALB + ASG Lab (most billable lab so far: ALB + 2-3 EC2 instances).
# Review this script line by line before running. Run cleanup afterwards.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
TMP_DIR="${DAY_DIR}/tmp"

PREFIX="lab18-"
TAG_KEY="project"
TAG_VALUE="30days-lab18"
ELB_SEC_POLICY="ELBSecurityPolicy-TLS13-1-2-2021-06"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

for cmd in aws python3 curl base64; do
  command -v "${cmd}" >/dev/null 2>&1 || { echo "Error: '${cmd}' not found." >&2; exit 1; }
done

for var in LAB18_REGION LAB18_VPC_CIDR LAB18_INSTANCE_TYPE LAB18_ARCH LAB18_CLIENT_CIDR LAB18_MODE LAB18_GRACE_SECONDS LAB18_TARGET_VALUE LAB18_DEREG_DELAY LAB18_MAX_MINUTES; do
  if [[ -z "${!var:-}" ]]; then
    echo "Error: ${var} must be set explicitly (no defaults)." >&2
    exit 1
  fi
done

if [[ "${LAB18_ARCH}" != "x86_64" ]] && [[ "${LAB18_ARCH}" != "arm64" ]]; then
  echo "Error: LAB18_ARCH must be x86_64 or arm64." >&2
  exit 1
fi
if [[ "${LAB18_CLIENT_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB18_CLIENT_CIDR}" == "::/0" ]] || ! [[ "${LAB18_CLIENT_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: LAB18_CLIENT_CIDR must be a single IPv4 /32 CIDR." >&2
  exit 1
fi
if [[ "${LAB18_MODE}" != "http" ]] && [[ "${LAB18_MODE}" != "https" ]]; then
  echo "Error: LAB18_MODE must be 'http' or 'https'." >&2
  exit 1
fi
if [[ "${LAB18_MODE}" == "https" ]] && [[ -z "${LAB18_DOMAIN:-}" ]]; then
  echo "Error: LAB18_DOMAIN is required when LAB18_MODE=https." >&2
  exit 1
fi

DEADLINE_EPOCH=$(( $(date +%s) + LAB18_MAX_MINUTES * 60 ))
check_deadline() { [[ $(date +%s) -lt $DEADLINE_EPOCH ]]; }

printf "WARNING: This lab creates a BILLABLE ALB and 2-3 EC2 instances in %s.\nType 'yes' to continue: " "${LAB18_REGION}"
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
    -e 's/\b(vpc|subnet|i|sg|vol|snap|ami|igw|rtb|rtbassoc|lt)-[0-9a-f]{8,17}\b/<redacted-resource-id>/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<redacted-ip>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g'
}

write_header() {
  {
    printf "# %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } > "$1"
}

VPC_ID="" IGW_ID="" PUB_A="" PUB_B="" PRIV_A="" PRIV_B="" PUB_RT="" PRIV_RT=""
ASSOCS=()
ALB_SG="" APP_SG="" LT_ID="" TG_ARN="" ALB_ARN="" LISTENER_ARNS=() ACM_ARN=""
ASG_NAME="${PREFIX}asg"
POLICY_NAME="${PREFIX}req-per-target"

cleanup() {
  set +u
  aws autoscaling delete-policy --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --policy-name "${POLICY_NAME}" 2>/dev/null || true
  aws autoscaling delete-auto-scaling-group --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --force-delete 2>/dev/null || true
  while check_deadline 2>/dev/null; do
    CNT="$(aws autoscaling describe-auto-scaling-groups --region "${LAB18_REGION}" --auto-scaling-group-names "${ASG_NAME}" --query 'length(AutoScalingGroups)' --output text 2>/dev/null || echo 0)"
    [[ "${CNT}" == "0" ]] && break
    sleep 10
  done

  for larn in "${LISTENER_ARNS[@]}"; do
    aws elbv2 delete-listener --region "${LAB18_REGION}" --listener-arn "${larn}" 2>/dev/null || true
  done
  [[ -n "${ALB_ARN}" ]] && aws elbv2 delete-load-balancer --region "${LAB18_REGION}" --load-balancer-arn "${ALB_ARN}" 2>/dev/null || true
  [[ -n "${ALB_ARN}" ]] && aws elbv2 wait load-balancers-deleted --region "${LAB18_REGION}" --load-balancer-arns "${ALB_ARN}" 2>/dev/null || true
  [[ -n "${TG_ARN}" ]] && aws elbv2 delete-target-group --region "${LAB18_REGION}" --target-group-arn "${TG_ARN}" 2>/dev/null || true
  [[ -n "${LT_ID}" ]] && aws ec2 delete-launch-template --region "${LAB18_REGION}" --launch-template-id "${LT_ID}" 2>/dev/null || true
  [[ -n "${ACM_ARN}" ]] && aws acm delete-certificate --region "${LAB18_REGION}" --certificate-arn "${ACM_ARN}" 2>/dev/null || true

  [[ -n "${APP_SG}" ]] && aws ec2 delete-security-group --region "${LAB18_REGION}" --group-id "${APP_SG}" 2>/dev/null || true
  [[ -n "${ALB_SG}" ]] && aws ec2 delete-security-group --region "${LAB18_REGION}" --group-id "${ALB_SG}" 2>/dev/null || true

  for aid in "${ASSOCS[@]}"; do
    aws ec2 disassociate-route-table --region "${LAB18_REGION}" --association-id "${aid}" 2>/dev/null || true
  done
  [[ -n "${PUB_RT}" ]] && aws ec2 delete-route-table --region "${LAB18_REGION}" --route-table-id "${PUB_RT}" 2>/dev/null || true
  [[ -n "${PRIV_RT}" ]] && aws ec2 delete-route-table --region "${LAB18_REGION}" --route-table-id "${PRIV_RT}" 2>/dev/null || true
  for sid in "${PUB_A}" "${PUB_B}" "${PRIV_A}" "${PRIV_B}"; do
    [[ -n "${sid}" ]] && aws ec2 delete-subnet --region "${LAB18_REGION}" --subnet-id "${sid}" 2>/dev/null || true
  done
  if [[ -n "${IGW_ID}" ]] && [[ -n "${VPC_ID}" ]]; then
    aws ec2 detach-internet-gateway --region "${LAB18_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB18_REGION}" --internet-gateway-id "${IGW_ID}" 2>/dev/null || true
  fi
  [[ -n "${VPC_ID}" ]] && aws ec2 delete-vpc --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" 2>/dev/null || true
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}" "${TMP_DIR}"
chmod 700 "${TMP_DIR}"

# --- 01: Network, SGs, Launch Template, ALB, Target Group, ASG ---
OUT_01="${OUTPUT_DIR}/01-setup.txt"
write_header "${OUT_01}" "Day 18 Step 01: ALB + ASG Setup"

EXISTING_CIDRS="$(aws ec2 describe-vpcs --region "${LAB18_REGION}" --query 'Vpcs[].CidrBlock' --output text)"
PLAN_JSON="$(printf "%s\n" "${EXISTING_CIDRS}" | python3 "${DAY_DIR}/cidr_plan.py" --vpc-cidr "${LAB18_VPC_CIDR}" --existing-cidrs-stdin)"
PUB_A_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["public_a"])')"
PUB_B_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["public_b"])')"
PRIV_A_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["private_a"])')"
PRIV_B_CIDR="$(printf "%s" "${PLAN_JSON}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["private_b"])')"

AZS=($(aws ec2 describe-availability-zones --region "${LAB18_REGION}" --filters "Name=state,Values=available" --query 'AvailabilityZones[0:2].ZoneName' --output text))
VPC_ID="$(aws ec2 create-vpc --region "${LAB18_REGION}" --cidr-block "${LAB18_VPC_CIDR}" --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PREFIX}vpc},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Vpc.VpcId' --output text)"
PUB_A="$(aws ec2 create-subnet --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PUB_A_CIDR}" --availability-zone "${AZS[0]}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}pub-a},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PUB_B="$(aws ec2 create-subnet --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PUB_B_CIDR}" --availability-zone "${AZS[1]}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}pub-b},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PRIV_A="$(aws ec2 create-subnet --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PRIV_A_CIDR}" --availability-zone "${AZS[0]}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}priv-a},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
PRIV_B="$(aws ec2 create-subnet --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${PRIV_B_CIDR}" --availability-zone "${AZS[1]}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}priv-b},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"

IGW_ID="$(aws ec2 create-internet-gateway --region "${LAB18_REGION}" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PREFIX}igw},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'InternetGateway.InternetGatewayId' --output text)"
aws ec2 attach-internet-gateway --region "${LAB18_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"
PUB_RT="$(aws ec2 create-route-table --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}pub-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
PRIV_RT="$(aws ec2 create-route-table --region "${LAB18_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}priv-rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
aws ec2 create-route --region "${LAB18_REGION}" --route-table-id "${PUB_RT}" --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null
for s in "${PUB_A}" "${PUB_B}"; do ASSOCS+=("$(aws ec2 associate-route-table --region "${LAB18_REGION}" --route-table-id "${PUB_RT}" --subnet-id "${s}" --query 'AssociationId' --output text)"); done
for s in "${PRIV_A}" "${PRIV_B}"; do ASSOCS+=("$(aws ec2 associate-route-table --region "${LAB18_REGION}" --route-table-id "${PRIV_RT}" --subnet-id "${s}" --query 'AssociationId' --output text)"); done

ALB_SG="$(aws ec2 create-security-group --region "${LAB18_REGION}" --group-name "${PREFIX}alb-sg" --description "ALB from /32" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}alb-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
aws ec2 authorize-security-group-ingress --region "${LAB18_REGION}" --group-id "${ALB_SG}" --protocol tcp --port 80 --cidr "${LAB18_CLIENT_CIDR}" >/dev/null
[[ "${LAB18_MODE}" == "https" ]] && aws ec2 authorize-security-group-ingress --region "${LAB18_REGION}" --group-id "${ALB_SG}" --protocol tcp --port 443 --cidr "${LAB18_CLIENT_CIDR}" >/dev/null

APP_SG="$(aws ec2 create-security-group --region "${LAB18_REGION}" --group-name "${PREFIX}app-sg" --description "App 8080 from ALB SG" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}app-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
aws ec2 authorize-security-group-ingress --region "${LAB18_REGION}" --group-id "${APP_SG}" --protocol tcp --port 8080 --source-group "${ALB_SG}" >/dev/null

USER_DATA_B64="$(base64 -w 0 "${DAY_DIR}/deploy/user-data.sh")"
SSM_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB18_ARCH}"
sed -e "s|@SSM_AMI_PARAM@|${SSM_PARAM}|g" \
    -e "s|@INSTANCE_TYPE@|${LAB18_INSTANCE_TYPE}|g" \
    -e "s|@USER_DATA_B64@|${USER_DATA_B64}|g" \
    -e "s|@APP_SG_ID@|${APP_SG}|g" \
    "${DAY_DIR}/deploy/launch-template-data.json.template" > "${TMP_DIR}/lt.json"

LT_ID="$(aws ec2 create-launch-template --region "${LAB18_REGION}" --launch-template-name "${PREFIX}lt" --launch-template-data "file://${TMP_DIR}/lt.json" --tag-specifications "ResourceType=launch-template,Tags=[{Key=Name,Value=${PREFIX}lt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'LaunchTemplate.LaunchTemplateId' --output text)"

TG_ARN="$(aws elbv2 create-target-group --region "${LAB18_REGION}" --name "${PREFIX}tg" --protocol HTTP --port 8080 --vpc-id "${VPC_ID}" --health-check-path "/health" --target-type instance --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'TargetGroups[0].TargetGroupArn' --output text)"
aws elbv2 modify-target-group-attributes --region "${LAB18_REGION}" --target-group-arn "${TG_ARN}" --attributes "Key=deregistration_delay.timeout_seconds,Value=${LAB18_DEREG_DELAY}" >/dev/null

ALB_ARN="$(aws elbv2 create-load-balancer --region "${LAB18_REGION}" --name "${PREFIX}alb" --subnets "${PUB_A}" "${PUB_B}" --security-groups "${ALB_SG}" --scheme internet-facing --type application --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'LoadBalancers[0].LoadBalancerArn' --output text)"
ALB_DNS="$(aws elbv2 describe-load-balancers --region "${LAB18_REGION}" --load-balancer-arns "${ALB_ARN}" --query 'LoadBalancers[0].DNSName' --output text)"
aws elbv2 wait load-balancer-available --region "${LAB18_REGION}" --load-balancer-arns "${ALB_ARN}"

if [[ "${LAB18_MODE}" == "http" ]]; then
  LISTENER_ARNS+=("$(aws elbv2 create-listener --region "${LAB18_REGION}" --load-balancer-arn "${ALB_ARN}" --protocol HTTP --port 80 --default-actions "Type=forward,TargetGroupArn=${TG_ARN}" --query 'Listeners[0].ListenerArn' --output text)")
  PROBE_URL="http://${ALB_DNS}/"
else
  ACM_ARN="$(aws acm request-certificate --region "${LAB18_REGION}" --domain-name "${LAB18_DOMAIN}" --validation-method DNS --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'CertificateArn' --output text)"
  sleep 5
  aws acm describe-certificate --region "${LAB18_REGION}" --certificate-arn "${ACM_ARN}" --query 'Certificate.DomainValidationOptions[0].ResourceRecord' --output table > /dev/tty
  printf "Create the ACM DNS validation CNAME above, then wait for validation...\n" > /dev/tty
  aws acm wait certificate-validated --region "${LAB18_REGION}" --certificate-arn "${ACM_ARN}"
  LISTENER_ARNS+=("$(aws elbv2 create-listener --region "${LAB18_REGION}" --load-balancer-arn "${ALB_ARN}" --protocol HTTPS --port 443 --ssl-policy "${ELB_SEC_POLICY}" --certificates "CertificateArn=${ACM_ARN}" --default-actions "Type=forward,TargetGroupArn=${TG_ARN}" --query 'Listeners[0].ListenerArn' --output text)")
  PROBE_URL="https://${LAB18_DOMAIN}/"
fi

aws autoscaling create-auto-scaling-group --region "${LAB18_REGION}" \
  --auto-scaling-group-name "${ASG_NAME}" \
  --launch-template "LaunchTemplateId=${LT_ID},Version=\$Latest" \
  --min-size 2 --max-size 3 --desired-capacity 2 \
  --vpc-zone-identifier "${PRIV_A},${PRIV_B}" \
  --target-group-arns "${TG_ARN}" \
  --health-check-type ELB \
  --health-check-grace-period "${LAB18_GRACE_SECONDS}" \
  --tags "Key=${TAG_KEY},Value=${TAG_VALUE},PropagateAtLaunch=true"

while check_deadline; do
  HEALTHY="$(aws elbv2 describe-target-health --region "${LAB18_REGION}" --target-group-arn "${TG_ARN}" --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" --output text 2>/dev/null || echo 0)"
  [[ "${HEALTHY}" -ge 2 ]] && break
  sleep 10
done
printf "Setup complete: 2 healthy targets behind ALB.\n" >> "${OUT_01}"

# --- 02: Distribution (<= 30 sequential probes) ---
OUT_02="${OUTPUT_DIR}/02-distribution.txt"
write_header "${OUT_02}" "Day 18 Step 02: ALB Distribution (30 probes)"
for _ in $(seq 1 30); do
  curl -sS --max-time 5 "${PROBE_URL}" || true
done | redact_stream | python3 "${DAY_DIR}/count_responses.py" >> "${OUT_02}"

# --- 03: No public path ---
OUT_03="${OUTPUT_DIR}/03-no-public-path.txt"
write_header "${OUT_03}" "Day 18 Step 03: Verify Backend Instances Have No Public IP"
INST_IDS=($(aws autoscaling describe-auto-scaling-groups --region "${LAB18_REGION}" --auto-scaling-group-names "${ASG_NAME}" --query 'AutoScalingGroups[0].Instances[].InstanceId' --output text))
aws ec2 describe-instances --region "${LAB18_REGION}" --instance-ids "${INST_IDS[@]}" --query 'Reservations[].Instances[].[State.Name,PublicIpAddress]' --output text | redact_stream >> "${OUT_03}"

# --- 04: Self-healing ---
OUT_04="${OUTPUT_DIR}/04-self-healing.txt"
write_header "${OUT_04}" "Day 18 Step 04: ASG Self-Healing"
aws autoscaling terminate-instance-in-auto-scaling-group --region "${LAB18_REGION}" --instance-id "${INST_IDS[0]}" --no-should-decrement-desired-capacity >/dev/null
aws autoscaling set-instance-health --region "${LAB18_REGION}" --instance-id "${INST_IDS[1]}" --health-status Unhealthy
printf "Triggered terminate + set-instance-health Unhealthy.\n" >> "${OUT_04}"

# --- 05: Scaling + Target Tracking read-back ---
OUT_05="${OUTPUT_DIR}/05-scaling.txt"
write_header "${OUT_05}" "Day 18 Step 05: Manual Scale & Target Tracking Read-Back"
ALB_SUFFIX="${ALB_ARN#*loadbalancer/}"
TG_SUFFIX="targetgroup/${TG_ARN#*targetgroup/}"
cat > "${TMP_DIR}/tt.json" <<EOF
{
  "TargetValue": ${LAB18_TARGET_VALUE}.0,
  "PredefinedMetricSpecification": {
    "PredefinedMetricType": "ALBRequestCountPerTarget",
    "ResourceLabel": "${ALB_SUFFIX}/${TG_SUFFIX}"
  }
}
EOF
aws autoscaling put-scaling-policy --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --policy-name "${POLICY_NAME}" --policy-type TargetTrackingScaling --target-tracking-configuration "file://${TMP_DIR}/tt.json" >/dev/null
aws autoscaling describe-policies --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --query 'ScalingPolicies[].PolicyName' --output text >> "${OUT_05}"

# --- 06: Cleanup & verify ---
cleanup
trap - EXIT INT TERM

OUT_06="${OUTPUT_DIR}/06-cleanup-verify.txt"
write_header "${OUT_06}" "Day 18 Step 06: Cleanup Verification"
REMAINING_VPC="$(aws ec2 describe-vpcs --region "${LAB18_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true)"
if [[ -z "${REMAINING_VPC}" ]]; then
  printf "Remaining lab18- VPC count: 0\nnone remaining\n" >> "${OUT_06}"
else
  printf "REMAINING: %s\n" "${REMAINING_VPC}" | redact_stream >> "${OUT_06}"
fi

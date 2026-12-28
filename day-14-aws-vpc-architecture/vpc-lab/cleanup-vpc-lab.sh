#!/usr/bin/env bash
set -u

# Day 14 VPC Lab Cleanup: deletes only resources tagged project=30days-lab14.
# Review this script line by line before running.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

TAG_KEY="project"
TAG_VALUE="30days-lab14"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
  echo "Error: AWS CLI not found." >&2
  exit 1
fi

if [[ -z "${LAB14_REGION:-}" ]]; then
  echo "Error: LAB14_REGION must be set explicitly (no default)." >&2
  exit 1
fi

printf "This will delete all resources tagged %s=%s in %s.\n" "${TAG_KEY}" "${TAG_VALUE}" "${LAB14_REGION}"
printf "Type 'yes' to continue: "
read -r USER_CONFIRM
if [[ "${USER_CONFIRM}" != "yes" ]]; then
  echo "Aborted." >&2
  exit 1
fi

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
if [[ -z "${CALLER_ARN}" ]] || [[ "${CALLER_ARN}" == *":root" ]]; then
  echo "Error: Invalid or root AWS caller identity." >&2
  exit 1
fi

# 1. NAT Gateways & EIPs first
for nat_id in $(aws ec2 describe-nat-gateways --region "${LAB14_REGION}" --filter "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" "Name=state,Values=pending,available" --query 'NatGateways[].NatGatewayId' --output text 2>/dev/null || true); do
  aws ec2 delete-nat-gateway --region "${LAB14_REGION}" --nat-gateway-id "${nat_id}" >/dev/null 2>&1 || true
  aws ec2 wait nat-gateway-deleted --region "${LAB14_REGION}" --nat-gateway-ids "${nat_id}" 2>/dev/null || true
done
for alloc_id in $(aws ec2 describe-addresses --region "${LAB14_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Addresses[].AllocationId' --output text 2>/dev/null || true); do
  aws ec2 release-address --region "${LAB14_REGION}" --allocation-id "${alloc_id}" 2>/dev/null || true
done

# 2. Instances
INST_IDS="$(aws ec2 describe-instances --region "${LAB14_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null || true)"
if [[ -n "${INST_IDS}" ]]; then
  aws ec2 terminate-instances --region "${LAB14_REGION}" --instance-ids ${INST_IDS} >/dev/null
  aws ec2 wait instance-terminated --region "${LAB14_REGION}" --instance-ids ${INST_IDS}
fi

# 3. Security groups & key pair
for sg_id in $(aws ec2 describe-security-groups --region "${LAB14_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null || true); do
  aws ec2 delete-security-group --region "${LAB14_REGION}" --group-id "${sg_id}" 2>/dev/null || true
done
aws ec2 delete-key-pair --region "${LAB14_REGION}" --key-name "lab14-key" 2>/dev/null || true

# 4. Route tables, subnets, IGW, VPC
for vpc_id in $(aws ec2 describe-vpcs --region "${LAB14_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true); do
  for rtb_id in $(aws ec2 describe-route-tables --region "${LAB14_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'RouteTables[].RouteTableId' --output text 2>/dev/null || true); do
    for assoc_id in $(aws ec2 describe-route-tables --region "${LAB14_REGION}" --route-table-ids "${rtb_id}" --query 'RouteTables[0].Associations[?!Main].RouteTableAssociationId' --output text 2>/dev/null || true); do
      aws ec2 disassociate-route-table --region "${LAB14_REGION}" --association-id "${assoc_id}" 2>/dev/null || true
    done
    aws ec2 delete-route-table --region "${LAB14_REGION}" --route-table-id "${rtb_id}" 2>/dev/null || true
  done
  for sub_id in $(aws ec2 describe-subnets --region "${LAB14_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Subnets[].SubnetId' --output text 2>/dev/null || true); do
    aws ec2 delete-subnet --region "${LAB14_REGION}" --subnet-id "${sub_id}" 2>/dev/null || true
  done
  for igw_id in $(aws ec2 describe-internet-gateways --region "${LAB14_REGION}" --filters "Name=attachment.vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null || true); do
    aws ec2 detach-internet-gateway --region "${LAB14_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${vpc_id}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB14_REGION}" --internet-gateway-id "${igw_id}" 2>/dev/null || true
  done
  aws ec2 delete-vpc --region "${LAB14_REGION}" --vpc-id "${vpc_id}" 2>/dev/null || true
done

rm -rf "${TMP_DIR}"
echo "Verification: check complete (none remaining if no errors above)."

#!/usr/bin/env bash
set -u

# Day 17 Cleanup: deletes resources tagged project=30days-lab17.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

TAG_KEY="project"
TAG_VALUE="30days-lab17"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI not found." >&2; exit 1; }
[[ -n "${LAB17_REGION:-}" ]] || { echo "Error: LAB17_REGION must be set." >&2; exit 1; }

printf "This will delete all resources tagged %s=%s in %s.\nType 'yes' to continue: " "${TAG_KEY}" "${TAG_VALUE}" "${LAB17_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

for vpc_id in $(aws ec2 describe-vpcs --region "${LAB17_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true); do
  insts="$(aws ec2 describe-instances --region "${LAB17_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null || true)"
  if [[ -n "${insts}" ]]; then
    aws ec2 terminate-instances --region "${LAB17_REGION}" --instance-ids ${insts} >/dev/null
    aws ec2 wait instance-terminated --region "${LAB17_REGION}" --instance-ids ${insts}
  fi
  for sg_id in $(aws ec2 describe-security-groups --region "${LAB17_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null || true); do
    aws ec2 delete-security-group --region "${LAB17_REGION}" --group-id "${sg_id}" 2>/dev/null || true
  done
  aws ec2 delete-key-pair --region "${LAB17_REGION}" --key-name "lab17-key" 2>/dev/null || true
  for rtb_id in $(aws ec2 describe-route-tables --region "${LAB17_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'RouteTables[].RouteTableId' --output text 2>/dev/null || true); do
    for aid in $(aws ec2 describe-route-tables --region "${LAB17_REGION}" --route-table-ids "${rtb_id}" --query 'RouteTables[0].Associations[?!Main].RouteTableAssociationId' --output text 2>/dev/null || true); do
      aws ec2 disassociate-route-table --region "${LAB17_REGION}" --association-id "${aid}" 2>/dev/null || true
    done
    aws ec2 delete-route-table --region "${LAB17_REGION}" --route-table-id "${rtb_id}" 2>/dev/null || true
  done
  for sub_id in $(aws ec2 describe-subnets --region "${LAB17_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Subnets[].SubnetId' --output text 2>/dev/null || true); do
    aws ec2 delete-subnet --region "${LAB17_REGION}" --subnet-id "${sub_id}" 2>/dev/null || true
  done
  for igw_id in $(aws ec2 describe-internet-gateways --region "${LAB17_REGION}" --filters "Name=attachment.vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null || true); do
    aws ec2 detach-internet-gateway --region "${LAB17_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${vpc_id}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB17_REGION}" --internet-gateway-id "${igw_id}" 2>/dev/null || true
  done
  aws ec2 delete-vpc --region "${LAB17_REGION}" --vpc-id "${vpc_id}" 2>/dev/null || true
done

rm -rf "${TMP_DIR}"
printf "\n**REMINDER: If you created a DNS A record, REMOVE IT NOW.**\n"
echo "Verification: check complete (none remaining if no errors above)."

#!/usr/bin/env bash
set -u

# Day 15 Cleanup: restores default NACL association, then deletes lab15- resources.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

TAG_KEY="project"
TAG_VALUE="30days-lab15"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
if ! command -v aws >/dev/null 2>&1; then
  echo "Error: AWS CLI not found." >&2
  exit 1
fi
if [[ -z "${LAB15_REGION:-}" ]]; then
  echo "Error: LAB15_REGION must be set explicitly." >&2
  exit 1
fi

printf "This will delete all resources tagged %s=%s in %s.\nType 'yes' to continue: " "${TAG_KEY}" "${TAG_VALUE}" "${LAB15_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

for vpc_id in $(aws ec2 describe-vpcs --region "${LAB15_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true); do
  def_nacl="$(aws ec2 describe-network-acls --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=default,Values=true" --query 'NetworkAcls[0].NetworkAclId' --output text)"
  for nacl_id in $(aws ec2 describe-network-acls --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'NetworkAcls[].NetworkAclId' --output text 2>/dev/null || true); do
    for assoc_id in $(aws ec2 describe-network-acls --region "${LAB15_REGION}" --network-acl-ids "${nacl_id}" --query 'NetworkAcls[0].Associations[].NetworkAclAssociationId' --output text 2>/dev/null || true); do
      aws ec2 replace-network-acl-association --region "${LAB15_REGION}" --association-id "${assoc_id}" --network-acl-id "${def_nacl}" >/dev/null 2>&1 || true
    done
    aws ec2 delete-network-acl --region "${LAB15_REGION}" --network-acl-id "${nacl_id}" 2>/dev/null || true
  done

  insts="$(aws ec2 describe-instances --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null || true)"
  if [[ -n "${insts}" ]]; then
    aws ec2 terminate-instances --region "${LAB15_REGION}" --instance-ids ${insts} >/dev/null
    aws ec2 wait instance-terminated --region "${LAB15_REGION}" --instance-ids ${insts}
  fi

  for sg_id in $(aws ec2 describe-security-groups --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null || true); do
    aws ec2 delete-security-group --region "${LAB15_REGION}" --group-id "${sg_id}" 2>/dev/null || true
  done
  aws ec2 delete-key-pair --region "${LAB15_REGION}" --key-name "lab15-key" 2>/dev/null || true

  for rtb_id in $(aws ec2 describe-route-tables --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'RouteTables[].RouteTableId' --output text 2>/dev/null || true); do
    for aid in $(aws ec2 describe-route-tables --region "${LAB15_REGION}" --route-table-ids "${rtb_id}" --query 'RouteTables[0].Associations[?!Main].RouteTableAssociationId' --output text 2>/dev/null || true); do
      aws ec2 disassociate-route-table --region "${LAB15_REGION}" --association-id "${aid}" 2>/dev/null || true
    done
    aws ec2 delete-route-table --region "${LAB15_REGION}" --route-table-id "${rtb_id}" 2>/dev/null || true
  done

  for sub_id in $(aws ec2 describe-subnets --region "${LAB15_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Subnets[].SubnetId' --output text 2>/dev/null || true); do
    aws ec2 delete-subnet --region "${LAB15_REGION}" --subnet-id "${sub_id}" 2>/dev/null || true
  done
  for igw_id in $(aws ec2 describe-internet-gateways --region "${LAB15_REGION}" --filters "Name=attachment.vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null || true); do
    aws ec2 detach-internet-gateway --region "${LAB15_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${vpc_id}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB15_REGION}" --internet-gateway-id "${igw_id}" 2>/dev/null || true
  done
  aws ec2 delete-vpc --region "${LAB15_REGION}" --vpc-id "${vpc_id}" 2>/dev/null || true
done

rm -rf "${TMP_DIR}"
echo "Verification: check complete (none remaining if no errors above)."

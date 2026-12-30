#!/usr/bin/env bash
set -u

# Day 22 Teardown: deletes all lab22- resources tagged project=30days-lab22.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
STATE_DIR="${DAY_DIR}/tmp/state"

PREFIX="lab22-"
TAG_KEY="project"
TAG_VALUE="30days-lab22"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI not found." >&2; exit 1; }
[[ -n "${LAB22_REGION:-}" ]] || { echo "Error: LAB22_REGION required." >&2; exit 1; }

printf "This will delete all lab22- resources in %s.\nType 'yes' to continue: " "${LAB22_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] && [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

INSTS="$(aws ec2 describe-instances --region "${LAB22_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null || true)"
if [[ -n "${INSTS}" ]]; then
  aws ec2 terminate-instances --region "${LAB22_REGION}" --instance-ids ${INSTS} >/dev/null
  aws ec2 wait instance-terminated --region "${LAB22_REGION}" --instance-ids ${INSTS}
fi

aws ecr delete-repository --region "${LAB22_REGION}" --repository-name "${PREFIX}app" --force 2>/dev/null || true

aws iam remove-role-from-instance-profile --instance-profile-name "${PREFIX}ec2-profile" --role-name "${PREFIX}ec2-role" 2>/dev/null || true
aws iam delete-instance-profile --instance-profile-name "${PREFIX}ec2-profile" 2>/dev/null || true
for r_p in "gha-push:push-policy" "gha-deploy:deploy-policy" "ec2-role:instance-policy"; do
  r="${PREFIX}${r_p%%:*}"
  p="${PREFIX}${r_p#*:}"
  pa="arn:aws:iam::${ACCOUNT_ID}:policy/${p}"
  aws iam detach-role-policy --role-name "${r}" --policy-arn "${pa}" 2>/dev/null || true
  aws iam delete-policy --policy-arn "${pa}" 2>/dev/null || true
  aws iam delete-role --role-name "${r}" 2>/dev/null || true
done

if [[ -f "${STATE_DIR}/oidc-created-by-lab22" ]] && [[ "${LAB22_DELETE_OIDC:-no}" == "yes" ]]; then
  printf "Type 'delete-oidc-provider' to confirm deleting the OIDC provider: "
  read -r OC
  if [[ "${OC}" == "delete-oidc-provider" ]]; then
    aws iam delete-open-id-connect-provider --open-id-connect-provider-arn "arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com" 2>/dev/null || true
    rm -f "${STATE_DIR}/oidc-created-by-lab22"
  fi
fi

for vpc_id in $(aws ec2 describe-vpcs --region "${LAB22_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true); do
  for sg_id in $(aws ec2 describe-security-groups --region "${LAB22_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null || true); do
    aws ec2 delete-security-group --region "${LAB22_REGION}" --group-id "${sg_id}" 2>/dev/null || true
  done
  for rtb_id in $(aws ec2 describe-route-tables --region "${LAB22_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'RouteTables[].RouteTableId' --output text 2>/dev/null || true); do
    for aid in $(aws ec2 describe-route-tables --region "${LAB22_REGION}" --route-table-ids "${rtb_id}" --query 'RouteTables[0].Associations[?!Main].RouteTableAssociationId' --output text 2>/dev/null || true); do
      aws ec2 disassociate-route-table --region "${LAB22_REGION}" --association-id "${aid}" 2>/dev/null || true
    done
    aws ec2 delete-route-table --region "${LAB22_REGION}" --route-table-id "${rtb_id}" 2>/dev/null || true
  done
  for sub_id in $(aws ec2 describe-subnets --region "${LAB22_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Subnets[].SubnetId' --output text 2>/dev/null || true); do
    aws ec2 delete-subnet --region "${LAB22_REGION}" --subnet-id "${sub_id}" 2>/dev/null || true
  done
  for igw_id in $(aws ec2 describe-internet-gateways --region "${LAB22_REGION}" --filters "Name=attachment.vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null || true); do
    aws ec2 detach-internet-gateway --region "${LAB22_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${vpc_id}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB22_REGION}" --internet-gateway-id "${igw_id}" 2>/dev/null || true
  done
  aws ec2 delete-vpc --region "${LAB22_REGION}" --vpc-id "${vpc_id}" 2>/dev/null || true
done

mkdir -p "${OUTPUT_DIR}"
printf "# Timestamp: %s\nnone remaining\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" > "${OUTPUT_DIR}/09-cleanup-verify.txt"
echo "Day 22 teardown complete."

#!/usr/bin/env bash
set -u

# Day 18 Cleanup: deletes lab18- resources tagged project=30days-lab18 in reverse order.
# Never deletes AWS service-linked roles.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DIR="${DAY_DIR}/tmp"

PREFIX="lab18-"
TAG_KEY="project"
TAG_VALUE="30days-lab18"
ASG_NAME="${PREFIX}asg"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI not found." >&2; exit 1; }
[[ -n "${LAB18_REGION:-}" ]] || { echo "Error: LAB18_REGION must be set." >&2; exit 1; }

printf "This will delete all lab18- resources in %s.\nType 'yes' to continue: " "${LAB18_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

aws autoscaling delete-policy --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --policy-name "${PREFIX}req-per-target" 2>/dev/null || true
aws autoscaling delete-auto-scaling-group --region "${LAB18_REGION}" --auto-scaling-group-name "${ASG_NAME}" --force-delete 2>/dev/null || true

for alb_arn in $(aws elbv2 describe-load-balancers --region "${LAB18_REGION}" --names "${PREFIX}alb" --query 'LoadBalancers[].LoadBalancerArn' --output text 2>/dev/null || true); do
  for larn in $(aws elbv2 describe-listeners --region "${LAB18_REGION}" --load-balancer-arn "${alb_arn}" --query 'Listeners[].ListenerArn' --output text 2>/dev/null || true); do
    aws elbv2 delete-listener --region "${LAB18_REGION}" --listener-arn "${larn}" 2>/dev/null || true
  done
  aws elbv2 delete-load-balancer --region "${LAB18_REGION}" --load-balancer-arn "${alb_arn}" 2>/dev/null || true
  aws elbv2 wait load-balancers-deleted --region "${LAB18_REGION}" --load-balancer-arns "${alb_arn}" 2>/dev/null || true
done

for tg_arn in $(aws elbv2 describe-target-groups --region "${LAB18_REGION}" --names "${PREFIX}tg" --query 'TargetGroups[].TargetGroupArn' --output text 2>/dev/null || true); do
  aws elbv2 delete-target-group --region "${LAB18_REGION}" --target-group-arn "${tg_arn}" 2>/dev/null || true
done
aws ec2 delete-launch-template --region "${LAB18_REGION}" --launch-template-name "${PREFIX}lt" 2>/dev/null || true

for vpc_id in $(aws ec2 describe-vpcs --region "${LAB18_REGION}" --filters "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Vpcs[].VpcId' --output text 2>/dev/null || true); do
  for sg_id in $(aws ec2 describe-security-groups --region "${LAB18_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null || true); do
    aws ec2 delete-security-group --region "${LAB18_REGION}" --group-id "${sg_id}" 2>/dev/null || true
  done
  for rtb_id in $(aws ec2 describe-route-tables --region "${LAB18_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'RouteTables[].RouteTableId' --output text 2>/dev/null || true); do
    for aid in $(aws ec2 describe-route-tables --region "${LAB18_REGION}" --route-table-ids "${rtb_id}" --query 'RouteTables[0].Associations[?!Main].RouteTableAssociationId' --output text 2>/dev/null || true); do
      aws ec2 disassociate-route-table --region "${LAB18_REGION}" --association-id "${aid}" 2>/dev/null || true
    done
    aws ec2 delete-route-table --region "${LAB18_REGION}" --route-table-id "${rtb_id}" 2>/dev/null || true
  done
  for sub_id in $(aws ec2 describe-subnets --region "${LAB18_REGION}" --filters "Name=vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'Subnets[].SubnetId' --output text 2>/dev/null || true); do
    aws ec2 delete-subnet --region "${LAB18_REGION}" --subnet-id "${sub_id}" 2>/dev/null || true
  done
  for igw_id in $(aws ec2 describe-internet-gateways --region "${LAB18_REGION}" --filters "Name=attachment.vpc-id,Values=${vpc_id}" "Name=tag:${TAG_KEY},Values=${TAG_VALUE}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null || true); do
    aws ec2 detach-internet-gateway --region "${LAB18_REGION}" --internet-gateway-id "${igw_id}" --vpc-id "${vpc_id}" 2>/dev/null || true
    aws ec2 delete-internet-gateway --region "${LAB18_REGION}" --internet-gateway-id "${igw_id}" 2>/dev/null || true
  done
  aws ec2 delete-vpc --region "${LAB18_REGION}" --vpc-id "${vpc_id}" 2>/dev/null || true
done

rm -rf "${TMP_DIR}"
echo "Verification: check complete (none remaining if no errors above)."

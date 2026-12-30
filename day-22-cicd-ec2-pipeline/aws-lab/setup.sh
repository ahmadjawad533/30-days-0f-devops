#!/usr/bin/env bash
set -u

# Day 22 AWS Setup (BILLABLE): VPC, public subnet, IGW, lab22-app-sg (app port from /32 ONLY, NO SSH),
# ECR repo lab22-app, 3 policies, 3 roles, instance profile, ONE EC2 instance (no key pair, IMDSv2, terminate on shutdown),
# and OIDC provider ONLY if absent.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
POL_DIR="${DAY_DIR}/policies"
TMP_DIR="${DAY_DIR}/tmp"
STATE_DIR="${TMP_DIR}/state"

PREFIX="lab22-"
TAG_KEY="project"
TAG_VALUE="30days-lab22"
OIDC_URL="https://token.actions.githubusercontent.com"
OIDC_THUMBPRINT="6938fd4d98bab03faadb97b34396831e3780aea1"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Error: Refusing to run as the local root user." >&2
  exit 1
fi
for cmd in aws python3; do
  command -v "${cmd}" >/dev/null 2>&1 || { echo "Error: '${cmd}' not found." >&2; exit 1; }
done

for var in LAB22_REGION LAB22_VPC_CIDR LAB22_SUBNET_CIDR LAB22_INSTANCE_TYPE LAB22_ARCH LAB22_APP_PORT LAB22_CLIENT_CIDR LAB22_TTL_MINUTES LAB22_GH_OWNER LAB22_GH_REPO LAB22_ENV_NAME LAB22_KEEP_COUNT; do
  [[ -n "${!var:-}" ]] || { echo "Error: ${var} must be set (no defaults)." >&2; exit 1; }
done

if [[ "${LAB22_CLIENT_CIDR}" == "0.0.0.0/0" ]] || [[ "${LAB22_CLIENT_CIDR}" == "::/0" ]] || ! [[ "${LAB22_CLIENT_CIDR}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: LAB22_CLIENT_CIDR must be a single IPv4 /32 CIDR." >&2
  exit 1
fi

printf "WARNING: Creates BILLABLE EC2 + ECR resources in %s.\nType 'yes' to continue: " "${LAB22_REGION}"
read -r USER_CONFIRM
[[ "${USER_CONFIRM}" == "yes" ]] || { echo "Aborted." >&2; exit 1; }

CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text 2>/dev/null || true)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)"
[[ -n "${CALLER_ARN}" ]] && [[ "${CALLER_ARN}" != *":root" ]] && [[ "${ACCOUNT_ID}" =~ ^[0-9]{12}$ ]] || { echo "Error: Invalid or root caller identity." >&2; exit 1; }

mkdir -p "${TMP_DIR}/rendered" "${STATE_DIR}"
chmod 700 "${TMP_DIR}"

OIDC_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "${OIDC_ARN}" >/dev/null 2>&1; then
  aws iam create-open-id-connect-provider --url "${OIDC_URL}" --client-id-list "sts.amazonaws.com" --thumbprint-list "${OIDC_THUMBPRINT}" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
  touch "${STATE_DIR}/oidc-created-by-lab22"
fi

ECR_ARN="$(aws ecr create-repository --region "${LAB22_REGION}" --repository-name "${PREFIX}app" --image-tag-mutability IMMUTABLE --image-scanning-configuration scanOnPush=true --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'repository.repositoryArn' --output text)"

render_tpl() {
  sed -e "s|@OIDC_PROVIDER_ARN@|${OIDC_ARN}|g" \
      -e "s|@ECR_REPO_ARN@|${ECR_ARN}|g" \
      -e "s|@GH_OWNER@|${LAB22_GH_OWNER}|g" \
      -e "s|@GH_REPO@|${LAB22_GH_REPO}|g" \
      -e "s|@ENV_NAME@|${LAB22_ENV_NAME}|g" \
      -e "s|@REGION@|${LAB22_REGION}|g" \
      -e "s|@ACCOUNT_ID@|${ACCOUNT_ID}|g" \
      -e "s|@KEEP_COUNT@|${LAB22_KEEP_COUNT}|g" "$1" > "$2"
}

for p in push-trust push-policy deploy-trust deploy-policy instance-trust instance-policy lifecycle-policy; do
  render_tpl "${POL_DIR}/${p}.json.template" "${TMP_DIR}/rendered/${p}.json"
done
aws ecr put-lifecycle-policy --region "${LAB22_REGION}" --repository-name "${PREFIX}app" --lifecycle-policy-text "file://${TMP_DIR}/rendered/lifecycle-policy.json" >/dev/null

PUSH_POL_ARN="$(aws iam create-policy --policy-name "${PREFIX}push-policy" --policy-document "file://${TMP_DIR}/rendered/push-policy.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Policy.Arn' --output text)"
PUSH_ROLE_ARN="$(aws iam create-role --role-name "${PREFIX}gha-push" --assume-role-policy-document "file://${TMP_DIR}/rendered/push-trust.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Role.Arn' --output text)"
aws iam attach-role-policy --role-name "${PREFIX}gha-push" --policy-arn "${PUSH_POL_ARN}"

DEP_POL_ARN="$(aws iam create-policy --policy-name "${PREFIX}deploy-policy" --policy-document "file://${TMP_DIR}/rendered/deploy-policy.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Policy.Arn' --output text)"
DEP_ROLE_ARN="$(aws iam create-role --role-name "${PREFIX}gha-deploy" --assume-role-policy-document "file://${TMP_DIR}/rendered/deploy-trust.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Role.Arn' --output text)"
aws iam attach-role-policy --role-name "${PREFIX}gha-deploy" --policy-arn "${DEP_POL_ARN}"

INST_POL_ARN="$(aws iam create-policy --policy-name "${PREFIX}instance-policy" --policy-document "file://${TMP_DIR}/rendered/instance-policy.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" --query 'Policy.Arn' --output text)"
aws iam create-role --role-name "${PREFIX}ec2-role" --assume-role-policy-document "file://${TMP_DIR}/rendered/instance-trust.json" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
aws iam attach-role-policy --role-name "${PREFIX}ec2-role" --policy-arn "${INST_POL_ARN}"
aws iam create-instance-profile --instance-profile-name "${PREFIX}ec2-profile" --tags "Key=${TAG_KEY},Value=${TAG_VALUE}" >/dev/null
aws iam add-role-to-instance-profile --instance-profile-name "${PREFIX}ec2-profile" --role-name "${PREFIX}ec2-role"
sleep 10

VPC_ID="$(aws ec2 create-vpc --region "${LAB22_REGION}" --cidr-block "${LAB22_VPC_CIDR}" --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PREFIX}vpc},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Vpc.VpcId' --output text)"
SUB_ID="$(aws ec2 create-subnet --region "${LAB22_REGION}" --vpc-id "${VPC_ID}" --cidr-block "${LAB22_SUBNET_CIDR}" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PREFIX}pub},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'Subnet.SubnetId' --output text)"
IGW_ID="$(aws ec2 create-internet-gateway --region "${LAB22_REGION}" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PREFIX}igw},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'InternetGateway.InternetGatewayId' --output text)"
aws ec2 attach-internet-gateway --region "${LAB22_REGION}" --internet-gateway-id "${IGW_ID}" --vpc-id "${VPC_ID}"
RT_ID="$(aws ec2 create-route-table --region "${LAB22_REGION}" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PREFIX}rt},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'RouteTable.RouteTableId' --output text)"
aws ec2 create-route --region "${LAB22_REGION}" --route-table-id "${RT_ID}" --destination-cidr-block "0.0.0.0/0" --gateway-id "${IGW_ID}" >/dev/null
aws ec2 associate-route-table --region "${LAB22_REGION}" --route-table-id "${RT_ID}" --subnet-id "${SUB_ID}" >/dev/null

SG_ID="$(aws ec2 create-security-group --region "${LAB22_REGION}" --group-name "${PREFIX}app-sg" --description "App port from /32 only (no SSH)" --vpc-id "${VPC_ID}" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=${PREFIX}app-sg},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" --query 'GroupId' --output text)"
aws ec2 authorize-security-group-ingress --region "${LAB22_REGION}" --group-id "${SG_ID}" --protocol tcp --port "${LAB22_APP_PORT}" --cidr "${LAB22_CLIENT_CIDR}" >/dev/null

python3 -c '
import pathlib, sys
tpl = pathlib.Path(sys.argv[1]).read_text()
body = pathlib.Path(sys.argv[2]).read_text()
out = tpl.replace("@DEPLOY_SCRIPT_BODY@", body).replace("@TTL_MINUTES@", sys.argv[3])
pathlib.Path(sys.argv[4]).write_text(out)
' "${DAY_DIR}/deploy/user-data.sh.template" "${DAY_DIR}/deploy/deploy.sh" "${LAB22_TTL_MINUTES}" "${TMP_DIR}/rendered/user-data.sh"

SSM_PARAM="/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${LAB22_ARCH}"
aws ec2 run-instances --region "${LAB22_REGION}" --count 1 --image-id "resolve:ssm:${SSM_PARAM}" --instance-type "${LAB22_INSTANCE_TYPE}" --subnet-id "${SUB_ID}" --security-group-ids "${SG_ID}" --associate-public-ip-address --iam-instance-profile "Name=${PREFIX}ec2-profile" --metadata-options "HttpTokens=required,HttpEndpoint=enabled" --instance-initiated-shutdown-behavior terminate --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"DeleteOnTermination":true,"Encrypted":true}}]' --user-data "file://${TMP_DIR}/rendered/user-data.sh" --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PREFIX}ec2},{Key=${TAG_KEY},Value=${TAG_VALUE}}]" >/dev/null

rm -rf "${TMP_DIR}/rendered"
printf "Setup complete (tty only):\nAWS_PUSH_ROLE_ARN=%s\nAWS_DEPLOY_ROLE_ARN=%s\n" "${PUSH_ROLE_ARN}" "${DEP_ROLE_ARN}" > /dev/tty

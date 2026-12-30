#!/usr/bin/env bash
set -u
# Read-only inspection of Day 22 instance SSM status and ECR images.
[[ -n "${LAB22_REGION:-}" ]] || { echo "Error: LAB22_REGION required." >&2; exit 1; }
aws ssm describe-instance-information --region "${LAB22_REGION}" --query 'InstanceInformationList[].[PingStatus,PlatformName]' --output table
aws ecr describe-images --region "${LAB22_REGION}" --repository-name lab22-app --query 'imageDetails[].[imageTags[0],imageDigest]' --output table

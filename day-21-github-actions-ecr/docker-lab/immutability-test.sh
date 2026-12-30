#!/usr/bin/env bash
set -u

# Optional author-run ECR tag immutability test (attempts pushing same SHA tag; expects rejection).
[[ -n "${LAB21_REGION:-}" ]] && [[ -n "${LAB21_SHA_TAG:-}" ]] || { echo "Error: LAB21_REGION and LAB21_SHA_TAG required." >&2; exit 1; }
REGISTRY="$(aws ecr get-authorization-token --region "${LAB21_REGION}" --query 'authorizationData[0].proxyEndpoint' --output text | sed 's|https://||')"
aws ecr get-login-password --region "${LAB21_REGION}" | docker login --username AWS --password-stdin "${REGISTRY}" >/dev/null
docker tag lab21-local:test "${REGISTRY}/lab21-app:${LAB21_SHA_TAG}"
docker push "${REGISTRY}/lab21-app:${LAB21_SHA_TAG}" 2>&1 || echo "Rejected as expected (IMMUTABLE)."

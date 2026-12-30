#!/usr/bin/env bash
set -u

# Author-run ECR pull-by-digest verification using a temporary DOCKER_CONFIG.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TMP_DOCKER="${DAY_DIR}/tmp/docker-cfg"
OUTPUT_DIR="${DAY_DIR}/outputs"
CID=""

cleanup() {
  [[ -n "${CID}" ]] && docker rm -f "${CID}" >/dev/null 2>&1 || true
  rm -rf "${TMP_DOCKER}"
}
trap cleanup EXIT INT TERM

[[ -n "${LAB21_REGION:-}" ]] && [[ -n "${LAB21_IMAGE_DIGEST:-}" ]] || { echo "Error: LAB21_REGION and LAB21_IMAGE_DIGEST required." >&2; exit 1; }

mkdir -p "${TMP_DOCKER}" "${OUTPUT_DIR}"
chmod 700 "${TMP_DOCKER}"
export DOCKER_CONFIG="${TMP_DOCKER}"

REGISTRY="$(aws ecr get-authorization-token --region "${LAB21_REGION}" --query 'authorizationData[0].proxyEndpoint' --output text | sed 's|https://||')"
aws ecr get-login-password --region "${LAB21_REGION}" | docker login --username AWS --password-stdin "${REGISTRY}" >/dev/null
docker pull "${REGISTRY}/lab21-app@${LAB21_IMAGE_DIGEST}" >/dev/null

CID="$(docker run -d -p 127.0.0.1:18210:8080 "${REGISTRY}/lab21-app@${LAB21_IMAGE_DIGEST}")"
sleep 1
{
  printf "# Command: docker-lab/verify-from-ecr.sh\n# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf "Image label revision: "
  docker inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "${REGISTRY}/lab21-app@${LAB21_IMAGE_DIGEST}"
  curl -sS http://127.0.0.1:18210/
} > "${OUTPUT_DIR}/04-ecr-verify.txt"

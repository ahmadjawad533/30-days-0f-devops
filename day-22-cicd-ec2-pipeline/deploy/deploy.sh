#!/usr/bin/env bash
set -u

# Runs on EC2 instance via SSM AWS-RunShellScript.
# Subcommands: deploy <sha256:64hex> | verify <sha256:64hex>
# Exit codes: 0=deployed/verified, 10=rolled-back, 20=rollback-failed, 1=invalid-input

ACTION="${1:-}"
DIGEST="${2:-}"
ECR_REPO="lab22-app"
CONTAINER="lab22-app"
STATE_DIR="/opt/lab22"
PREV_FILE="${STATE_DIR}/previous_digest"
LOCK_FILE="${STATE_DIR}/deploy.lock"
APP_PORT="${APP_PORT:-8080}"

if ! [[ "${DIGEST}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "Invalid digest." >&2
  exit 1
fi

mkdir -p "${STATE_DIR}"
exec 9>"${LOCK_FILE}"
flock -w 60 9 || exit 1

TMP_DOCKER="$(mktemp -d)"
chmod 700 "${TMP_DOCKER}"
export DOCKER_CONFIG="${TMP_DOCKER}"
trap 'rm -rf "${TMP_DOCKER}"' EXIT

REGION="$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" | xargs -I{} curl -s -H "X-aws-ec2-metadata-token: {}" http://169.254.169.254/latest/meta-data/placement/region)"
REGISTRY="$(aws ecr get-authorization-token --region "${REGION}" --query 'authorizationData[0].proxyEndpoint' --output text | sed 's|https://||')"

if [[ "${ACTION}" == "verify" ]]; then
  RUNNING_IMG="$(docker inspect --format '{{.Config.Image}}' "${CONTAINER}" 2>/dev/null || true)"
  curl -sf "http://127.0.0.1:${APP_PORT}/health" >/dev/null
  echo "Verified ${RUNNING_IMG}"
  exit 0
fi

[[ "${ACTION}" == "deploy" ]] || exit 1

aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${REGISTRY}" >/dev/null
PREV_DIGEST="$(cat "${PREV_FILE}" 2>/dev/null || true)"

run_hardened_container() {
  local img="$1"
  docker rm -f "${CONTAINER}" >/dev/null 2>&1 || true
  docker run -d --name "${CONTAINER}" \
    -p "0.0.0.0:${APP_PORT}:8080" \
    --read-only \
    --tmpfs /tmp:rw,noexec,nosuid,size=16m \
    --cap-drop ALL \
    --security-opt no-new-privileges:true \
    --pids-limit 64 \
    --memory 256m \
    "${img}" >/dev/null
}

wait_healthy() {
  for _ in $(seq 1 12); do
    if curl -sf "http://127.0.0.1:${APP_PORT}/health" >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  return 1
}

TARGET_IMG="${REGISTRY}/${ECR_REPO}@${DIGEST}"
docker pull "${TARGET_IMG}" >/dev/null
run_hardened_container "${TARGET_IMG}"

if wait_healthy; then
  printf "%s\n" "${DIGEST}" > "${PREV_FILE}"
  echo "deployed ${DIGEST}"
  exit 0
fi

if [[ "${PREV_DIGEST}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
  run_hardened_container "${REGISTRY}/${ECR_REPO}@${PREV_DIGEST}"
  if wait_healthy; then
    echo "rolled-back to ${PREV_DIGEST}"
    exit 10
  fi
fi

echo "rollback-failed" >&2
exit 20

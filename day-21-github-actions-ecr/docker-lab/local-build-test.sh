#!/usr/bin/env bash
set -u

# Author-run local Docker build & non-root smoke test on 127.0.0.1:18210.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
CID=""

cleanup() {
  [[ -n "${CID}" ]] && docker rm -f "${CID}" >/dev/null 2>&1 || true
}
trap cleanup EXIT INT TERM

mkdir -p "${OUTPUT_DIR}"
docker build --build-arg "REVISION=local-test" -t lab21-local:test "${DAY_DIR}" >/dev/null
CID="$(docker run -d -p 127.0.0.1:18210:8080 lab21-local:test)"
sleep 1
{
  printf "# Command: docker-lab/local-build-test.sh\n# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf "Container UID: "
  docker exec "${CID}" id -u
  curl -sS http://127.0.0.1:18210/health
  curl -sS http://127.0.0.1:18210/
} > "${OUTPUT_DIR}/03-local-docker.txt"

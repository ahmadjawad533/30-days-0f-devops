#!/usr/bin/env bash
set -u

# Day 19 manual rollback script: switches current symlink to previous release and verifies /health.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORKDIR="${DAY_DIR}/lab-workdir"
RELEASES_DIR="${WORKDIR}/releases"
CURRENT_LINK="${WORKDIR}/current"
PID_FILE="${WORKDIR}/server.pid"

if [[ ! -L "${CURRENT_LINK}" ]]; then
  echo "No current release symlink found." >&2
  exit 1
fi

CUR_TARGET="$(readlink "${CURRENT_LINK}")"
PREV_TARGET=""
while IFS= read -r r; do
  if [[ "${r}" != "${CUR_TARGET}" ]]; then
    PREV_TARGET="${r}"
    break
  fi
done < <(ls -1dt "${RELEASES_DIR}"/release-* 2>/dev/null || true)

if [[ -z "${PREV_TARGET}" ]]; then
  echo "No previous release available to roll back to." >&2
  exit 1
fi

ln -sfn "${PREV_TARGET}" "${CURRENT_LINK}"
if [[ -f "${PID_FILE}" ]]; then
  OLD_PID="$(cat "${PID_FILE}" 2>/dev/null || true)"
  [[ -n "${OLD_PID}" ]] && kill "${OLD_PID}" 2>/dev/null || true
  sleep 0.2
fi
python3 "${CURRENT_LINK}/server.py" 9>&- >/dev/null 2>&1 &
echo $! > "${PID_FILE}"
sleep 1

python3 -c '
import urllib.request, sys
with urllib.request.urlopen("http://127.0.0.1:18190/health", timeout=2) as r:
    print("Rollback health:", r.status, r.read().decode().strip())
'

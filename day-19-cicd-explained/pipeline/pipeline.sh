#!/usr/bin/env bash
set -u

# Day 19 6-stage local CI/CD pipeline:
# Exit codes: 0=ok, 1=validate, 2=test, 3=package, 4=verify-artifact, 5=deploy/rollback

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_DIR="${DAY_DIR}/app"
WORKDIR="${DAY_DIR}/lab-workdir"
RELEASES_DIR="${WORKDIR}/releases"
ARTIFACTS_DIR="${WORKDIR}/artifacts"
CURRENT_LINK="${WORKDIR}/current"
PID_FILE="${WORKDIR}/server.pid"

mkdir -p "${WORKDIR}" "${RELEASES_DIR}" "${ARTIFACTS_DIR}"
WORKDIR_REAL="$(realpath "${WORKDIR}")"

# Guarded rm helper: only deletes paths strictly inside WORKDIR_REAL
guarded_rm_release() {
  local target="$1"
  local target_real
  target_real="$(realpath -m "${target}")"
  if [[ "${target_real}" == "${WORKDIR_REAL}/releases/release-"* ]]; then
    chmod -R u+w "${target_real}" 2>/dev/null || true
    rm -rf "${target_real}"
  else
    echo "Refusing unguarded rm on ${target_real}" >&2
    return 1
  fi
}

exec 9>"${WORKDIR}/pipeline.lock"
if ! flock -n 9; then
  echo "Pipeline lock busy." >&2
  exit 1
fi

start_server_from_current() {
  if [[ -f "${PID_FILE}" ]]; then
    local old_pid
    old_pid="$(cat "${PID_FILE}" 2>/dev/null || true)"
    [[ -n "${old_pid}" ]] && kill "${old_pid}" 2>/dev/null || true
    sleep 0.2
    rm -f "${PID_FILE}"
  fi
  python3 "${CURRENT_LINK}/server.py" 9>&- >/dev/null 2>&1 &
  echo $! > "${PID_FILE}"
  sleep 0.5
}

check_health() {
  python3 -c '
import urllib.request, sys
try:
    with urllib.request.urlopen("http://127.0.0.1:18190/health", timeout=2) as r:
        sys.exit(0 if r.status == 200 else 1)
except Exception:
    sys.exit(1)
'
}

# --- Stage 1: Validate ---
echo "[Stage 1] Validate..."
if ! python3 -m py_compile "${APP_DIR}/server.py" "${APP_DIR}/test_app.py"; then
  echo "Stage 1 failed." >&2
  exit 1
fi
rm -rf "${APP_DIR}/__pycache__"

# --- Stage 2: Test ---
echo "[Stage 2] Test..."
if ! (cd "${APP_DIR}" && python3 -m unittest discover -s . -p "test_*.py" -v); then
  echo "Stage 2 failed." >&2
  exit 2
fi

# --- Stage 3: Package (deterministic tar.gz + sha256) ---
echo "[Stage 3] Package..."
REL_ID="release-$(date -u +%Y%m%dT%H%M%SZ)-$$"
TAR_PATH="${ARTIFACTS_DIR}/app-${REL_ID}.tar.gz"
SHA_PATH="${TAR_PATH}.sha256"

if ! (cd "${APP_DIR}" && tar --sort=name --mtime='@1700000000' --owner=0 --group=0 --numeric-owner -cf - server.py VERSION | gzip -n > "${TAR_PATH}"); then
  echo "Stage 3 failed." >&2
  exit 3
fi
(cd "${ARTIFACTS_DIR}" && sha256sum "$(basename "${TAR_PATH}")" > "${SHA_PATH}") || exit 3

# --- Stage 4: Verify Artifact ---
echo "[Stage 4] Verify artifact..."
if ! (cd "${ARTIFACTS_DIR}" && sha256sum -c "$(basename "${SHA_PATH}")" >/dev/null); then
  echo "Stage 4 failed: checksum mismatch." >&2
  exit 4
fi

# --- Stage 5: Release (immutable directory) ---
echo "[Stage 5] Release -> ${REL_ID}..."
REL_DIR="${RELEASES_DIR}/${REL_ID}"
mkdir -p "${REL_DIR}"
tar -xzf "${TAR_PATH}" -C "${REL_DIR}"
chmod -R a-w "${REL_DIR}"

# --- Stage 6: Atomic symlink switch + health check + auto-rollback ---
echo "[Stage 6] Deploy & health check..."
PREV_TARGET=""
if [[ -L "${CURRENT_LINK}" ]]; then
  PREV_TARGET="$(readlink "${CURRENT_LINK}")"
fi

ln -sfn "${REL_DIR}" "${CURRENT_LINK}"
start_server_from_current

if ! check_health; then
  echo "Health check failed! Rolling back..." >&2
  if [[ -n "${PREV_TARGET}" ]] && [[ -d "${PREV_TARGET}" ]]; then
    ln -sfn "${PREV_TARGET}" "${CURRENT_LINK}"
    FAIL_HEALTH=0 start_server_from_current
  fi
  exit 5
fi

# Retain newest 5 releases
mapfile -t ALL_RELS < <(ls -1dt "${RELEASES_DIR}"/release-* 2>/dev/null || true)
if [[ ${#ALL_RELS[@]} -gt 5 ]]; then
  for old_rel in "${ALL_RELS[@]:5}"; do
    guarded_rm_release "${old_rel}"
  done
fi

echo "Pipeline succeeded: ${REL_ID}"
exit 0

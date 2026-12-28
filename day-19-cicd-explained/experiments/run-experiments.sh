#!/usr/bin/env bash
set -u

# Day 19 local experiments E1-E5 (loopback 127.0.0.1:18190 only).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${DAY_DIR}/outputs"
WORKDIR="${DAY_DIR}/lab-workdir"
APP_DIR="${DAY_DIR}/app"

mkdir -p "${OUTPUT_DIR}" "${WORKDIR}"

cleanup_proc() {
  if [[ -f "${WORKDIR}/server.pid" ]]; then
    local p
    p="$(cat "${WORKDIR}/server.pid" 2>/dev/null || true)"
    [[ -n "${p}" ]] && kill "${p}" 2>/dev/null || true
    rm -f "${WORKDIR}/server.pid"
  fi
  printf "1.0.0\n" > "${APP_DIR}/VERSION"
}
trap cleanup_proc EXIT INT TERM

OUT_EXP="${OUTPUT_DIR}/02-experiments.txt"
{
  printf "# Command: ./experiments/run-experiments.sh\n"
  printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

  printf "=== Tool Versions ===\n"
  tar --version | head -n 1
  gzip --version | head -n 1

  printf "\n=== E1: Happy path x2 ===\n"
  chmod -R u+w "${WORKDIR}/releases" 2>/dev/null || true
  rm -rf "${WORKDIR}/releases" "${WORKDIR}/artifacts" "${WORKDIR}/current"
  mkdir -p "${WORKDIR}/releases" "${WORKDIR}/artifacts"
  printf "1.0.0\n" > "${APP_DIR}/VERSION"
  "${DAY_DIR}/pipeline/pipeline.sh"
  printf "1.0.1\n" > "${APP_DIR}/VERSION"
  "${DAY_DIR}/pipeline/pipeline.sh"
  python3 -c 'import urllib.request; print("Health after E1:", urllib.request.urlopen("http://127.0.0.1:18190/health").read().decode().strip())'

  printf "\n=== E2: Failing test stops pipeline (exit 2) ===\n"
  cat > "${APP_DIR}/test_fail_e2.py" <<'PYEOF'
import unittest
class TestFailE2(unittest.TestCase):
    def test_forced_fail(self):
        self.fail("intentional E2")
PYEOF
  set +e
  "${DAY_DIR}/pipeline/pipeline.sh" >/dev/null 2>&1
  echo "E2 exit code: $?"
  rm -f "${APP_DIR}/test_fail_e2.py"

  printf "\n=== E3: Bad health triggers automatic rollback (exit 5) ===\n"
  printf "1.0.2-bad\n" > "${APP_DIR}/VERSION"
  FAIL_HEALTH=1 "${DAY_DIR}/pipeline/pipeline.sh" >/dev/null 2>&1
  echo "E3 exit code: $?"
  python3 -c 'import urllib.request; print("Health after E3 auto-rollback:", urllib.request.urlopen("http://127.0.0.1:18190/health").read().decode().strip())'

  printf "\n=== E4: Manual rollback ===\n"
  "${DAY_DIR}/pipeline/rollback.sh"

  printf "\n=== E5: Reproducibility compare ===\n"
  (cd "${APP_DIR}" && tar --sort=name --mtime='@1700000000' --owner=0 --group=0 --numeric-owner -cf - server.py VERSION | gzip -n > "${WORKDIR}/det1.tar.gz")
  (cd "${APP_DIR}" && tar --sort=name --mtime='@1700000000' --owner=0 --group=0 --numeric-owner -cf - server.py VERSION | gzip -n > "${WORKDIR}/det2.tar.gz")
  (cd "${APP_DIR}" && tar -cf - server.py VERSION | gzip > "${WORKDIR}/nondet.tar.gz")
  H1="$(sha256sum "${WORKDIR}/det1.tar.gz" | awk '{print $1}')"
  H2="$(sha256sum "${WORKDIR}/det2.tar.gz" | awk '{print $1}')"
  H3="$(sha256sum "${WORKDIR}/nondet.tar.gz" | awk '{print $1}')"
  echo "det1 == det2: $([[ "${H1}" == "${H2}" ]] && echo MATCH || echo DIFFER)"
  echo "det1 == nondet: $([[ "${H1}" == "${H3}" ]] && echo MATCH || echo DIFFER)"
} > "${OUT_EXP}" 2>&1

cleanup_proc
trap - EXIT INT TERM
echo "Day 19 experiments complete. See outputs/02-experiments.txt."

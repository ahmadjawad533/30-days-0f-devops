#!/usr/bin/env bash
set -u

# Day 16 static checks (no network, no AWS, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' -delete

timestamp() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
write_header() {
  {
    printf "# Command: %s\n" "$2"
    printf "# Timestamp: %s\n\n" "$(timestamp)"
  } > "$1"
}

overall_fail=0

# 01: Syntax & lint
OUT_01="${OUTPUT_DIR}/01-syntax-and-lint.txt"
write_header "${OUT_01}" "bash -n *.sh, python3 -m py_compile, shellcheck (if installed)"
(
  ok=1
  while IFS= read -r -d '' f; do
    if bash -n "${f}" 2>&1; then
      printf "PASS bash -n: %s\n" "${f#"${SCRIPT_DIR}/"}"
    else
      printf "FAIL bash -n: %s\n" "${f#"${SCRIPT_DIR}/"}"
      ok=0
    fi
  done < <(find "${SCRIPT_DIR}" -type f -name "*.sh" -print0 | sort -z)

  for py in "${SCRIPT_DIR}/policy_audit.py" "${SCRIPT_DIR}/delete_versions.py"; do
    if python3 -m py_compile "${py}" 2>&1; then
      printf "PASS py_compile: %s\n" "$(basename "${py}")"
    else
      printf "FAIL py_compile: %s\n" "$(basename "${py}")"
      ok=0
    fi
  done
  rm -rf "${SCRIPT_DIR}/__pycache__"

  if command -v shellcheck >/dev/null 2>&1; then
    find "${SCRIPT_DIR}" -type f -name "*.sh" -exec shellcheck {} + 2>&1 || true
  else
    printf "\nshellcheck: not installed (skipped)\n"
  fi
  exit $((1 - ok))
) >> "${OUT_01}" || overall_fail=1

# 02: Policy audit & delete_versions self-test
OUT_02="${OUTPUT_DIR}/02-audits-and-selftests.txt"
write_header "${OUT_02}" "python3 policy_audit.py && python3 delete_versions.py --self-test"
if python3 "${SCRIPT_DIR}/policy_audit.py" >> "${OUT_02}" 2>&1 && python3 "${SCRIPT_DIR}/delete_versions.py" --self-test >> "${OUT_02}" 2>&1; then
  printf "\nResult: PASS\n" >> "${OUT_02}"
else
  printf "\nResult: FAIL\n" >> "${OUT_02}"
  overall_fail=1
fi

# 03: Lab script safety grep audit (no --acl, no aws s3 except presign)
OUT_03="${OUTPUT_DIR}/03-lab-script-audit.txt"
write_header "${OUT_03}" "grep safety audit on s3-lab/*.sh"
(
  ok=1
  for f in "${SCRIPT_DIR}/s3-lab/"*.sh; do
    rel="${f#"${SCRIPT_DIR}/"}"
    printf "=== %s ===\n" "${rel}"
    bad="$(grep -nE "set -x|bash -x|-auto-approve|-target|-lock=false|aws configure|create-user|create-access-key|arn:aws:iam::aws:policy|AdministratorAccess|--acl|BlockPublicAcls=false" "${f}" || true)"
    if [[ -n "${bad}" ]]; then
      printf "FAIL forbidden patterns:\n%s\n" "${bad}"
      ok=0
    else
      printf "PASS no forbidden patterns\n"
    fi
    bad_s3="$(grep -nE "aws s3 " "${f}" | grep -v "aws s3 presign" || true)"
    if [[ -n "${bad_s3}" ]]; then
      printf "FAIL non-presign aws s3 call:\n%s\n" "${bad_s3}"
      ok=0
    fi
    printf "Mutating/deletion calls:\n"
    grep -nE "aws (s3api|iam) (create-|put-|delete-|abort-|attach-|detach-)" "${f}" || true
  done
  exit $((1 - ok))
) >> "${OUT_03}" || overall_fail=1

# 04: Secret / identifier scan
OUT_04="${OUTPUT_DIR}/04-secret-scan.txt"
write_header "${OUT_04}" "secret and identifier scan"
(
  ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/README.md" || true)"
  if [[ -n "${hits}" ]]; then
    printf "FINDINGS:\n%s\n" "${hits}"
    ok=0
  else
    printf "PASS: no secrets, 12-digit numbers, long base64 tokens, or home paths found.\n"
  fi
  exit $((1 - ok))
) >> "${OUT_04}" || overall_fail=1

# 05: Documentation audit
OUT_05="${OUTPUT_DIR}/05-doc-audit.txt"
write_header "${OUT_05}" "documentation audit (TO VERIFY markers, no prices/quotas/durations)"
(
  ok=1
  for tbl in "${SCRIPT_DIR}/docs/s3-security-layers.md" "${SCRIPT_DIR}/docs/experiments.md"; do
    if ! grep -q "TO VERIFY" "${tbl}"; then
      printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
      ok=0
    else
      printf "PASS TO VERIFY present in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
    fi
  done
  bad_doc="$(grep -RInE "\$[0-9]+|[0-9]+[[:space:]]+(seconds|minutes|hours)|quota" "${SCRIPT_DIR}/docs" "${SCRIPT_DIR}/README.md" || true)"
  if [[ -n "${bad_doc}" ]]; then
    printf "WARN/REVIEW:\n%s\n" "${bad_doc}"
  else
    printf "PASS no prices, numeric durations, or quotas in docs.\n"
  fi
  exit $((1 - ok))
) >> "${OUT_05}" || overall_fail=1

# 06: External links audit
OUT_06="${OUTPUT_DIR}/06-external-links.txt"
write_header "${OUT_06}" "external links audit against allowed-links.txt"
(
  links="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])\`]+" "${SCRIPT_DIR}" | grep -v "acs\.amazonaws\.com" | grep -v "\${BUCKET}" | sort -u || true)"
  if [[ -n "${links}" ]]; then
    unallowed="$(printf "%s\n" "${links}" | grep -Fxv -f "${SCRIPT_DIR}/allowed-links.txt" || true)"
    if [[ -n "${unallowed}" ]]; then
      printf "FAIL unallowed links:\n%s\n" "${unallowed}"
      exit 1
    fi
    printf "PASS all external links allowed:\n%s\n" "${links}"
  fi
) >> "${OUT_06}" || overall_fail=1

# 07: Execution note
OUT_07="${OUTPUT_DIR}/07-execution-note.txt"
write_header "${OUT_07}" "execution note"
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent.\n" >> "${OUT_07}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 16 static checks PASSED."
else
  echo "One or more Day 16 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

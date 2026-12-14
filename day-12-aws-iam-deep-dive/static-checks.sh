#!/usr/bin/env bash
set -u

# Day 12 static checks (no network, no AWS, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' -delete

timestamp() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }

write_header() {
  local outfile="$1"
  local cmd_desc="$2"
  {
    printf "# Command: %s\n" "${cmd_desc}"
    printf "# Timestamp: %s\n\n" "$(timestamp)"
  } > "${outfile}"
}

overall_fail=0

# 01: bash -n, py_compile, shellcheck (optional)
OUT_01="${OUTPUT_DIR}/01-syntax-and-lint.txt"
write_header "${OUT_01}" "bash -n *.sh, python3 -m py_compile policy_audit.py, shellcheck (if installed)"
(
  syntax_ok=1
  while IFS= read -r -d '' sh_file; do
    if bash -n "${sh_file}" 2>&1; then
      printf "PASS bash -n: %s\n" "${sh_file#"${SCRIPT_DIR}/"}"
    else
      printf "FAIL bash -n: %s\n" "${sh_file#"${SCRIPT_DIR}/"}"
      syntax_ok=0
    fi
  done < <(find "${SCRIPT_DIR}" -type f -name "*.sh" -print0 | sort -z)

  if python3 -m py_compile "${SCRIPT_DIR}/policy_audit.py" 2>&1; then
    printf "PASS py_compile: policy_audit.py\n"
  else
    printf "FAIL py_compile: policy_audit.py\n"
    syntax_ok=0
  fi
  rm -rf "${SCRIPT_DIR}/__pycache__"

  if command -v shellcheck >/dev/null 2>&1; then
    printf "\n--- shellcheck ---\n"
    find "${SCRIPT_DIR}" -type f -name "*.sh" -exec shellcheck {} + 2>&1 || true
  else
    printf "\nshellcheck: not installed (skipped)\n"
  fi
  exit $((1 - syntax_ok))
) >> "${OUT_01}" || overall_fail=1

# 02: Policy audit + anti-pattern self-test
OUT_02="${OUTPUT_DIR}/02-policy-audit.txt"
write_header "${OUT_02}" "python3 policy_audit.py"
if python3 "${SCRIPT_DIR}/policy_audit.py" >> "${OUT_02}" 2>&1; then
  printf "\nResult: PASS\n" >> "${OUT_02}"
else
  printf "\nResult: FAIL\n" >> "${OUT_02}"
  overall_fail=1
fi

# 03: Lab script safety grep audit
OUT_03="${OUTPUT_DIR}/03-lab-script-audit.txt"
write_header "${OUT_03}" "grep safety audit on iam-lab/*.sh"
(
  audit_ok=1
  for f in "${SCRIPT_DIR}/iam-lab/"*.sh; do
    rel="${f#"${SCRIPT_DIR}/"}"
    printf "=== %s ===\n" "${rel}"
    bad_hits="$(grep -nE "set -x|bash -x|-auto-approve|-target|-lock=false|aws configure|create-user|create-access-key|create-login-profile|create-group|attach-user-policy|attach-group-policy|put-user-policy|arn:aws:iam::aws:policy|AdministratorAccess|PowerUserAccess|aws s3|aws ec2 run-instances|aws ec2 create-|aws organizations|aws ce" "${f}" || true)"
    if [[ -n "${bad_hits}" ]]; then
      printf "FAIL forbidden patterns found:\n%s\n" "${bad_hits}"
      audit_ok=0
    else
      printf "PASS no forbidden patterns\n"
    fi

    if ! grep -q "LAB12_REGION" "${f}" && [[ "$(basename "${f}")" == "run-iam-lab.sh" ]]; then
      printf "FAIL missing LAB12_REGION\n"
      audit_ok=0
    fi
    if ! grep -q "LAB12_MAX_MINUTES" "${f}" && [[ "$(basename "${f}")" == "run-iam-lab.sh" ]]; then
      printf "FAIL missing LAB12_MAX_MINUTES\n"
      audit_ok=0
    fi
    if ! grep -q ":root" "${f}" || ! grep -q "redact" "${f}" 2>/dev/null && [[ "$(basename "${f}")" == "run-iam-lab.sh" ]]; then
      printf "FAIL missing root guard or redaction\n"
      audit_ok=0
    fi

    printf "Mutating/deletion calls (for manual review of prefix+tag guards):\n"
    grep -nE "aws iam (create-|attach-|put-|detach-|delete-)" "${f}" || true
  done
  exit $((1 - audit_ok))
) >> "${OUT_03}" || overall_fail=1

# 04: Secret / identifier scan
OUT_04="${OUTPUT_DIR}/04-secret-scan.txt"
write_header "${OUT_04}" "secret and identifier scan of day-12-aws-iam-deep-dive/ and root README.md"
(
  scan_ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/README.md" || true)"
  if [[ -n "${hits}" ]]; then
    printf "FINDINGS (review required):\n%s\n" "${hits}"
    scan_ok=0
  else
    printf "PASS: no secrets, 12-digit numbers, long base64 tokens, or home paths found.\n"
  fi
  exit $((1 - scan_ok))
) >> "${OUT_04}" || overall_fail=1

# 05: Documentation audit
OUT_05="${OUTPUT_DIR}/05-doc-audit.txt"
write_header "${OUT_05}" "documentation audit (TO VERIFY markers, no prices/quotas/durations)"
(
  doc_ok=1
  for tbl in "${SCRIPT_DIR}/docs/policy-types-table.md" "${SCRIPT_DIR}/docs/identity-choice-table.md" "${SCRIPT_DIR}/docs/experiments.md" "${SCRIPT_DIR}/docs/policy-evaluation.md"; do
    if ! grep -q "TO VERIFY" "${tbl}"; then
      printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
      doc_ok=0
    else
      printf "PASS TO VERIFY present in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
    fi
  done
  bad_doc="$(grep -RInE "\$[0-9]+|[0-9]+[[:space:]]+(seconds|minutes|hours)|quota" "${SCRIPT_DIR}/docs" "${SCRIPT_DIR}/README.md" || true)"
  if [[ -n "${bad_doc}" ]]; then
    printf "WARN/REVIEW numeric durations, prices, or quota mentions:\n%s\n" "${bad_doc}"
  else
    printf "PASS no prices, numeric durations, or quotas in docs.\n"
  fi
  exit $((1 - doc_ok))
) >> "${OUT_05}" || overall_fail=1

# 06: External links audit
OUT_06="${OUTPUT_DIR}/06-external-links.txt"
write_header "${OUT_06}" "external links audit against allowed-links.txt"
(
  links_found="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])]+" "${SCRIPT_DIR}" | sort -u || true)"
  if [[ -z "${links_found}" ]]; then
    printf "No external links found.\n"
  else
    unallowed="$(printf "%s\n" "${links_found}" | grep -Fxv -f "${SCRIPT_DIR}/allowed-links.txt" || true)"
    if [[ -n "${unallowed}" ]]; then
      printf "FAIL unallowed links found:\n%s\n" "${unallowed}"
      exit 1
    else
      printf "PASS all external links are in allowed-links.txt:\n%s\n" "${links_found}"
    fi
  fi
) >> "${OUT_06}" || overall_fail=1

# 07: Agent execution note
OUT_07="${OUTPUT_DIR}/07-execution-note.txt"
write_header "${OUT_07}" "execution note"
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent.\n" >> "${OUT_07}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 12 static checks PASSED."
else
  echo "One or more Day 12 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

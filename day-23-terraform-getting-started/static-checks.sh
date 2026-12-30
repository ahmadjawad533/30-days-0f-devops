#!/usr/bin/env bash
set -u

# Day 23 static checks (no network, no Terraform/AWS, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' ! -name '03-local-lab.txt' ! -name '04-aws-lab.txt' -delete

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
write_header "${OUT_01}" "bash -n *.sh, python3 -m py_compile config_audit.py"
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

  if python3 -m py_compile "${SCRIPT_DIR}/config_audit.py" 2>&1; then
    printf "PASS py_compile: config_audit.py\n"
  else
    printf "FAIL py_compile: config_audit.py\n"
    ok=0
  fi
  rm -rf "${SCRIPT_DIR}/__pycache__"
  exit $((1 - ok))
) >> "${OUT_01}" || overall_fail=1

# 02: Terraform config audit + self-test
OUT_02="${OUTPUT_DIR}/02-config-audit.txt"
write_header "${OUT_02}" "python3 config_audit.py"
if python3 "${SCRIPT_DIR}/config_audit.py" >> "${OUT_02}" 2>&1; then
  printf "\nResult: PASS\n" >> "${OUT_02}"
else
  printf "\nResult: FAIL\n" >> "${OUT_02}"
  overall_fail=1
fi

# 05: Safety grep audit on scripts
OUT_05="${OUTPUT_DIR}/05-script-audit.txt"
write_header "${OUT_05}" "grep safety audit on scripts/*.sh"
(
  ok=1
  for f in "${SCRIPT_DIR}/scripts/"*.sh; do
    rel="${f#"${SCRIPT_DIR}/"}"
    printf "=== %s ===\n" "${rel}"
    bad="$(grep -nE "set -x|bash -x|-auto-approve| -target(=| |$)|-lock=false|aws configure" "${f}" || true)"
    if [[ -n "${bad}" ]]; then
      printf "FAIL forbidden patterns:\n%s\n" "${bad}"
      ok=0
    else
      printf "PASS no forbidden patterns\n"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_05}" || overall_fail=1

# 06: Secret / identifier scan
OUT_06="${OUTPUT_DIR}/06-secret-scan.txt"
write_header "${OUT_06}" "secret and identifier scan"
(
  ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=.terraform --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/README.md" || true)"
  if [[ -n "${hits}" ]]; then
    printf "FINDINGS:\n%s\n" "${hits}"
    ok=0
  else
    printf "PASS: no secrets, 12-digit numbers, long base64 tokens, or home paths found.\n"
  fi
  exit $((1 - ok))
) >> "${OUT_06}" || overall_fail=1

# 07: Doc & external links audit
OUT_07="${OUTPUT_DIR}/07-doc-and-links-audit.txt"
write_header "${OUT_07}" "doc TO VERIFY and external links audit"
(
  ok=1
  for tbl in "${SCRIPT_DIR}/docs/workflow.md" "${SCRIPT_DIR}/docs/plan-reading-guide.md" "${SCRIPT_DIR}/docs/tool-landscape.md" "${SCRIPT_DIR}/docs/experiments.md"; do
    grep -q "TO VERIFY" "${tbl}" || { printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"; ok=0; }
  done
  links="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])\`]+" "${SCRIPT_DIR}" | sort -u || true)"
  if [[ -n "${links}" ]]; then
    unallowed="$(printf "%s\n" "${links}" | grep -Fxv -f "${SCRIPT_DIR}/allowed-links.txt" || true)"
    [[ -z "${unallowed}" ]] || { printf "FAIL unallowed links:\n%s\n" "${unallowed}"; ok=0; }
  fi
  [[ "${ok}" -eq 1 ]] && printf "PASS docs and external links.\n"
  exit $((1 - ok))
) >> "${OUT_07}" || overall_fail=1

# 08: Execution note
OUT_08="${OUTPUT_DIR}/08-execution-note.txt"
write_header "${OUT_08}" "execution note"
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent.\n" >> "${OUT_08}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 23 static checks PASSED."
else
  echo "One or more Day 23 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

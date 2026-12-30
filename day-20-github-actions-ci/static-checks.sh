#!/usr/bin/env bash
set -u

# Day 20 static checks (no network, no GitHub, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' ! -name '08-gh-run-summary.txt' -delete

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
write_header "${OUT_01}" "bash -n *.sh, python3 -m py_compile, shellcheck/actionlint (if installed)"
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

  if python3 -m py_compile "${SCRIPT_DIR}/workflow_audit.py" 2>&1; then
    printf "PASS py_compile: workflow_audit.py\n"
  else
    printf "FAIL py_compile: workflow_audit.py\n"
    ok=0
  fi
  rm -rf "${SCRIPT_DIR}/__pycache__"

  if command -v shellcheck >/dev/null 2>&1; then
    find "${SCRIPT_DIR}" -type f -name "*.sh" -exec shellcheck {} + 2>&1 || true
  else
    printf "\nshellcheck: not installed (skipped)\n"
  fi
  if command -v actionlint >/dev/null 2>&1; then
    actionlint "${REPO_ROOT}/.github/workflows/lab20-ci.yml" 2>&1 || true
  else
    printf "actionlint: not installed (skipped)\n"
  fi
  exit $((1 - ok))
) >> "${OUT_01}" || overall_fail=1

# 02: Workflow audit + self-test
OUT_02="${OUTPUT_DIR}/02-workflow-audit.txt"
write_header "${OUT_02}" "python3 workflow_audit.py"
if python3 "${SCRIPT_DIR}/workflow_audit.py" >> "${OUT_02}" 2>&1; then
  printf "\nResult: PASS\n" >> "${OUT_02}"
else
  printf "\nResult: FAIL\n" >> "${OUT_02}"
  overall_fail=1
fi

# 03: Secret / identifier scan
OUT_03="${OUTPUT_DIR}/03-secret-scan.txt"
write_header "${OUT_03}" "secret and identifier scan"
(
  ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/.github/workflows/lab20-ci.yml" "${REPO_ROOT}/README.md" || true)"
  if [[ -n "${hits}" ]]; then
    printf "FINDINGS:\n%s\n" "${hits}"
    ok=0
  else
    printf "PASS: no secrets, 12-digit numbers, long base64 tokens, or home paths found.\n"
  fi
  exit $((1 - ok))
) >> "${OUT_03}" || overall_fail=1

# 04: Documentation audit
OUT_04="${OUTPUT_DIR}/04-doc-audit.txt"
write_header "${OUT_04}" "documentation audit (TO VERIFY markers)"
(
  ok=1
  for tbl in "${SCRIPT_DIR}/docs/workflow-flow.md" "${SCRIPT_DIR}/docs/sha-pinning-notes.md" "${SCRIPT_DIR}/docs/experiments.md"; do
    if ! grep -q "TO VERIFY" "${tbl}"; then
      printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
      ok=0
    else
      printf "PASS TO VERIFY present in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_04}" || overall_fail=1

# 05: External links audit
OUT_05="${OUTPUT_DIR}/05-external-links.txt"
write_header "${OUT_05}" "external links audit against allowed-links.txt"
(
  links="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])\`]+" "${SCRIPT_DIR}" | sort -u || true)"
  if [[ -n "${links}" ]]; then
    unallowed="$(printf "%s\n" "${links}" | grep -Fxv -f "${SCRIPT_DIR}/allowed-links.txt" || true)"
    if [[ -n "${unallowed}" ]]; then
      printf "FAIL unallowed links:\n%s\n" "${unallowed}"
      exit 1
    fi
    printf "PASS all external links allowed:\n%s\n" "${links}"
  fi
) >> "${OUT_05}" || overall_fail=1

# 06: Execution note
OUT_06="${OUTPUT_DIR}/06-execution-note.txt"
write_header "${OUT_06}" "execution note"
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent.\n" >> "${OUT_06}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 20 static checks PASSED."
else
  echo "One or more Day 20 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

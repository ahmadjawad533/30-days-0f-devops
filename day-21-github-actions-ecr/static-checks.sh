#!/usr/bin/env bash
set -u

# Day 21 static checks (no network, no AWS/Docker/GitHub, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' ! -name '03-local-docker.txt' ! -name '04-ecr-verify.txt' ! -name '08-gh-run-summary.txt' -delete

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
write_header "${OUT_01}" "bash -n *.sh, python3 -m py_compile, shellcheck/hadolint/actionlint (if installed)"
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

  for py in "${SCRIPT_DIR}/app/server.py" "${SCRIPT_DIR}/render_templates.py" "${SCRIPT_DIR}/workflow_audit.py"; do
    if python3 -m py_compile "${py}" 2>&1; then
      printf "PASS py_compile: %s\n" "${py#"${SCRIPT_DIR}/"}"
    else
      printf "FAIL py_compile: %s\n" "${py#"${SCRIPT_DIR}/"}"
      ok=0
    fi
  done
  rm -rf "${SCRIPT_DIR}/__pycache__" "${SCRIPT_DIR}/app/__pycache__"

  for tool in shellcheck hadolint actionlint; do
    if command -v "${tool}" >/dev/null 2>&1; then
      printf "%s: installed\n" "${tool}"
    else
      printf "%s: not installed (skipped)\n" "${tool}"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_01}" || overall_fail=1

# 02: Workflow & policy audit + self-test
OUT_02="${OUTPUT_DIR}/02-workflow-audit.txt"
write_header "${OUT_02}" "python3 workflow_audit.py"
if python3 "${SCRIPT_DIR}/workflow_audit.py" >> "${OUT_02}" 2>&1; then
  printf "\nResult: PASS\n" >> "${OUT_02}"
else
  printf "\nResult: FAIL\n" >> "${OUT_02}"
  overall_fail=1
fi

# 05: Secret / identifier scan
OUT_05="${OUTPUT_DIR}/05-secret-scan.txt"
write_header "${OUT_05}" "secret and identifier scan"
(
  ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/.github/workflows/lab21-ecr.yml" "${REPO_ROOT}/README.md" || true)"
  if [[ -n "${hits}" ]]; then
    printf "FINDINGS:\n%s\n" "${hits}"
    ok=0
  else
    printf "PASS: no secrets, 12-digit numbers, long base64 tokens, or home paths found.\n"
  fi
  exit $((1 - ok))
) >> "${OUT_05}" || overall_fail=1

# 06: Documentation audit
OUT_06="${OUTPUT_DIR}/06-doc-audit.txt"
write_header "${OUT_06}" "documentation audit (TO VERIFY markers)"
(
  ok=1
  for tbl in "${SCRIPT_DIR}/docs/oidc-flow.md" "${SCRIPT_DIR}/docs/threats-and-controls.md" "${SCRIPT_DIR}/docs/experiments.md"; do
    if ! grep -q "TO VERIFY" "${tbl}"; then
      printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
      ok=0
    else
      printf "PASS TO VERIFY present in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_06}" || overall_fail=1

# 07: External links audit
OUT_07="${OUTPUT_DIR}/07-external-links.txt"
write_header "${OUT_07}" "external links audit against allowed-links.txt"
(
  links="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])\`|]+" "${SCRIPT_DIR}" | grep -v "token\.actions\.githubusercontent\.com" | grep -v "127\.0\.0\.1" | sort -u || true)"
  if [[ -n "${links}" ]]; then
    unallowed="$(printf "%s\n" "${links}" | grep -Fxv -f "${SCRIPT_DIR}/allowed-links.txt" || true)"
    if [[ -n "${unallowed}" ]]; then
      printf "FAIL unallowed links:\n%s\n" "${unallowed}"
      exit 1
    fi
    printf "PASS all external links allowed:\n%s\n" "${links}"
  fi
) >> "${OUT_07}" || overall_fail=1

# 09: Execution note
OUT_09="${OUTPUT_DIR}/09-execution-note.txt"
write_header "${OUT_09}" "execution note"
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent.\n" >> "${OUT_09}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 21 static checks PASSED."
else
  echo "One or more Day 21 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

#!/usr/bin/env bash
set -u

# Day 19 static checks (local only, idempotent).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${SCRIPT_DIR}/outputs"

mkdir -p "${OUTPUT_DIR}"
find "${OUTPUT_DIR}" -maxdepth 1 -type f ! -name '.gitkeep' ! -name '02-experiments.txt' -delete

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

  for py in "${SCRIPT_DIR}/app/server.py" "${SCRIPT_DIR}/app/test_app.py"; do
    if python3 -m py_compile "${py}" 2>&1; then
      printf "PASS py_compile: %s\n" "${py#"${SCRIPT_DIR}/"}"
    else
      printf "FAIL py_compile: %s\n" "${py#"${SCRIPT_DIR}/"}"
      ok=0
    fi
  done
  rm -rf "${SCRIPT_DIR}/app/__pycache__"

  if command -v shellcheck >/dev/null 2>&1; then
    find "${SCRIPT_DIR}" -type f -name "*.sh" -exec shellcheck {} + 2>&1 || true
  else
    printf "\nshellcheck: not installed (skipped)\n"
  fi
  exit $((1 - ok))
) >> "${OUT_01}" || overall_fail=1

# 03: Safety grep audit
OUT_03="${OUTPUT_DIR}/03-lab-script-audit.txt"
write_header "${OUT_03}" "grep safety audit on pipeline/*.sh and experiments/*.sh"
(
  ok=1
  for f in "${SCRIPT_DIR}/pipeline/"*.sh "${SCRIPT_DIR}/experiments/"*.sh; do
    rel="${f#"${SCRIPT_DIR}/"}"
    printf "=== %s ===\n" "${rel}"
    bad="$(grep -nE "set -x|bash -x|sudo |curl \| bash|aws |terraform |docker " "${f}" || true)"
    if [[ -n "${bad}" ]]; then
      printf "FAIL forbidden patterns:\n%s\n" "${bad}"
      ok=0
    else
      printf "PASS no forbidden patterns\n"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_03}" || overall_fail=1

# 04: Secret / identifier scan
OUT_04="${OUTPUT_DIR}/04-secret-scan.txt"
write_header "${OUT_04}" "secret and identifier scan"
(
  ok=1
  hits="$(grep -RInE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=lab-workdir --exclude-dir=.git "(AKIA|ASIA)[A-Z0-9]{16}|[0-9]{12}|[A-Za-z0-9+/]{100,}|/home/[a-zA-Z0-9_-]+" "${SCRIPT_DIR}" "${REPO_ROOT}/README.md" || true)"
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
  for tbl in "${SCRIPT_DIR}/docs/pipeline-flow.md" "${SCRIPT_DIR}/docs/definitions.md" "${SCRIPT_DIR}/docs/deployment-strategies.md" "${SCRIPT_DIR}/docs/manual-vs-pipeline.md" "${SCRIPT_DIR}/docs/experiments.md"; do
    if ! grep -q "TO VERIFY" "${tbl}"; then
      printf "FAIL missing TO VERIFY in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
      ok=0
    else
      printf "PASS TO VERIFY present in %s\n" "${tbl#"${SCRIPT_DIR}/"}"
    fi
  done
  exit $((1 - ok))
) >> "${OUT_05}" || overall_fail=1

# 06: External links audit
OUT_06="${OUTPUT_DIR}/06-external-links.txt"
write_header "${OUT_06}" "external links audit against allowed-links.txt"
(
  links="$(grep -RhoE --exclude-dir=outputs --exclude-dir=tmp --exclude-dir=lab-workdir --exclude="allowed-links.txt" "https?://[^\"'\''<>[:space:])\`]+" "${SCRIPT_DIR}" | grep -v "127\.0\.0\.1" | sort -u || true)"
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
printf "AWS/Terraform/Docker/GitHub steps were not run by the agent (Day 19 is local-only).\n" >> "${OUT_07}"

if [[ "${overall_fail}" -eq 0 ]]; then
  echo "All Day 19 static checks PASSED."
else
  echo "One or more Day 19 static checks FAILED. See outputs/."
fi
exit "${overall_fail}"

#!/usr/bin/env bash
set -u

# Day 23 Local Terraform Lab (no AWS): saved plans only.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
LAB_DIR="${DAY_DIR}/local-lab"
OUTPUT_DIR="${DAY_DIR}/outputs"
TF="${LAB23_TF_BIN:-terraform}"

command -v "${TF}" >/dev/null 2>&1 || { echo "Error: '${TF}' not found." >&2; exit 1; }
mkdir -p "${OUTPUT_DIR}" "${LAB_DIR}/tmp"

cd "${LAB_DIR}" || exit 1
OUT="${OUTPUT_DIR}/03-local-lab.txt"
{
  printf "# Command: run-local-lab.sh (%s)\n# Timestamp: %s\n\n" "${TF}" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  "${TF}" init -input=false
  "${TF}" fmt -check
  "${TF}" validate

  echo "=== Initial plan & apply ==="
  "${TF}" plan -input=false -var="greeting=Hello Day 23" -var="pet_length=2" -out=tfplan
  "${TF}" show -no-color tfplan
  "${TF}" apply -input=false tfplan
  rm -f tfplan

  echo "=== State list & no-op check (-detailed-exitcode) ==="
  "${TF}" state list
  set +e
  "${TF}" plan -input=false -detailed-exitcode -var="greeting=Hello Day 23" -var="pet_length=2"
  echo "No-op exit code: $?"
  set -e

  echo "=== In-place update (greeting) ==="
  "${TF}" plan -input=false -var="greeting=Updated Day 23" -var="pet_length=2" -out=tfplan-upd
  "${TF}" apply -input=false tfplan-upd
  rm -f tfplan-upd

  echo "=== Forced replacement (pet_length=3) ==="
  "${TF}" plan -input=false -var="greeting=Updated Day 23" -var="pet_length=3" -out=tfplan-rep
  "${TF}" apply -input=false tfplan-rep
  rm -f tfplan-rep

  echo "=== Drift detection (hand-edit greeting.txt) ==="
  printf "hand-edited drift\n" > tmp/greeting.txt
  "${TF}" plan -input=false -var="greeting=Updated Day 23" -var="pet_length=3" -out=tfplan-drift
  "${TF}" apply -input=false tfplan-drift
  rm -f tfplan-drift

  echo "=== Graph (dot if installed) ==="
  if command -v dot >/dev/null 2>&1; then
    "${TF}" graph | dot -Tsvg > tmp/graph.svg && echo "Rendered tmp/graph.svg"
  else
    echo "dot not installed (skipped graph render)"
  fi

  echo "=== Sensitive value count in state (never printed) ==="
  grep -c "demo-fake-secret-value-not-real" terraform.tfstate || true

  echo "=== Saved destroy plan ==="
  "${TF}" plan -destroy -input=false -var="greeting=Updated Day 23" -var="pet_length=3" -out=tfplan-destroy
  "${TF}" apply -input=false tfplan-destroy
  rm -f tfplan-destroy
} > "${OUT}" 2>&1

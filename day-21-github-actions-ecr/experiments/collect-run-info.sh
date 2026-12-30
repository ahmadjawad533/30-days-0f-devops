#!/usr/bin/env bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)/outputs"
command -v gh >/dev/null 2>&1 || { echo "gh CLI not installed." >&2; exit 1; }

OUT="${OUTPUT_DIR}/08-gh-run-summary.txt"
{
  printf "# Command: gh run list --workflow lab21-ecr.yml --limit 5\n"
  printf "# Timestamp: %s\n\n" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  gh run list --workflow lab21-ecr.yml --limit 5 2>&1 \
    | sed -E 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<redacted-email>/g; s/gh[pousr]_[A-Za-z0-9_]+/<redacted-token>/g'
} > "${OUT}"

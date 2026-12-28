#!/usr/bin/env bash
set -u
# Written only: pins requirements.in into requirements.txt inside a local venv under ../tmp/.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP_VENV="$(cd "${SCRIPT_DIR}/.." && pwd)/tmp/pin-venv"
mkdir -p "$(dirname "${TMP_VENV}")"
python3 -m venv "${TMP_VENV}"
"${TMP_VENV}/bin/pip" install --upgrade pip >/dev/null
"${TMP_VENV}/bin/pip" install -r "${SCRIPT_DIR}/requirements.in" >/dev/null
"${TMP_VENV}/bin/pip" freeze > "${SCRIPT_DIR}/requirements.txt"
rm -rf "${TMP_VENV}"
echo "Pinned ${SCRIPT_DIR}/requirements.txt"

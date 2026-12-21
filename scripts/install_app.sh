#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

./scripts/build_app.sh release

DEST="/Applications"
if [[ ! -w "${DEST}" ]]; then
    DEST="${HOME}/Applications"
    mkdir -p "${DEST}"
fi
TARGET="${DEST}/Gilak.app"

rm -rf "${TARGET}"
ditto "dist/Gilak.app" "${TARGET}"

# Restart any running copy so the newly installed binary is the one running.
pkill -x Gilak 2>/dev/null || true
sleep 0.5
open "${TARGET}"

echo "Installed ${TARGET}"
echo "Grant access to THIS copy once: System Settings › Privacy & Security › System & App Protection Override › + › Gilak › Choose Apps."

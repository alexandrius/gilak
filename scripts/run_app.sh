#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
./scripts/build_app.sh "${1:-release}"
open "dist/Gilak.app"

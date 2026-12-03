#!/bin/zsh
# Renders every screen (popup states, menu, settings tabs) to PNGs using the real views.
# Needs no Screen Recording permission. Your own settings are not touched.
# Usage: scripts/snapshot.sh [output-folder]   (default: /tmp/reword-snapshots)
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-/tmp/reword-snapshots}"
rm -rf "$out"
build/Build/Products/Debug/Reword.app/Contents/MacOS/Reword --snapshot "$out"

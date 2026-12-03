#!/bin/zsh
# Renders every screen (popup states, menu, settings tabs) to PNGs using the real views.
# Needs no Screen Recording permission. Your own settings are not touched.
# Usage: scripts/snapshot.sh [output-folder]   (default: /tmp/reword-snapshots)
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-/tmp/reword-snapshots}"
rm -rf "$out"
# Show the default shortcut (⌃⌥R) rather than whatever this Mac has saved. "-key value" arguments
# only last for this run and are never written to disk. Values are plist strings, hence the outer quotes.
build/Build/Products/Debug/Reword.app/Contents/MacOS/Reword --snapshot "$out" \
  -KeyboardShortcuts_rewrite '"{\"carbonKeyCode\":15,\"carbonModifiers\":6144}"' \
  -KeyboardShortcuts_debugWindow '"{\"carbonKeyCode\":2,\"carbonModifiers\":2304}"'

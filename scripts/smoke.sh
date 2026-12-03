#!/bin/zsh
# One real rewrite through `claude -p` (or `codex exec`), using the same Rewriter as the app.
# Usage: echo "hey can u send me that file" | scripts/smoke.sh [--provider chatgpt] [--model sonnet] [--note "UK English, casual"] [--instruction "make it warmer"]
set -euo pipefail
cd "$(dirname "$0")/../Packages/RewordCore"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
swift build --product reword-smoke >/dev/null
.build/debug/reword-smoke "$@"

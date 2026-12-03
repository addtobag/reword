#!/bin/zsh
# Runs the unit tests (prompt building, response parsing, Rewriter errors, settings, Claude and Codex status).
set -euo pipefail
cd "$(dirname "$0")/../Packages/RewordCore"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
swift test 2>&1 | grep -E "error|failed|Executed .* tests" | tail -5

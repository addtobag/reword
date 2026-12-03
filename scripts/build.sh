#!/bin/zsh
# Generates the Xcode project and builds Reword.app (Debug by default).
# Usage: scripts/build.sh [Debug|Release]
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
config="${1:-Debug}"
xcodegen generate --quiet
xcodebuild -project Reword.xcodeproj -scheme Reword -configuration "$config" \
  -derivedDataPath build -destination 'platform=macOS' build | grep -E "error:|warning: .*Reword/|BUILD" || true
app="build/Build/Products/$config/Reword.app"
[[ -d "$app" ]] && echo "Built $app"

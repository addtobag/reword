#!/bin/zsh
# Builds a universal (Apple silicon + Intel) Release Reword.app and zips it for a GitHub release.
# Usage: scripts/package.sh   ->  dist/Reword.zip
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodegen generate --quiet
xcodebuild -project Reword.xcodeproj -scheme Reword -configuration Release \
  -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build | grep -E "error:|BUILD" || true
app="build/Build/Products/Release/Reword.app"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
mkdir -p dist
zip="dist/Reword.zip"   # same name every release, so the site's download link never changes
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Architectures: $(lipo -archs "$app/Contents/MacOS/Reword")"
echo "Made $zip (version $version)"

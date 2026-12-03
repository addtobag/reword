#!/bin/zsh
# Builds a universal (Apple silicon + Intel) Release Reword.app, signs it with the Developer ID,
# notarises and staples it, and zips it for a GitHub release.
# Usage: scripts/package.sh            ->  dist/Reword.zip (signed + notarised)
#        scripts/package.sh --unsigned ->  dist/Reword.zip (ad-hoc signed, for building it yourself)
# Notarising needs a saved notarytool login named "reword" in the Keychain, made once with:
#   xcrun notarytool store-credentials reword --apple-id <apple id> --team-id 59RX874XZL
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

team="59RX874XZL"
identity="Developer ID Application"
profile="reword"
unsigned=false
[[ "${1:-}" == "--unsigned" ]] && unsigned=true

signing=()
if ! $unsigned; then
  if ! security find-identity -v -p codesigning | grep -q "$identity: .*($team)"; then
    echo "No \"$identity\" certificate for team $team in the Keychain. Use --unsigned to skip." >&2; exit 1
  fi
  if ! xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1; then
    echo "No notarytool login \"$profile\" in the Keychain (see the top of this script). Use --unsigned to skip." >&2; exit 1
  fi
  signing=(CODE_SIGN_IDENTITY="$identity" DEVELOPMENT_TEAM="$team" CODE_SIGN_STYLE=Manual
           ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS=--timestamp CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO)
fi

xcodegen generate --quiet
rm -rf build/Build/Products/Release/Reword.app
xcodebuild -project Reword.xcodeproj -scheme Reword -configuration Release \
  -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO "${signing[@]}" build | grep -E "error:|BUILD" || true
app="build/Build/Products/Release/Reword.app"
[[ -d "$app" ]] || { echo "Build failed" >&2; exit 1; }
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
mkdir -p dist
zip="dist/Reword.zip"   # same name every release, so the site's download link never changes
rm -f "$zip"

if ! $unsigned; then
  codesign --verify --strict --deep "$app"
  ditto -c -k --keepParent "$app" "$zip"
  echo "Sending to Apple to notarise (usually a minute or two)..."
  xcrun notarytool submit "$zip" --keychain-profile "$profile" --wait | tee build/notarize.log
  grep -q "status: Accepted" build/notarize.log || { echo "Notarisation failed; see build/notarize.log" >&2; exit 1; }
  xcrun stapler staple "$app"
  spctl --assess --type execute --verbose "$app"
  rm -f "$zip"
fi

ditto -c -k --keepParent "$app" "$zip"
echo "Architectures: $(lipo -archs "$app/Contents/MacOS/Reword")"
echo "Made $zip (version $version$($unsigned && echo ", unsigned" || echo ", signed and notarised"))"

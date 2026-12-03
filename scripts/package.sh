#!/bin/zsh
# Builds a universal (Apple silicon + Intel) Release Reword.app, signs it with the Developer ID,
# notarises and staples it, and makes a drag-to-Applications DMG and a zip for a GitHub release.
# Usage: scripts/package.sh            ->  dist/Reword.dmg and dist/Reword.zip (signed + notarised)
#        scripts/package.sh --unsigned ->  the same, ad-hoc signed (for building it yourself)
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

# Reword.dmg: the drag-to-Applications window (background from make-dmg-background.swift, layout in
# dmg-settings.py). dmgbuild lives in a venv under build/, made on first use with uv. It must be 2.0+
# (1.6.6 and older write a background bookmark that macOS 26.2+ Finder rejects, losing the whole layout).
dmg="dist/Reword.dmg"
rm -f "$dmg"
if ! build/dmg-venv/bin/dmgbuild --version 2>/dev/null | grep -q "dmgbuild [2-9]"; then
  command -v uv >/dev/null || { echo "Making the DMG needs uv (https://docs.astral.sh/uv/)" >&2; exit 1; }
  rm -rf build/dmg-venv
  uv venv -q --python 3.12 build/dmg-venv && uv pip install -q --python build/dmg-venv/bin/python "dmgbuild>=2,<3"
fi
swift scripts/make-dmg-background.swift build/dmg >/dev/null
build/dmg-venv/bin/dmgbuild -s scripts/dmg-settings.py -D app="$app" -D background=build/dmg/background.png Reword "$dmg" 2>&1 \
  | grep -v -E "deprecated" || true
[[ -f "$dmg" ]] || { echo "Making the DMG failed" >&2; exit 1; }
if ! $unsigned; then
  cert=$(security find-identity -v -p codesigning | grep "$identity: .*($team)" | head -1 | awk '{print $2}')
  codesign --sign "$cert" --timestamp "$dmg"
  echo "Sending the DMG to Apple to notarise..."
  xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait | tee build/notarize-dmg.log
  grep -q "status: Accepted" build/notarize-dmg.log || { echo "DMG notarisation failed; see build/notarize-dmg.log" >&2; exit 1; }
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
fi

echo "Architectures: $(lipo -archs "$app/Contents/MacOS/Reword")"
echo "Made $dmg and $zip (version $version$($unsigned && echo ", unsigned" || echo ", signed and notarised"))"

#!/bin/bash
# Builds SwiftNote.app and packages it as a styled DMG (create-dmg) and a .zip (ditto, used by Homebrew).
# Needs: Xcode and Node 20+ (the npm create-dmg package runs through npx). For the old Homebrew script: DMG_TOOL=brew, brew install create-dmg.
set -euo pipefail
cd "$(dirname "$0")"
source ./signing.sh
source ./prereqs.sh
ensure_git_lfs
ensure_sparkle
# A merge with GitHub can leave the hand-edited project file broken; say so before a long build fails.
if command -v python3 >/dev/null 2>&1; then
  python3 tools/check-project.py || { echo "✖︎ The Xcode project file looks wrong (see above). Unzip the latest SwiftNote-Package over this folder and run again."; exit 1; }
fi
# The logic tests are quick. A failure is shown but never blocks a release (set SKIP_TESTS=1 to skip them).
if [ -z "${SKIP_TESTS:-}" ] && command -v swift >/dev/null 2>&1; then
  echo "▶︎ Running the logic tests"
  swift test > tests.log 2>&1 || {
    echo "  Tests did not pass. First problems (full output is in tests.log):"
    grep -E "error:|Fatal error|failed \(|XCTAssert" tests.log | head -n 12 | sed 's/^/    /' || true
  }
  grep -E "Executed [0-9]+ tests" tests.log | tail -n 1 | sed 's/^/  /' || true
  echo "  (Test failures above are a warning only. The build continues.)"
fi
# Start from a clean build folder: a leftover build from an older project layout can leave Sparkle half-extracted
# ("The file Sparkle-product couldn't be opened"). Packages are downloaded into the same folder the build uses.
rm -rf build
resolve_packages SwiftNote.xcodeproj build
resolve_team

if [ "${DMG_TOOL:-npm}" = "brew" ]; then
  command -v create-dmg >/dev/null || { echo "create-dmg not found. Install it with: brew install create-dmg"; exit 1; }
else
  command -v npx >/dev/null || { echo "npx not found. Install Node 20+ (brew install node), or use DMG_TOOL=brew."; exit 1; }
fi

OUT="$PWD/dist"; rm -rf "$OUT"; mkdir -p "$OUT"

# Sign with your Apple Development identity when there is one (free Apple IDs work), otherwise ad hoc.
if [ -n "$TEAM" ]; then
  echo "▶︎ Signing with Apple Development (team $TEAM)"
  SIGN=(DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" CODE_SIGNING_ALLOWED=YES -allowProvisioningUpdates)
else
  echo "⚠︎ No Apple Development certificate found, so this build is signed ad hoc."
  echo "  Fix: Xcode ▸ Settings ▸ Accounts ▸ add your Apple ID ▸ Manage Certificates ▸ + ▸ Apple Development."
  SIGN=(CODE_SIGN_IDENTITY="-" CODE_SIGNING_ALLOWED=YES)
fi

build_app() {
  xcodebuild -project SwiftNote.xcodeproj -scheme SwiftNote -configuration Release \
    -derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages "${SIGN[@]}" build > build.log 2>&1
}
echo "▶︎ Building Release app…"
if ! build_app; then
  # A stale Swift package cache is the usual cause of odd "couldn't be opened" errors. Clear it once and try again.
  if grep -qE "couldn.t be opened|-product" build.log; then
    echo "↻ Clearing the Swift package caches and trying once more…"
    rm -rf "$HOME/Library/Caches/org.swift.swiftpm" "$HOME"/Library/Developer/Xcode/DerivedData/SwiftNote-* build
    resolve_packages SwiftNote.xcodeproj build
    build_app || true
  fi
fi
if ! grep -q "BUILD SUCCEEDED" build.log; then
  echo "✖︎ Build failed. Errors:"
  grep -E "error:|\*\* BUILD FAILED" build.log | sort -u | head -n 30
  if grep -q "git-lfs" build.log; then echo "Hint: run ./prereqs.sh (installs git-lfs), then try again."; fi
  echo "(full log: $PWD/build.log)"
  exit 1
fi

APP="build/Build/Products/Release/SwiftNote.app"
[ -d "$APP" ] || { echo "Build failed: $APP missing"; exit 1; }

echo "▶︎ Checking the signature"
codesign --verify --deep --strict "$APP" || { echo "✖︎ The app's signature is broken (see above)."; exit 1; }
codesign -dv --verbose=2 "$APP" 2>&1 | grep -E "^(Authority|TeamIdentifier|Signature)" | sed 's/^/  /'
if [ -n "$TEAM" ] && codesign -dv "$APP" 2>&1 | grep -q "Signature=adhoc"; then
  echo "✖︎ Expected an Apple Development signature but the app is ad hoc. See build.log."; exit 1
fi

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"

echo "▶︎ Creating DMG…"
# Default: the npm create-dmg package (npm i -g create-dmg, or run through npx). It lays the window out itself.
# DMG_TOOL=brew uses the Homebrew create-dmg script with the custom background in dmg/ instead.
if [ "${DMG_TOOL:-npm}" = "brew" ]; then
  set +e
  create-dmg \
    --volname "SwiftNote" \
    --volicon "dmg/VolumeIcon.icns" \
    --background "dmg/Background.tiff" \
    --window-pos 200 120 \
    --window-size 660 400 \
    --icon-size 110 \
    --icon "SwiftNote.app" 165 200 \
    --hide-extension "SwiftNote.app" \
    --app-drop-link 495 200 \
    --no-internet-enable \
    "$OUT/SwiftNote.dmg" \
    "$STAGE"
  STATUS=$?
  set -e
  # The Homebrew script exits 2 when it only skipped code-signing; the DMG is still fine.
  if [ $STATUS -ne 0 ] && [ $STATUS -ne 2 ]; then echo "create-dmg failed ($STATUS)"; rm -rf "$STAGE"; exit $STATUS; fi
else
  # Signs the DMG only when DMG_SIGN=1 (needs a Developer ID certificate). Otherwise it is left unsigned.
  SIGN_FLAG="--no-code-sign"; [ "${DMG_SIGN:-0}" = "1" ] && SIGN_FLAG=""
  # --no-version-in-filename keeps the name SwiftNote.dmg, which release.sh renames to include the version.
  # The package refuses to run in a folder with a license.txt/.rtf only if it wants to add an agreement; ours is LICENSE, so none is added.
  npx --yes create-dmg@8 --overwrite --no-version-in-filename $SIGN_FLAG "$STAGE/SwiftNote.app" "$OUT"
fi
rm -rf "$STAGE"
[ -f "$OUT/SwiftNote.dmg" ] || { echo "DMG not found at $OUT/SwiftNote.dmg"; exit 1; }

echo "▶︎ Creating ZIP…"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT/SwiftNote.zip"

echo "✅ Done: $OUT/SwiftNote.dmg and $OUT/SwiftNote.zip"

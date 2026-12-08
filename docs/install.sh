#!/bin/bash
# SwiftNote installer.
#   curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash
#   curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash -s -- --version 1.2.2
#   curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash -s -- --uninstall
#
# What it does: downloads SwiftNote-<version>.zip from the GitHub release, checks its SHA-256 when the release
# publishes one, copies SwiftNote.app into /Applications (or ~/Applications), clears the quarantine flag
# (the app isn't notarised yet) and opens it. It never touches your notes.
# Read it first if you like: https://github.com/TheShadowNinjaGMD/SwiftNote/blob/main/install.sh
set -euo pipefail

REPO="${SWIFTNOTE_REPO:-TheShadowNinjaGMD/SwiftNote}"
DL_BASE="${SWIFTNOTE_DL_BASE:-https://github.com/$REPO/releases/download}"
LATEST_URL="${SWIFTNOTE_LATEST_URL:-https://github.com/$REPO/releases/latest}"
VERSION="${SWIFTNOTE_VERSION:-}"
OPEN_APP=1
UNINSTALL=0

say()  { printf '\033[1m▶︎ %s\033[0m\n' "$*"; }
warn() { printf '\033[33m! %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[31m✖︎ %s\033[0m\n' "$*" >&2; exit 1; }

usage() {
  cat <<USAGE
SwiftNote installer
  --version <x.y.z>   install a specific version (default: the latest release)
  --no-open           don't open SwiftNote when it's installed
  --uninstall         remove SwiftNote.app (your notes are kept)
  --help              show this message
Environment: SWIFTNOTE_DEST=<folder> installs somewhere other than /Applications.
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --version) VERSION="${2:?--version needs a number, e.g. 1.2.2}"; shift 2 ;;
    --no-open) OPEN_APP=0; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage; die "Unknown option: $1" ;;
  esac
done

if [ "$(uname -s)" != "Darwin" ] && [ -z "${SWIFTNOTE_ALLOW_NON_MAC:-}" ]; then
  die "SwiftNote is a Mac app. This installer only runs on macOS."
fi
if [ "$(uname -s)" = "Darwin" ]; then
  major="$(sw_vers -productVersion | cut -d. -f1)"
  [ "${major:-0}" -ge 14 ] || die "SwiftNote needs macOS 14 (Sonoma) or later. You have $(sw_vers -productVersion)."
fi
command -v curl >/dev/null || die "curl is required."

# Where to put the app.
if [ -n "${SWIFTNOTE_DEST:-}" ]; then
  DEST="$SWIFTNOTE_DEST"
elif [ -w /Applications ]; then
  DEST="/Applications"
else
  DEST="$HOME/Applications"
fi
mkdir -p "$DEST"
APP="$DEST/SwiftNote.app"

running() { pgrep -x SwiftNote >/dev/null 2>&1; }
quit_app() {
  if running && command -v osascript >/dev/null; then
    say "Quitting SwiftNote"
    osascript -e 'tell application "SwiftNote" to quit' >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do running || break; sleep 0.5; done
  fi
}

if [ "$UNINSTALL" = 1 ]; then
  quit_app
  if [ -d "$APP" ]; then rm -rf "$APP"; say "Removed $APP"; else warn "SwiftNote isn't in $DEST"; fi
  echo "Your notes are untouched (~/Library/Application Support/SwiftNote)."
  exit 0
fi

# Work out the version.
if [ -z "$VERSION" ]; then
  say "Finding the latest version"
  final="$(curl -fsSIL -o /dev/null -w '%{url_effective}' "$LATEST_URL")" || die "Couldn't reach GitHub."
  VERSION="${final##*/}"; VERSION="${VERSION#v}"
fi
case "$VERSION" in
  [0-9]*.[0-9]*) ;;
  *) die "Couldn't work out the latest version (got '$VERSION'). Try --version 1.2.2" ;;
esac

ASSET="SwiftNote-$VERSION.zip"
URL="$DL_BASE/v$VERSION/$ASSET"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say "Downloading SwiftNote $VERSION"
curl -fL --progress-bar -o "$TMP/$ASSET" "$URL" || die "Download failed: $URL"

# Verify the download when the release publishes a checksum.
if curl -fsSL -o "$TMP/$ASSET.sha256" "$URL.sha256" 2>/dev/null; then
  expected="$(awk '{print $1; exit}' "$TMP/$ASSET.sha256")"
  if command -v shasum >/dev/null; then actual="$(shasum -a 256 "$TMP/$ASSET" | awk '{print $1}')"
  else actual="$(sha256sum "$TMP/$ASSET" | awk '{print $1}')"; fi
  [ "$expected" = "$actual" ] || die "Checksum mismatch. Expected $expected but got $actual. Nothing was installed."
  say "Checksum verified"
else
  warn "This release doesn't publish a checksum; skipping verification."
fi

say "Unpacking"
if command -v ditto >/dev/null; then ditto -x -k "$TMP/$ASSET" "$TMP/out"
else mkdir -p "$TMP/out" && unzip -q "$TMP/$ASSET" -d "$TMP/out"; fi
[ -d "$TMP/out/SwiftNote.app" ] || die "SwiftNote.app wasn't in the download."

quit_app
say "Installing to $DEST"
rm -rf "$APP"
if command -v ditto >/dev/null; then ditto "$TMP/out/SwiftNote.app" "$APP"; else cp -R "$TMP/out/SwiftNote.app" "$APP"; fi
command -v xattr >/dev/null && xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

printf '\033[32m✅ SwiftNote %s is installed at %s\033[0m\n' "$VERSION" "$APP"
echo "Update later with: brew upgrade --cask swiftnote (if you used Homebrew), re-run this installer, or use Check for Updates… in the app."
if [ "$OPEN_APP" = 1 ] && command -v open >/dev/null; then open "$APP"; fi

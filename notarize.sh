#!/bin/bash
# Notarise and staple a SwiftNote build so other Macs open it without the Gatekeeper warning.
# Needs a paid Apple Developer ID (a free Personal Team can't notarise) and a saved notary profile:
#   xcrun notarytool store-credentials swiftnote-notary --apple-id you@example.com --team-id TEAMID
# Usage: ./notarize.sh dist/SwiftNote-1.5.7.dmg      (NOTARY_PROFILE=swiftnote-notary by default)
set -euo pipefail
cd "$(dirname "$0")"

FILE="${1:?Usage: ./notarize.sh <path to .dmg, .zip or .app>}"
PROFILE="${NOTARY_PROFILE:-swiftnote-notary}"
[ -e "$FILE" ] || { echo "Can't find $FILE"; exit 1; }

if ! xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
  echo "No notary profile called '$PROFILE'. Create it first:"
  echo "  xcrun notarytool store-credentials $PROFILE --apple-id <you> --team-id <TEAMID>"
  exit 1
fi
if ! codesign -dv --verbose=2 "$FILE" 2>&1 | grep -q "Developer ID"; then
  case "$FILE" in *.app) echo "⚠︎ $FILE isn't signed with a Developer ID, so Apple will reject it." ;; esac
fi

echo "▶︎ Submitting $FILE (this usually takes a few minutes)"
xcrun notarytool submit "$FILE" --keychain-profile "$PROFILE" --wait

case "$FILE" in
  *.zip) echo "ℹ︎ A .zip can't be stapled. Notarise the .app or the .dmg to staple." ;;
  *) echo "▶︎ Stapling"; xcrun stapler staple "$FILE"; xcrun stapler validate "$FILE" ;;
esac
echo "✅ Notarised: $FILE"

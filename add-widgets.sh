#!/bin/bash
# Optional: build SwiftNote WITH its widget, Control Center controls and Atoll live activity.
#
# Needs: an Apple Developer team (free "Personal Team" works for running on your own Mac),
#        XcodeGen  ->  brew install xcodegen
# Usage: ./add-widgets.sh [TEAM_ID]        e.g. ./add-widgets.sh AB12CDE345   (found automatically from your Apple Development certificate if left out)
#        (find your Team ID in Xcode ▸ Settings ▸ Accounts, or developer.apple.com ▸ Membership)
#
# It writes SwiftNoteWidgets.xcodeproj next to the normal project and leaves SwiftNote.xcodeproj untouched,
# so ./release.sh keeps working exactly as before.
set -euo pipefail
cd "$(dirname "$0")"

source ./signing.sh
[ -n "${1:-}" ] && TEAM_ID="$1"
resolve_team
TEAM_ID="$TEAM"
[ -n "$TEAM_ID" ] || { echo "Usage: ./add-widgets.sh [TEAM_ID]   (no Apple Development certificate found; Xcode ▸ Settings ▸ Accounts shows the ID)"; exit 1; }
command -v xcodegen >/dev/null || { echo "XcodeGen not found. Install it with: brew install xcodegen"; exit 1; }
[ -x /usr/libexec/PlistBuddy ] || { echo "This script needs macOS (PlistBuddy)."; exit 1; }

GROUP="$TEAM_ID.group.com.anaypatro.SwiftNote"
MARKETING_VERSION="$(grep -m1 'MARKETING_VERSION' SwiftNote.xcodeproj/project.pbxproj | sed -E 's/.*= ([0-9.]+);.*/\1/')"
BUILD_NUMBER="$(grep -m1 'CURRENT_PROJECT_VERSION' SwiftNote.xcodeproj/project.pbxproj | sed -E 's/.*= ([0-9]+);.*/\1/')"

echo "▶︎ Preparing Widgets/build"
rm -rf Widgets/build && mkdir -p Widgets/build

# The app's Info.plist, plus the App Group the widgets read from.
cp SwiftNote/Info.plist Widgets/build/App-Info.plist
/usr/libexec/PlistBuddy -c "Add :SNGroupID string $GROUP" Widgets/build/App-Info.plist

# The app's entitlements, plus the App Group.
cp SwiftNote/SwiftNote.entitlements Widgets/build/App.entitlements
/usr/libexec/PlistBuddy -c "Add :com.apple.security.application-groups array" Widgets/build/App.entitlements
/usr/libexec/PlistBuddy -c "Add :com.apple.security.application-groups:0 string $GROUP" Widgets/build/App.entitlements

cat > Widgets/build/Widgets-Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleDisplayName</key><string>SwiftNote Widgets</string>
	<key>CFBundleExecutable</key><string>\$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key><string>\$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>\$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key><string>XPC!</string>
	<key>CFBundleShortVersionString</key><string>\$(MARKETING_VERSION)</string>
	<key>CFBundleVersion</key><string>\$(CURRENT_PROJECT_VERSION)</string>
	<key>SNGroupID</key><string>$GROUP</string>
	<key>NSExtension</key>
	<dict>
		<key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string>
	</dict>
</dict>
</plist>
PLIST

cat > Widgets/build/Widgets.entitlements <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.security.app-sandbox</key><true/>
	<key>com.apple.security.application-groups</key>
	<array><string>$GROUP</string></array>
</dict>
</plist>
PLIST

echo "▶︎ Generating SwiftNoteWidgets.xcodeproj"
TEAM_ID="$TEAM_ID" MARKETING_VERSION="$MARKETING_VERSION" BUILD_NUMBER="$BUILD_NUMBER" \
  xcodegen --spec project.widgets.yml --project . >/dev/null

echo
echo "✅ Done. Next:"
echo "   1. open SwiftNoteWidgets.xcodeproj and press ⌘R (Xcode signs it with your team)."
echo "   2. Right-click the desktop ▸ Edit Widgets ▸ SwiftNote ▸ Quick Note."
echo "   3. macOS 26: open Control Center ▸ Edit Controls to add New Note and Dictate."
echo "   4. Atoll: allow SwiftNote in Atoll ▸ Settings ▸ Extensions."
echo
echo "Note: the widgets only appear for builds signed with your team. Public releases built with ./release.sh stay ad-hoc signed,"
echo "so they don't include the widgets until SwiftNote is signed with an Apple Developer ID."

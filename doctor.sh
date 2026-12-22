#!/bin/bash
# Checks the things that most often break a SwiftNote build on a Mac and says how to fix each one.
cd "$(dirname "$0")"
ok(){ echo "✅ $1"; }; warn(){ echo "⚠︎ $1"; [ -n "${2:-}" ] && echo "   → $2"; PROBLEMS=1; }
PROBLEMS=0
XC="$(xcodebuild -version 2>/dev/null | head -1)"
[ -n "$XC" ] && ok "$XC" || warn "Xcode isn't installed or selected" "sudo xcode-select -s /Applications/Xcode.app"
if xcodebuild -version >/dev/null 2>&1 && ! xcrun simctl help >/dev/null 2>&1; then
  warn "Xcode's simulator and device components are out of date (the 'CoreSimulator is out of date' lines in build logs)" "sudo xcodebuild -runFirstLaunch   (harmless for this Mac app, but it quiets the log)"
fi
[ -f Vendor/Sparkle/Sparkle.framework/Versions/Current/Sparkle ] && ok "Sparkle.framework in Vendor/Sparkle" || warn "Sparkle.framework is missing" "./prereqs.sh"
git lfs version >/dev/null 2>&1 && ok "git-lfs installed" || warn "git-lfs isn't installed" "brew install git-lfs"
git config --global --get filter.lfs.smudge 2>/dev/null | grep -q -- "--skip" && ok "git skips LFS downloads on checkout" || warn "git still downloads LFS files on checkout (breaks AtollExtensionKit)" "./prereqs.sh"
security find-identity -v -p codesigning 2>/dev/null | grep -q "Apple Development" && ok "Apple Development signing identity found" || warn "No Apple Development certificate" "Xcode ▸ Settings ▸ Accounts ▸ Manage Certificates ▸ + ▸ Apple Development"
command -v npx >/dev/null && ok "Node/npx (for the DMG)" || warn "Node isn't installed" "brew install node"
command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && ok "GitHub CLI signed in" || warn "GitHub CLI missing or signed out" "brew install gh && gh auth login"
case "$PWD" in *" "*) echo "ℹ︎ This folder's path has a space in it. That works, but if odd errors persist try a folder without spaces, such as ~/swiftnote." ;; esac
[ "$PROBLEMS" -eq 0 ] && echo "All good. Run ./all.sh <version>." || echo "Fix the ⚠︎ items above, then run ./all.sh <version>."

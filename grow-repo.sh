#!/bin/bash
# Makes SwiftNote easier to find on GitHub: description, website link, topics, Discussions.
# Usage: ./grow-repo.sh           (needs the GitHub CLI, logged in: gh auth login)
set -euo pipefail
cd "$(dirname "$0")"
command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh"; exit 1; }

REPO="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
OWNER="${REPO%%/*}"
SITE="https://theshadowninjagmd.github.io/SwiftNote/"

echo "▶︎ Updating $REPO"
gh repo edit "$REPO" \
  --description "Free, open-source menu bar notes app for macOS: live Markdown, voice dictation (Apple Speech + whisper.cpp), sticky notes, Apple Intelligence writing help." \
  --homepage "$SITE" \
  --enable-issues --enable-discussions \
  --add-topic macos --add-topic swift --add-topic swiftui --add-topic appkit \
  --add-topic menubar-app --add-topic menu-bar --add-topic notes --add-topic note-taking \
  --add-topic markdown --add-topic sticky-notes --add-topic dictation --add-topic whisper \
  --add-topic whisper-cpp --add-topic apple-intelligence --add-topic homebrew-cask \
  --add-topic productivity --add-topic open-source --add-topic sparkle --add-topic liquid-glass --add-topic widgetkit

if gh repo view "$OWNER/homebrew-swiftnote" >/dev/null 2>&1; then
  echo "▶︎ Updating $OWNER/homebrew-swiftnote"
  gh repo edit "$OWNER/homebrew-swiftnote" \
    --description "Homebrew tap for SwiftNote, a menu bar notes app for Mac. brew install --cask TheShadowNinjaGMD/swiftnote/swiftnote" \
    --homepage "$SITE" \
    --add-topic homebrew --add-topic homebrew-tap --add-topic homebrew-cask --add-topic macos --add-topic swiftnote
fi

cat <<NEXT

✅ Done. Three things only you can do (GitHub has no API for them):
   1. Social preview: repo ▸ Settings ▸ General ▸ Social preview ▸ upload docs/og-image.png
      (this is the card shown when the repo link is shared).
   2. Google: Search Console ▸ add the property $SITE (the verification file is already in docs/),
      then Sitemaps ▸ add sitemap.xml and request indexing for the home page.
   3. Bing: Webmaster Tools ▸ Import from Google Search Console (this also covers DuckDuckGo and Ecosia).
   Then run ./seo-submit.sh to tell IndexNow search engines (Bing, Yandex, Seznam, Naver) about the pages.

Pin SwiftNote on your profile, add a short pinned "Release" note on each version, and share the repo
where Mac users hang out (r/macapps, Hacker News "Show HN", Product Hunt) once. Asking is fine; mass-spamming is not.
NEXT

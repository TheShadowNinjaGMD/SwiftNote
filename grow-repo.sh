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
  --enable-issues --enable-discussions

# GitHub allows at most 20 topics. Setting the whole list (instead of adding to it) can't go over, and drops stale ones.
set_topics() {
  local repo="$1"; shift
  local json; json=$(printf '"%s",' "$@"); json="{\"names\":[${json%,}]}"
  printf '%s' "$json" | gh api -X PUT "repos/$repo/topics" -H "Accept: application/vnd.github+json" --input - >/dev/null
}
set_topics "$REPO" macos swift swiftui appkit menubar-app menu-bar notes note-taking markdown sticky-notes \
  dictation whisper whisper-cpp apple-intelligence homebrew-cask productivity open-source sparkle liquid-glass widgetkit

if gh repo view "$OWNER/homebrew-swiftnote" >/dev/null 2>&1; then
  echo "▶︎ Updating $OWNER/homebrew-swiftnote"
  gh repo edit "$OWNER/homebrew-swiftnote" \
    --description "Homebrew tap for SwiftNote, a menu bar notes app for Mac. brew install --cask TheShadowNinjaGMD/swiftnote/swiftnote" \
    --homepage "$SITE"
  set_topics "$OWNER/homebrew-swiftnote" homebrew homebrew-tap homebrew-cask macos swiftnote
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

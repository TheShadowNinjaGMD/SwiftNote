#!/bin/bash
# Creates your GitHub user site (theshadowninjagmd.github.io) so robots.txt, sitemap.xml and llms.txt
# live at the ROOT of the host, where search engines and AI crawlers actually look for them.
# Search engines ignore a robots.txt that sits under /SwiftNote/, so this matters.
# Usage: ./setup-root-site.sh          (needs gh, logged in)
set -euo pipefail
cd "$(dirname "$0")"
OWNER="$(gh api user --jq .login)"
SITE_REPO="$OWNER/$(echo "$OWNER" | tr '[:upper:]' '[:lower:]').github.io"
if gh repo view "$SITE_REPO" >/dev/null 2>&1; then echo "▶︎ $SITE_REPO already exists, updating it"
else echo "▶︎ Creating $SITE_REPO"; gh repo create "$SITE_REPO" --public --description "My GitHub Pages home" >/dev/null; fi
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
gh repo clone "$SITE_REPO" "$TMP/site" -- -q 2>/dev/null || { git init -q "$TMP/site"; git -C "$TMP/site" remote add origin "https://github.com/$SITE_REPO.git"; }
cp -R root-site/. "$TMP/site/"
cd "$TMP/site"
git checkout -q -B main
git add -A
git commit -q -m "Add root robots.txt, sitemap and llms.txt" || echo "(nothing to change)"
git push -q -u origin main
gh api -X POST "repos/$SITE_REPO/pages" -f 'source[branch]=main' -f 'source[path]=/' >/dev/null 2>&1 || true
echo "✅ https://$(echo "$OWNER" | tr '[:upper:]' '[:lower:]').github.io/ will be live in a minute (check /robots.txt)."

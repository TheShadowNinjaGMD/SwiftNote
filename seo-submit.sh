#!/bin/bash
# Tells IndexNow search engines (Bing, Yandex, Naver, Seznam…) that the SwiftNote site has new pages.
# Run it after the site is deployed (a minute after ./publish-website.sh). Usage: ./seo-submit.sh
# Google doesn't use IndexNow: use Search Console ▸ Sitemaps instead (see ./grow-repo.sh).
set -euo pipefail
cd "$(dirname "$0")"
HOST="theshadowninjagmd.github.io"
BASE="https://$HOST/SwiftNote"
KEYFILE="$(ls docs/ | grep -E '^[0-9a-f]{32}\.txt$' | head -1)"
[ -n "$KEYFILE" ] || { echo "No IndexNow key file in docs/"; exit 1; }
KEY="${KEYFILE%.txt}"

echo "▶︎ Checking the key file is live"
live="$(curl -fsSL "$BASE/$KEYFILE" || true)"
[ "$live" = "$KEY" ] || { echo "✖︎ $BASE/$KEYFILE isn't live yet. Run ./publish-website.sh, wait a minute, and retry."; exit 1; }

echo "▶︎ Submitting"
code="$(curl -s -o /dev/null -w '%{http_code}' -X POST "https://api.indexnow.org/indexnow" \
  -H 'Content-Type: application/json; charset=utf-8' \
  -d "{\"host\":\"$HOST\",\"key\":\"$KEY\",\"keyLocation\":\"$BASE/$KEYFILE\",\"urlList\":[\"$BASE/\",\"$BASE/llms.txt\",\"$BASE/llms-full.txt\"]}")"
case "$code" in
  200|202) echo "✅ Accepted ($code). Pages usually show up within hours to a few days." ;;
  *) echo "✖︎ IndexNow answered $code. Try again later."; exit 1 ;;
esac

#!/bin/bash
# Everything in one go:
#   1 push code → 2 Sparkle key (if needed) → 3 build DMG + ZIP, GitHub release, Homebrew tap, site stamp
#   → 4 publish website → 5 repo description/topics → 6 root site (robots.txt, llms.txt) → 7 widgets (optional) → 8 tell search engines
#
<<<<<<< HEAD
# Usage: ./all.sh <version> [options]        e.g.  ./all.sh 1.4.4
=======
# Usage: ./all.sh <version> [options]        e.g.  ./all.sh 1.6.2
>>>>>>> origin/main
#   --skip-release     code + website only, no build, release or tap
#   --team <TEAM_ID>   sign with this team and generate SwiftNoteWidgets.xcodeproj. Found automatically from your
#                      Apple Development certificate if left out (a free Apple ID's Personal Team works).
#   --cloudkit         also build the iCloud sync variant (needs a PAID Apple Developer Program team)
#   --no-extras        skip steps 5, 6 and 8 (repo settings, root site, IndexNow)
set -euo pipefail
cd "$(dirname "$0")"

VERSION=""; SKIP_RELEASE=0; EXTRAS=1; CLOUDKIT_ARG=""; TEAM="${TEAM_ID:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --skip-release) SKIP_RELEASE=1 ;;
    --no-extras)    EXTRAS=0 ;;
    --cloudkit)     CLOUDKIT_ARG="--cloudkit" ;;
    --team)         shift; TEAM="${1:-}"; [ -n "$TEAM" ] || { echo "--team needs a Team ID"; exit 1; } ;;
    -h|--help)      sed -n 2,11p "$0"; exit 0 ;;
    -*)             echo "Unknown option: $1"; exit 1 ;;
    *)              [ -z "$VERSION" ] && VERSION="$1" || { echo "Unexpected argument: $1"; exit 1; } ;;
  esac
  shift
done
<<<<<<< HEAD
[ -n "$VERSION" ] || { echo "Usage: ./all.sh <version> [--skip-release] [--team <TEAM_ID>] [--cloudkit] [--no-extras]   e.g. ./all.sh 1.4.4"; exit 1; }
=======
[ -n "$VERSION" ] || { echo "Usage: ./all.sh <version> [--skip-release] [--team <TEAM_ID>] [--cloudkit] [--no-extras]   e.g. ./all.sh 1.6.2"; exit 1; }
>>>>>>> origin/main

chmod +x *.sh tools/*.sh 2>/dev/null || true
source ./signing.sh
[ -n "$TEAM" ] && export TEAM_ID="$TEAM"
resolve_team
if [ -n "$TEAM" ]; then export TEAM_ID="$TEAM"; echo "Signing with Apple Development team $TEAM"
else echo "⚠︎ No Apple Development certificate found: the build will be ad hoc signed (see ./build.sh for the fix)."; fi
say() { printf "\n━━━ %s ━━━\n" "$*"; }
# Nice-to-have steps: a failure is reported but doesn't undo the release.
optional() { "$@" || echo "⚠︎ '$*' didn't finish. The release itself is fine; run it again on its own later."; }

# Waits up to ~3 minutes for a URL to answer, so IndexNow isn't told about pages that aren't live yet.
wait_for() {
  for _ in $(seq 1 18); do curl -fsS -o /dev/null "$1" 2>/dev/null && return 0; sleep 10; done
  return 1
}

say "1/8 Push code to GitHub"
COMMIT_MSG="SwiftNote $VERSION" ./publish.sh
git pull --no-rebase --no-edit || true

say "2/8 Sparkle signing key and build tools"
source ./prereqs.sh
ensure_git_lfs
<<<<<<< HEAD
=======
ensure_sparkle
>>>>>>> origin/main
resolve_packages
# setup-sparkle.sh is safe to run every time: it reuses the key already in your Keychain.
./setup-sparkle.sh

if [ "$SKIP_RELEASE" -eq 0 ]; then
  say "3/8 Build DMG + GitHub release $VERSION (also stamps the site and updates the Homebrew tap)"
  ./release.sh "$VERSION"
else
  say "3/8 Skipped (--skip-release)"
fi

say "4/8 Publish website"
./publish-website.sh

if [ "$EXTRAS" -eq 1 ]; then
  say "5/8 GitHub repo description, topics and Discussions"
  optional ./grow-repo.sh
  say "6/8 Root site (robots.txt, sitemap and llms.txt at the host root)"
  optional ./setup-root-site.sh
else
  say "5/8 and 6/8 Skipped (--no-extras)"
fi

if [ -n "$TEAM" ]; then
  say "7/8 Widgets project (team $TEAM)"
  optional ./add-widgets.sh $CLOUDKIT_ARG "$TEAM"
else
  say "7/8 Widgets skipped (no team found; pass --team <TEAM_ID>)"
fi

if [ "$EXTRAS" -eq 1 ]; then
  say "8/8 Tell search engines (IndexNow)"
  KEYFILE="$(ls docs/ | grep -E '^[0-9a-f]{32}\.txt$' | head -1 || true)"
  if [ -n "$KEYFILE" ]; then
    echo "Waiting for the site to go live…"
    if wait_for "https://theshadowninjagmd.github.io/SwiftNote/$KEYFILE"; then optional ./seo-submit.sh
    else echo "⚠︎ The site isn't live yet. Run ./seo-submit.sh in a few minutes."; fi
  else
    echo "No IndexNow key file in docs/, skipping."
  fi
else
  say "8/8 Skipped (--no-extras)"
fi

echo; echo "✅ All done: SwiftNote $VERSION"

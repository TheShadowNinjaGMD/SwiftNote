#!/bin/bash
# Keeps the website's version numbers and dates in step with a release. release.sh runs this for you.
# Usage: ./stamp-site.sh 1.2.3
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${1:?Usage: ./stamp-site.sh <version>}"
TODAY="$(date +%F)"
perl -pi -e "s/Download SwiftNote [0-9]+(?:\.[0-9]+)+/Download SwiftNote $VERSION/; s/\"softwareVersion\": \"[0-9]+(?:\.[0-9]+)+\"/\"softwareVersion\": \"$VERSION\"/" docs/index.html
perl -pi -e "s/Latest version: [0-9]+(?:\.[0-9]+)+/Latest version: $VERSION/" docs/llms.txt
perl -pi -e "s/Version [0-9]+(?:\.[0-9]+)+\. Source:/Version $VERSION. Source:/; s/--version [0-9]+(?:\.[0-9]+)+/--version $VERSION/" docs/llms-full.txt
perl -pi -e "s#<lastmod>[0-9-]+</lastmod>#<lastmod>$TODAY</lastmod>#g" docs/sitemap.xml
perl -pi -e "s#Last update: [0-9/]+#Last update: ${TODAY//-//}#" docs/humans.txt
echo "✓ Website stamped for $VERSION ($TODAY)"

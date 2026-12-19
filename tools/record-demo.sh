#!/bin/bash
# Record a short screen capture of SwiftNote and turn it into docs/demo.gif for the README.
# Usage: tools/record-demo.sh [seconds]   (default 12). Needs ffmpeg:  brew install ffmpeg
# macOS asks once to let Terminal record the screen. Select the area when the crosshair appears.
set -euo pipefail
cd "$(dirname "$0")/.."
SECS="${1:-12}"
command -v ffmpeg >/dev/null || { echo "Install ffmpeg first: brew install ffmpeg"; exit 1; }
MOV="$(mktemp -t swiftnote-demo).mov"
echo "▶︎ Drag to choose the area. Recording starts right after and lasts ${SECS}s."
screencapture -i -V "$SECS" "$MOV"
[ -s "$MOV" ] || { echo "Nothing was recorded."; exit 1; }
mkdir -p docs
ffmpeg -loglevel error -y -i "$MOV" -vf "fps=12,scale=900:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" docs/demo.gif
rm -f "$MOV"
echo "✅ Saved docs/demo.gif ($(du -h docs/demo.gif | cut -f1)). Add it to the README with ![demo](docs/demo.gif)."

#!/bin/bash
# Tests install.sh against a local fake GitHub (no network, nothing installed on your real system).
# Run: ./tools/test-install.sh
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$(mktemp -d)"; PORT="${PORT:-8765}"; PASS=0; FAIL=0
trap 'kill $SRV 2>/dev/null; rm -rf "$ROOT"' EXIT

mkdir -p "$ROOT/srv/dl/v9.9.9" "$ROOT/srv/dl/v9.9.8" "$ROOT/pkg/SwiftNote.app/Contents"
echo "fake app" > "$ROOT/pkg/SwiftNote.app/Contents/Info.txt"
( cd "$ROOT/pkg" && zip -qr "$ROOT/srv/dl/v9.9.9/SwiftNote-9.9.9.zip" SwiftNote.app && cp "$ROOT/srv/dl/v9.9.9/SwiftNote-9.9.9.zip" "$ROOT/srv/dl/v9.9.8/SwiftNote-9.9.8.zip" )
( cd "$ROOT/srv/dl/v9.9.9" && (shasum -a 256 SwiftNote-9.9.9.zip 2>/dev/null || sha256sum SwiftNote-9.9.9.zip) > SwiftNote-9.9.9.zip.sha256 )
echo "0000000000000000000000000000000000000000000000000000000000000000  SwiftNote-9.9.9.zip" > "$ROOT/bad.sha256"

cat > "$ROOT/server.py" <<PY
import http.server, os, sys
os.chdir("$ROOT/srv")
class H(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/latest":
            self.send_response(302); self.send_header("Location", "/tag/v9.9.9"); self.end_headers(); return
        if self.path == "/tag/v9.9.9":
            self.send_response(200); self.end_headers(); return
        if self.path == "/dl/v9.9.9/BAD/SwiftNote-9.9.9.zip.sha256":
            self.send_response(404); self.end_headers(); return
        return super().do_GET()
    def do_HEAD(self):
        return self.do_GET()
    def log_message(self,*a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", $PORT), H).serve_forever()
PY
python3 "$ROOT/server.py" & SRV=$!; sleep 1

export SWIFTNOTE_ALLOW_NON_MAC=1 SWIFTNOTE_DL_BASE="http://127.0.0.1:$PORT/dl" SWIFTNOTE_LATEST_URL="http://127.0.0.1:$PORT/latest"
check() { if eval "$2"; then PASS=$((PASS+1)); echo "  ✓ $1"; else FAIL=$((FAIL+1)); echo "  ✗ $1"; fi; }

echo "latest version, with checksum"
D="$ROOT/d1"; out="$(SWIFTNOTE_DEST="$D" bash install.sh --no-open 2>&1)"; rc=$?
check "exits 0" "[ $rc -eq 0 ]"
check "installs the app" "[ -f '$D/SwiftNote.app/Contents/Info.txt' ]"
check "says checksum verified" "echo \"\$out\" | grep -q 'Checksum verified'"
check "found version 9.9.9" "echo \"\$out\" | grep -q '9.9.9'"

echo "pinned version without a checksum file"
D="$ROOT/d2"; out="$(SWIFTNOTE_DEST="$D" bash install.sh --version 9.9.8 --no-open 2>&1)"; rc=$?
check "still installs" "[ $rc -eq 0 ] && [ -d '$D/SwiftNote.app' ]"
check "warns about the missing checksum" "echo \"\$out\" | grep -q \"doesn't publish a checksum\""

echo "corrupted download is refused"
cp "$ROOT/srv/dl/v9.9.9/SwiftNote-9.9.9.zip" "$ROOT/good.zip"; echo "tampered" >> "$ROOT/srv/dl/v9.9.9/SwiftNote-9.9.9.zip"
D="$ROOT/d3"; out="$(SWIFTNOTE_DEST="$D" bash install.sh --version 9.9.9 --no-open 2>&1)"; rc=$?
check "exits non-zero" "[ $rc -ne 0 ]"
check "installs nothing" "[ ! -d '$D/SwiftNote.app' ]"
check "reports a checksum mismatch" "echo \"\$out\" | grep -q 'Checksum mismatch'"
cp "$ROOT/good.zip" "$ROOT/srv/dl/v9.9.9/SwiftNote-9.9.9.zip"

echo "bad input"
out="$(SWIFTNOTE_DEST="$ROOT/d4" bash install.sh --version 0.0.1 --no-open 2>&1)"; rc=$?
check "unknown version fails cleanly" "[ $rc -ne 0 ] && echo \"\$out\" | grep -q 'Download failed'"
out="$(bash install.sh --bogus 2>&1)"; rc=$?
check "unknown option fails" "[ $rc -ne 0 ] && echo \"\$out\" | grep -q 'Unknown option'"
out="$(env -u SWIFTNOTE_ALLOW_NON_MAC bash install.sh 2>&1)"; rc=$?
[ "$(uname -s)" = "Darwin" ] || check "refuses to run off macOS" "[ $rc -ne 0 ] && echo \"\$out\" | grep -q 'Mac app'"

echo "reinstall over an existing copy, then uninstall"
D="$ROOT/d1"; echo stale > "$D/SwiftNote.app/stale.txt"
SWIFTNOTE_DEST="$D" bash install.sh --no-open >/dev/null 2>&1
check "replaces the old copy" "[ ! -f '$D/SwiftNote.app/stale.txt' ] && [ -f '$D/SwiftNote.app/Contents/Info.txt' ]"
SWIFTNOTE_DEST="$D" bash install.sh --uninstall >/dev/null 2>&1
check "uninstall removes the app" "[ ! -d '$D/SwiftNote.app' ]"

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" -eq 0 ]

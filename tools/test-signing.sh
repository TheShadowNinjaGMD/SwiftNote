#!/bin/bash
# Checks signing.sh's Team ID lookup with a fake keychain (a self-signed certificate and a fake `security`). Runs anywhere with openssl.
set -u
cd "$(dirname "$0")/.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; mkdir "$T/bin"
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$T/k.pem" -out "$T/c.pem" -days 2 \
  -subj "/UID=ABCDE12345/CN=Apple Development: Test (ZZZZZ99999)/OU=7F8Q55XXPP/O=Test/C=AU" 2>/dev/null
printf '#!/bin/sh\ncat "%s"\n' "$T/c.pem" > "$T/bin/security"; chmod +x "$T/bin/security"
source ./signing.sh
fails=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2' want '$3'"; fails=$((fails+1)); fi; }

( unset TEAM_ID SWIFTNOTE_TEAM_ID; cd "$T"; PATH="$T/bin:$PATH" bash -c "source '$OLDPWD/signing.sh'; resolve_team; echo \$TEAM" ) > "$T/out1"
check "reads the OU from the certificate, not the id in brackets" "$(cat "$T/out1")" "7F8Q55XXPP"
( cd "$T"; TEAM_ID=AAAAAAAAAA PATH="$T/bin:$PATH" bash -c "source '$OLDPWD/signing.sh'; resolve_team; echo \$TEAM" ) > "$T/out2"
check "TEAM_ID wins over the keychain" "$(cat "$T/out2")" "AAAAAAAAAA"
( cd "$T"; echo BBBBBBBBBB > .team-id; unset TEAM_ID; PATH="$T/bin:$PATH" bash -c "source '$OLDPWD/signing.sh'; resolve_team; echo \$TEAM" ) > "$T/out3"
check ".team-id wins over the keychain" "$(cat "$T/out3")" "BBBBBBBBBB"
printf '#!/bin/sh\nexit 44\n' > "$T/bin/security"
( cd "$T"; rm -f .team-id; unset TEAM_ID SWIFTNOTE_TEAM_ID; PATH="$T/bin:$PATH" bash -c "set -euo pipefail; source '$OLDPWD/signing.sh'; resolve_team; echo \"[\$TEAM]\"" ) > "$T/out4" 2>&1
check "no certificate gives an empty team and doesn't abort a set -e script" "$(cat "$T/out4")" "[]"
exit $fails

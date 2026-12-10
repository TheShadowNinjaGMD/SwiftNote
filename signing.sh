# Sourced by build.sh, add-widgets.sh and all.sh. Works out which Apple Development team to sign with.
# Order: $TEAM_ID, $SWIFTNOTE_TEAM_ID, a .team-id file, then the Team ID found on an "Apple Development" certificate in your keychain.
# Sets TEAM (empty when nothing was found). A free Apple ID's "Personal Team" works.
resolve_team() {
  TEAM="${TEAM_ID:-${SWIFTNOTE_TEAM_ID:-}}"
  if [ -z "$TEAM" ] && [ -f .team-id ]; then TEAM="$(tr -d '[:space:]' < .team-id)"; fi
  if [ -z "$TEAM" ] && command -v security >/dev/null 2>&1; then
    # The Team ID is the certificate's OU. (The number in brackets in the certificate's name is a different ID.)
    TEAM="$(security find-certificate -a -c "Apple Development" -p 2>/dev/null \
      | openssl x509 -noout -subject 2>/dev/null \
      | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1)" || true
  fi
  return 0
}

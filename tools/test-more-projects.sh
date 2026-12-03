#!/bin/bash
# Tests tools/more-projects.py against a fake `gh` (nothing touches GitHub). Run: ./tools/test-more-projects.sh
set -uo pipefail
cd "$(dirname "$0")/.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; PASS=0; FAIL=0
mkdir -p "$T/bin"
cat > "$T/bin/gh" <<'PY'
#!/usr/bin/env python3
import sys, json, base64, os
a = sys.argv[1:]; T = os.environ["FAKE_DIR"]
def readme(text, sha): print(json.dumps({"content": base64.b64encode(text.encode()).decode(), "path": "README.md", "sha": sha}))
if a[:2] == ["api", "user"]: print("octo")
elif a[:2] == ["repo", "list"]:
    print(json.dumps([
      {"name":"SwiftNote","description":"Menu bar notes for Mac.","url":"https://github.com/octo/SwiftNote","stargazerCount":2,"homepageUrl":""},
      {"name":"HackerLang","description":"A scripting language","url":"https://github.com/octo/HackerLang","stargazerCount":9,"homepageUrl":""},
      {"name":"NoReadme","description":"","url":"https://github.com/octo/NoReadme","stargazerCount":0,"homepageUrl":""},
      {"name":"octo","description":"profile","url":"https://github.com/octo/octo","stargazerCount":0,"homepageUrl":""},
      {"name":"homebrew-swiftnote","description":"tap","url":"https://github.com/octo/homebrew-swiftnote","stargazerCount":0,"homepageUrl":""},
      {"name":"octo.github.io","description":"site","url":"https://github.com/octo/octo.github.io","stargazerCount":0,"homepageUrl":""}]))
elif a[0] == "api" and a[1].endswith("/readme"):
    n = a[1].split("/")[2]
    if n == "NoReadme": sys.stderr.write("404"); sys.exit(1)
    if n == "HackerLang": readme("# HackerLang\nText\n\n<!-- more-projects:start -->\nOLD\n<!-- more-projects:end -->\n\nTail\n", "sha-h")
    else: readme("# SwiftNote\nHello\n", "sha-s")
elif a[:3] == ["api", "-X", "PUT"]:
    open(os.path.join(T, a[3].split("/")[2] + ".put"), "w").write(" ".join(a[4:]) + "\n")
else: sys.stderr.write("unexpected: %s" % a); sys.exit(2)
PY
chmod +x "$T/bin/gh"; export PATH="$T/bin:$PATH" FAKE_DIR="$T"
check() { if eval "$2"; then PASS=$((PASS+1)); echo "  ✓ $1"; else FAIL=$((FAIL+1)); echo "  ✗ $1"; fi; }

out="$(python3 tools/more-projects.py 2>&1)"
check "dry run finds 3 projects, skipping profile, tap and site repos" "echo \"\$out\" | grep -q '3 projects found'"
check "dry run writes nothing" "[ -z \"\$(ls $T/*.put 2>/dev/null)\" ]"
check "reports a repo without a README as skipped" "echo \"\$out\" | grep -q 'NoReadme: no README'"
out="$(python3 tools/more-projects.py --apply 2>&1)"
check "apply updates SwiftNote and HackerLang" "[ -f $T/SwiftNote.put ] && [ -f $T/HackerLang.put ]"
SN="$(grep -o 'content=[^ ]*' $T/SwiftNote.put | cut -d= -f2- | base64 -d)"; HL="$(grep -o 'content=[^ ]*' $T/HackerLang.put | cut -d= -f2- | base64 -d)"
check "SwiftNote's README lists HackerLang but not itself" "echo \"\$SN\" | grep -q '\\[HackerLang\\]' && ! echo \"\$SN\" | grep -q '\\*\\*\\[SwiftNote\\]'"
check "HackerLang's README lists SwiftNote first" "echo \"\$HL\" | grep -A3 'other projects' | grep -q 'SwiftNote'"
check "the old section is replaced, not duplicated" "[ \$(echo \"\$HL\" | grep -c 'more-projects:start') -eq 1 ] && ! echo \"\$HL\" | grep -q OLD && echo \"\$HL\" | grep -q Tail"
check "the commit carries the file sha" "grep -q 'sha=sha-s' $T/SwiftNote.put"
echo "$SN" > "$T/sn.md"
out="$(python3 tools/more-projects.py --only HackerLang 2>&1)"
check "--only limits the targets" "echo \"\$out\" | grep -q '1 README'"
echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" -eq 0 ]

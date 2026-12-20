#!/usr/bin/env python3
"""Sanity checks for the hand-edited Xcode project, since it can't be opened in Xcode here.
Run: python3 tools/check-project.py"""
import re, sys, os
root = os.path.join(os.path.dirname(__file__), "..")
s = open(os.path.join(root, "SwiftNote.xcodeproj/project.pbxproj")).read()
bad = []
if s.count("{") != s.count("}") or s.count("(") != s.count(")"): bad.append("unbalanced braces or parentheses")
ids = re.findall(r"^\t\t([0-9A-F]{24})(?: /\*.*?\*/)? = ", s, re.M)
if len(ids) != len(set(ids)): bad.append("duplicate object ids")
# every id used anywhere is defined
defined = set(ids)
used = set(re.findall(r"\b([0-9A-F]{24})\b", s))
if used - defined: bad.append(f"ids used but never defined: {sorted(used - defined)[:5]}")
# every Swift file on disk is in the project, and every Swift file in the project exists
disk = {f for f in os.listdir(os.path.join(root, "SwiftNote")) if f.endswith(".swift")}
proj = set(re.findall(r"path = ([A-Za-z0-9_]+\.swift);", s))
if disk - proj: bad.append(f"Swift files missing from the project: {sorted(disk - proj)}")
if proj - disk: bad.append(f"project lists files that don't exist: {sorted(proj - disk)}")
# Sparkle is vendored, not a package
if "sparkle-project/Sparkle" in s: bad.append("Sparkle is still a Swift package reference")
for needle in ("Sparkle.framework in Frameworks", "Sparkle.framework in Embed Frameworks", "Vendor/Sparkle"):
    if needle not in s: bad.append(f"missing: {needle}")
# the Atoll pin
if "23d843ef1b715bb0c2b6debca8399ab9cee306d3" not in s: bad.append("Atoll isn't pinned to the working commit")
print("\n".join("✖︎ " + b for b in bad) if bad else f"project ok ({len(proj)} Swift files)")
sys.exit(1 if bad else 0)

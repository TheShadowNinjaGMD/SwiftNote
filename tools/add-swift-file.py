#!/usr/bin/env python3
"""Registers new Swift files in SwiftNote.xcodeproj (this project's file list is edited by hand).
Usage: python3 tools/add-swift-file.py SwiftNote/MyNewFile.swift [more files…]
Run from the repo root. Adds the build file, file reference, group entry and Sources entry. Safe to re-run."""
import re, sys, pathlib

PBX = pathlib.Path("SwiftNote.xcodeproj/project.pbxproj")
ANCHOR = "Updates.swift"

def main(files):
    s = PBX.read_text()
    ids = re.findall(r"^\t\t([0-9A-F]{24}) /\*", s, re.M)
    used = {int(i[2:], 16) for i in ids if i[:2] in ("B1", "B2")}
    nxt = max(used) + 1
    anchor_file = re.search(r"^\t\t(B1[0-9A-F]{22}) /\* %s \*/ = \{isa = PBXFileReference" % re.escape(ANCHOR), s, re.M)
    anchor_build = re.search(r"^\t\t(B2[0-9A-F]{22}) /\* %s in Sources \*/ = \{isa = PBXBuildFile" % re.escape(ANCHOR), s, re.M)
    if not (anchor_file and anchor_build):
        sys.exit(f"Couldn't find {ANCHOR} in the project to copy from.")
    for f in files:
        path = pathlib.Path(f)
        if not path.exists(): sys.exit(f"{f} doesn't exist")
        name = path.name
        if re.search(r"/\* %s \*/ = \{isa = PBXFileReference" % re.escape(name), s):
            print(f"= {name} is already in the project"); continue
        fid, bid = "B1%022X" % nxt, "B2%022X" % nxt; nxt += 1
        edits = [
            (f"\t\t{anchor_build.group(1)} /* {ANCHOR} in Sources */ = {{isa = PBXBuildFile; fileRef = {anchor_file.group(1)} /* {ANCHOR} */; }};\n",
             f"\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {name} */; }};\n"),
            (f"\t\t{anchor_file.group(1)} /* {ANCHOR} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {ANCHOR}; sourceTree = \"<group>\"; }};\n",
             f"\t\t{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = \"<group>\"; }};\n"),
            (f"\t\t\t\t{anchor_file.group(1)} /* {ANCHOR} */,\n", f"\t\t\t\t{fid} /* {name} */,\n"),
            (f"\t\t\t\t{anchor_build.group(1)} /* {ANCHOR} in Sources */,\n", f"\t\t\t\t{bid} /* {name} in Sources */,\n"),
        ]
        for anchor, new in edits:
            if s.count(anchor) != 1: sys.exit(f"Couldn't place {name}: expected one match for {anchor.strip()[:60]}")
            s = s.replace(anchor, anchor + new)
        print(f"+ added {name}")
    PBX.write_text(s)

if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit(__doc__)
    main(sys.argv[1:])

#!/usr/bin/env python3
"""Registers a folder of resources (copied as-is into the app's Resources) in SwiftNote.xcodeproj.
Usage: python3 tools/add-resource-folder.py SwiftNote/Web
Run from the repo root. Adds a folder reference, a group entry and a Resources build entry. Safe to re-run."""
import re, sys, pathlib

PBX = pathlib.Path("SwiftNote.xcodeproj/project.pbxproj")
ANCHOR_REF = "A1B2C3D4E5F600000000000C /* Assets.xcassets */"

def main(folder):
    path = pathlib.Path(folder)
    if not path.is_dir(): sys.exit(f"{folder} isn't a folder")
    name = path.name
    s = PBX.read_text()
    if re.search(r"/\* %s \*/ = \{isa = PBXFileReference; lastKnownFileType = folder;" % re.escape(name), s):
        print(f"= {name} is already in the project"); return
    ids = re.findall(r"^\t\t([0-9A-F]{24}) /\*", s, re.M)
    used = {int(i[2:], 16) for i in ids if i[:2] in ("B1", "B2")}
    nxt = max(used) + 1
    fid, bid = "B1%022X" % nxt, "B2%022X" % nxt
    edits = [
        (f"\t\tA1B2C3D4E5F600000000000F /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = A1B2C3D4E5F600000000000C /* Assets.xcassets */; }};\n",
         f"\t\t{bid} /* {name} in Resources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {name} */; }};\n"),
        (f"\t\tA1B2C3D4E5F600000000000C /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; }};\n",
         f"\t\t{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = {name}; sourceTree = \"<group>\"; }};\n"),
        (f"\t\t\t\t{ANCHOR_REF},\n", f"\t\t\t\t{fid} /* {name} */,\n"),
        ("\t\t\t\tA1B2C3D4E5F600000000000F /* Assets.xcassets in Resources */,\n", f"\t\t\t\t{bid} /* {name} in Resources */,\n"),
    ]
    for anchor, new in edits:
        if s.count(anchor) != 1: sys.exit(f"Expected one match for {anchor.strip()[:70]}")
        s = s.replace(anchor, anchor + new)
    PBX.write_text(s)
    print(f"+ added {name} as a folder resource")

if __name__ == "__main__":
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(sys.argv[1])

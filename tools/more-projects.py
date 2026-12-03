#!/usr/bin/env python3
"""Adds (or refreshes) a "Check out my other projects" section at the end of the README of each of your repos,
listing your other public projects. SwiftNote is always listed first. Dry run by default.

  python3 tools/more-projects.py                 show what would change
  python3 tools/more-projects.py --apply         commit the change to each repo's default branch
  python3 tools/more-projects.py --only A,B      only touch repos A and B
  python3 tools/more-projects.py --exclude X,Y   leave these repos out (as targets and in the list)

Needs the GitHub CLI, logged in (gh auth login). The section sits between <!-- more-projects:start --> and
<!-- more-projects:end --> markers, so re-running replaces it instead of adding a second copy."""
import argparse, base64, json, subprocess, sys

START, END = "<!-- more-projects:start -->", "<!-- more-projects:end -->"
FEATURED = "SwiftNote"

def gh(*args, input_text=None):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, input=input_text)
    if r.returncode != 0: raise RuntimeError(r.stderr.strip() or f"gh {' '.join(args)} failed")
    return r.stdout

def block(owner, repos, current):
    lines = [START, "## 🧰 Check out my other projects", ""]
    others = [r for r in repos if r["name"] != current]
    others.sort(key=lambda r: (r["name"].lower() != FEATURED.lower(), -r.get("stargazerCount", 0), r["name"].lower()))
    for r in others:
        desc = (r.get("description") or "").strip().rstrip(".")
        link = r.get("homepageUrl") or r["url"]
        lines.append(f"- **[{r['name']}]({r['url']})**" + (f": {desc}." if desc else ""))
    lines += ["", f"More at [github.com/{owner}](https://github.com/{owner}). If something here helps you, a ⭐ on the repo means a lot.", END]
    return "\n".join(lines)

def update(text, new_block):
    if START in text and END in text:
        a, b = text.index(START), text.index(END) + len(END)
        return text[:a] + new_block + text[b:]
    return text.rstrip("\n") + "\n\n---\n\n" + new_block + "\n"

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--owner"); ap.add_argument("--apply", action="store_true")
    ap.add_argument("--only", default=""); ap.add_argument("--exclude", default="")
    a = ap.parse_args()
    owner = a.owner or gh("api", "user", "--jq", ".login").strip()
    only = {x.strip().lower() for x in a.only.split(",") if x.strip()}
    skip = {x.strip().lower() for x in a.exclude.split(",") if x.strip()}
    repos = json.loads(gh("repo", "list", owner, "--public", "--source", "--no-archived", "--limit", "100",
                          "--json", "name,description,url,stargazerCount,homepageUrl"))
    # Not projects: the profile repo, the user site, and Homebrew taps.
    def is_project(r):
        n = r["name"].lower()
        return n != owner.lower() and not n.endswith(".github.io") and not n.startswith("homebrew-") and n not in skip
    projects = [r for r in repos if is_project(r)]
    targets = [r for r in projects if not only or r["name"].lower() in only]
    print(f"{len(projects)} projects found, {len(targets)} README(s) to update" + ("" if a.apply else " (dry run: add --apply to commit)"))
    changed = 0
    for r in targets:
        name = r["name"]
        try:
            readme = json.loads(gh("api", f"repos/{owner}/{name}/readme"))
        except RuntimeError:
            print(f"  - {name}: no README, skipped"); continue
        old = base64.b64decode(readme["content"]).decode("utf-8")
        new = update(old, block(owner, projects, name))
        if new == old:
            print(f"  = {name}: already up to date"); continue
        changed += 1
        verb = "update" if START in old else "add section to"
        print(f"  + {name}: would {verb} {readme['path']}" if not a.apply else f"  + {name}: {verb} {readme['path']}")
        if a.apply:
            gh("api", "-X", "PUT", f"repos/{owner}/{name}/contents/{readme['path']}",
               "-f", "message=Add links to my other projects",
               "-f", "content=" + base64.b64encode(new.encode("utf-8")).decode("ascii"),
               "-f", "sha=" + readme["sha"])
    print(f"done: {changed} changed")

if __name__ == "__main__":
    try: main()
    except RuntimeError as e: sys.exit(f"✖︎ {e}")

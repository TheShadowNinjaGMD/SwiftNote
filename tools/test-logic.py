#!/usr/bin/env python3
"""Mirrors the pure logic in TranscriptFormatter.swift, DateSniffer.swift and CalendarPicker.swift
(same patterns, same rules) and checks it against examples. It cannot compile the Swift, so a
change to one of those files should be reflected here. Run: python3 tools/test-logic.py"""
import re, calendar, datetime, sys

I = re.I
def fmt_basic(t):
    t = re.sub(r"(\S)\s*\bat sign\b\s*(\S)", r"\1@\2", t, flags=I)
    t = re.sub(r"(?<=[A-Za-z0-9]) dot (com|org|net|io|dev|app|edu|gov)\b", r".\1", t, flags=I)
    t = re.sub(r"(\d+(?:\.\d+)?)\s*(?:percent|per cent)\b", r"\1%", t, flags=I)
    t = re.sub(r"(\d+(?:\.\d+)?)\s+dollars?\b", r"$\1", t, flags=I)
    t = re.sub(r"\b(\d{1,2})(?::(\d{2}))?\s*([ap])\.?\s?m\b",
               lambda m: f"{m[1]}{':'+m[2] if m[2] else ''} {m[3].upper()}M", t, flags=I)
    return t

NUM = {"one":1,"two":2,"three":3,"four":4,"five":5,"six":6,"seven":7,"eight":8,"nine":9,"ten":10}
def lists(t):
    pat = re.compile(r"(^|[.!?:]\s+|\n)(?:number|item)\s+(one|two|three|four|five|six|seven|eight|nine|ten|\d{1,2})\b[,.:]?\s*", I)
    ms = list(pat.finditer(t))
    if len(ms) < 2: return t
    for m in reversed(ms):
        lead = m[1].strip(" \t")
        tok = m[2].lower(); n = NUM.get(tok) or int(tok)
        nl = "" if (lead == "" and m.start() == 0) else ("" if lead.endswith("\n") else "\n")
        t = t[:m.start()] + lead + nl + f"{n}. " + t[m.end():]
    return re.sub(r"(^|\n)(\d{1,2}\. )([a-z])", lambda m: m[1]+m[2]+m[3].upper(), t)

def paras(t, per=4, minimum=7):
    if "\n" in t: return t
    gaps = list(re.finditer(r"(?<=[.!?])\s+(?=[A-Z])", t))
    if len(gaps) + 1 < minimum: return t
    for i, g in reversed(list(enumerate(gaps))):
        if (i + 1) % per == 0: t = t[:g.start()] + "\n\n" + t[g.end():]
    return t

def words(t): return [w for w in re.split(r"[^\w'’]+", t.lower()) if w]
def keeps(a, b):
    A, B = words(a), words(b)
    if not A or not B: return False
    r = len(B) / len(A)
    if not .9 <= r <= 1.1: return False
    rem = {}
    for w in A: rem[w] = rem.get(w, 0) + 1
    sh = 0
    for w in B:
        if rem.get(w, 0) > 0: rem[w] -= 1; sh += 1
    return sh / len(A) >= .92

def mentions_time(w):
    l = w.lower()
    return any(re.search(p, l) for p in [r"\d{1,2}:\d{2}", r"\b\d{1,2}\s?(?:a|p)\.?m\b",
        r"\b(?:noon|midnight|o'clock|oclock|morning|afternoon|evening|tonight)\b", r"\bat\s+\d{1,2}\b"])

def cells(y, m, first_weekday_sun=True):
    cal = calendar.Calendar(firstweekday=6 if first_weekday_sun else 0)
    return [d for d in cal.itermonthdays(y, m)]  # 0 = blank (also trailing)

fails = 0
def eq(name, got, want):
    global fails
    ok = got == want
    fails += not ok
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"\n   got  {got!r}\n   want {want!r}"))

eq("percent", fmt_basic("it grew 25 percent"), "it grew 25%")
eq("percent decimal", fmt_basic("7.5 per cent"), "7.5%")
eq("dollars", fmt_basic("that costs 40 dollars"), "that costs $40")
eq("pm", fmt_basic("meet at 3 pm"), "meet at 3 PM")
eq("p.m. with minutes", fmt_basic("meet at 3:30 p.m."), "meet at 3:30 PM.")
eq("am no space", fmt_basic("up at 6am"), "up at 6 AM")
eq("dot com", fmt_basic("see swiftnote dot io"), "see swiftnote.io")
eq("at sign", fmt_basic("sam at sign example.com"), "sam@example.com")
eq("no false 'am'", fmt_basic("I am here at 9 amazing"), "I am here at 9 amazing")
eq("list of two", lists("Shopping list: Number one milk. Number two eggs."), "Shopping list:\n1. Milk.\n2. Eggs.")
eq("list from start", lists("Number one call Sam. Number two book flights."), "1. Call Sam.\n2. Book flights.")
eq("single marker untouched", lists("That is number one on my list."), "That is number one on my list.")
s = " ".join(f"Sentence {w} here." for w in "Alpha Bravo Charlie Delta Echo Foxtrot Golf Hotel".split())
p = paras(s)
eq("paragraph break count", p.count("\n\n"), 1)
eq("short text no paragraphs", paras("One. Two. Three."), "One. Two. Three.")
eq("existing newline untouched", paras(s.replace("Golf", "\nGolf")), s.replace("Golf", "\nGolf"))
a = "so i think we should meet on friday and talk about the budget and the plan for next month okay"
eq("ai keeps words", keeps(a, "So I think we should meet on Friday and talk about the budget, and the plan for next month. Okay."), True)
eq("ai rejects reword", keeps(a, "We should meet Friday to discuss budget and planning."), False)
eq("ai rejects answer", keeps(a, "Sure! I can help with that. Friday works well for a budget meeting next month."), False)
for t, want in [("Friday at 1pm", True), ("15:30", True), ("tomorrow", False), ("next Tuesday", False), ("noon", True), ("Dec 5 at 9", True)]:
    eq(f"mentions_time {t!r}", mentions_time(t), want)
# December 2026: the 1st is a Tuesday. Sunday-first grid has 2 blanks, Monday-first has 1.
c = cells(2026, 12); lead = 0
while c[lead] == 0: lead += 1
eq("Dec 2026 blanks (Sun first)", lead, 2)
cm = [d for d in calendar.Calendar(firstweekday=0).itermonthdays(2026, 12)]; lead = 0
while cm[lead] == 0: lead += 1
eq("Dec 2026 blanks (Mon first)", lead, 1)
eq("Feb 2028 has 29 days", max(calendar.Calendar().itermonthdays(2028, 2)), 29)

# --- Markdown notes (mirror of MarkdownPortability.swift) ---
def yv(v):
    return v if re.fullmatch(r"[A-Za-z0-9 _.()+-]+", v) else '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
def md_render(title, text, tags, pinned):
    h = f"---\ntitle: {yv(title)}\n"
    if tags: h += "tags: [" + ", ".join(yv(t) for t in tags) + "]\n"
    if pinned: h += "pinned: true\n"
    return h + "---\n\n" + text + ("" if text.endswith("\n") else "\n")
def unq(v):
    if len(v) >= 2 and v[0] in "\"'" and v[-1] == v[0]:
        return v[1:-1].replace('\\"', '"').replace("\\\\", "\\")
    return v
def cl(t):
    t = unq(t.strip())
    return t[1:] if t.startswith("#") else t
def tag_line(l):
    parts = l.split(" ")
    parts = [x for x in parts if x]
    return bool(parts) and all(x.startswith("#") and len(x) > 1 and not x.startswith("##") and "#" not in x[1:] for x in parts)
def md_parse(fname, c):
    body = c.replace("\r\n", "\n"); title = None; tags = []; pinned = False
    if body.startswith("---\n") and "\n---" in body[3:]:
        i = body.index("\n---", 3); block = body[4:i]; rest = body[i + 4:]
        rest = rest[rest.index("\n") + 1:] if "\n" in rest else ""
        body = rest; in_list = False
        for raw in block.split("\n"):
            line = raw.strip()
            if in_list and line.startswith("- "): tags.append(cl(line[2:])); continue
            in_list = False
            if ":" not in line: continue
            k, v = line.split(":", 1); k = k.lower(); v = v.strip()
            if k == "title": title = unq(v)
            elif k == "pinned": pinned = v.lower() == "true"
            elif k in ("tags", "tag"):
                if not v: in_list = True
                elif v.startswith("["): tags += [cl(x) for x in v.strip("[] ").split(",")]
                else: tags += [cl(x) for x in re.split(r"[, ]", v)]
    body = body.strip("\n")
    if title is None and body.startswith("# "):
        first = body.split("\n")[0]; title = first[2:].strip(); body = body[len(first):].strip("\n")
    first = body.split("\n")[0]
    if tag_line(first):
        tags += [cl(x) for x in first.split(" ") if x]; body = body[len(first):].strip("\n")
    seen = set(); ut = []
    for t in tags:
        if t and t.lower() not in seen: seen.add(t.lower()); ut.append(t)
    stem = fname.rsplit(".", 1)[0]
    ft = (title if title else stem).strip()
    return (ft or "Untitled", body, ut, pinned)
def md_file(t):
    n = re.sub(r'[/\\:?*"<>|\x00-\x1f]', "-", t).strip(" .")
    n = n[:80].strip() if len(n) > 80 else n
    return n or "Untitled"
def md_unique(base, taken):
    u = {x.lower() for x in taken}
    if base.lower() not in u: return base
    n = 2
    while f"{base} {n}".lower() in u: n += 1
    return f"{base} {n}"

r = md_render("Trip: Perth", "Pack\n- hat", ["travel", "to do"], True)
eq("render front matter", r, '---\ntitle: "Trip: Perth"\ntags: [travel, to do]\npinned: true\n---\n\nPack\n- hat\n')
eq("round trip", md_parse("x.md", r), ("Trip: Perth", "Pack\n- hat", ["travel", "to do"], True))
eq("heading becomes title", md_parse("a.md", "# Ideas\n\nfirst"), ("Ideas", "first", [], False))
eq("filename title", md_parse("Groceries.md", "milk\neggs"), ("Groceries", "milk\neggs", [], False))
eq("own export tag line", md_parse("a.md", "# Plan\n\n#work #q4\n\nbody"), ("Plan", "body", ["work", "q4"], False))
eq("yaml tag list", md_parse("a.md", "---\ntags:\n  - one\n  - two\n---\ntext"), ("a", "text", ["one", "two"], False))
eq("crlf", md_parse("a.md", "---\r\ntitle: Hi\r\n---\r\nbody"), ("Hi", "body", [], False))
eq("heading not a tag line", md_parse("a.md", "## Sub\ntext")[2], [])
eq("dedupe tags", md_parse("a.md", "---\ntags: [A, a]\n---\nx")[2], ["A"])
eq("safe file name", md_file('a/b: c?'), "a-b- c-")
eq("empty file name", md_file("  ..  "), "Untitled")
eq("unique name", md_unique("Note", {"note", "Note 2"}), "Note 3")
eq("unique free", md_unique("Plan", {"Note"}), "Plan")

# --- Folder sync planner (mirror of FolderSyncPlanner in FolderSync.swift) ---
TOL = 1.0
def plan(local, files, known):
    out = {}
    for i in set(local) | set(files):
        l, f, k = local.get(i), files.get(i), known.get(i)
        if l is not None and f is not None:
            out[i] = "pull" if f - l > TOL else ("write" if l - f > TOL else "nothing")
        elif l is not None and k is not None:
            out[i] = "deleteLocal" if l - k <= TOL else "write"
        elif l is not None:
            out[i] = "write"
        elif f is not None and k is not None:
            out[i] = "deleteFile" if f - k <= TOL else "addLocal"
        elif f is not None:
            out[i] = "addLocal"
    return out
def mass(d, t): return d >= 3 and d * 2 > t
eq("both same time", plan({"a": 100}, {"a": 100.4}, {"a": 100})["a"], "nothing")
eq("file newer pulls", plan({"a": 100}, {"a": 160}, {"a": 100})["a"], "pull")
eq("app newer writes", plan({"a": 200}, {"a": 100}, {"a": 100})["a"], "write")
eq("new local writes", plan({"a": 100}, {}, {})["a"], "write")
eq("new file added", plan({}, {"a": 100}, {})["a"], "addLocal")
eq("file removed, app unchanged -> delete note", plan({"a": 100}, {}, {"a": 100})["a"], "deleteLocal")
eq("file removed but note edited -> rewrite file", plan({"a": 300}, {}, {"a": 100})["a"], "write")
eq("note removed, file unchanged -> delete file", plan({}, {"a": 100}, {"a": 100})["a"], "deleteFile")
eq("note removed but file edited -> keep it", plan({}, {"a": 300}, {"a": 100})["a"], "addLocal")
eq("gone from both: nothing", plan({}, {}, {"a": 100}), {})
eq("mass delete guard trips", mass(5, 8), True)
eq("small delete ok", mass(2, 3), False)
eq("half is ok", mass(3, 6), False)
# ping-pong check: after Mac B pulls A's edit, B's state matches the file, so neither side acts again
a_file = 500.0
b_local_after_pull = a_file; b_known_after_pull = a_file
eq("no ping-pong after pull", plan({"a": b_local_after_pull}, {"a": a_file}, {"a": b_known_after_pull})["a"], "nothing")
# front matter with id, color, modified
m = md_render("Plan", "body", ["x"], False)
eq("meta absent by default", "id:" in m, False)

# --- Two Macs sharing one folder: do they settle, and does it keep edits and deletes? ---
class Mac:
    def __init__(self): self.notes = {}; self.known = {}
    def edit(self, i, t, text): self.notes[i] = (t, text)
    def delete(self, i): self.notes.pop(i, None)
    def sync(self, folder):
        local = {i: v[0] for i, v in self.notes.items()}
        files = {i: v[0] for i, v in folder.items()}
        for i, a in plan(local, files, self.known).items():
            if a in ("pull", "addLocal"): self.notes[i] = folder[i]
            elif a == "write": folder[i] = self.notes[i]
            elif a == "deleteFile": folder.pop(i)
            elif a == "deleteLocal": self.notes.pop(i)
        self.known = {i: v[0] for i, v in self.notes.items()}
def settle(macs, folder):
    for _ in range(3):
        for m in macs: m.sync(folder)
A, B, F = Mac(), Mac(), {}
A.edit("n1", 100.0, "hello"); settle([A, B], F)
eq("note reaches second Mac", B.notes.get("n1"), (100.0, "hello"))
B.edit("n1", 200.0, "hello from B"); settle([A, B], F)
eq("edit on B reaches A", A.notes["n1"], (200.0, "hello from B"))
A.edit("n1", 150.0, "older edit on A"); settle([A, B], F)
eq("older edit loses", B.notes["n1"], (200.0, "hello from B"))
A.delete("n1"); settle([A, B], F)
eq("delete on A removes it from B", ("n1" in B.notes, "n1" in F), (False, False))
A.edit("n2", 300.0, "x"); settle([A, B], F); B.edit("n2", 400.0, "y"); A.delete("n2"); settle([A, B], F)
eq("edit beats a delete that came earlier", (A.notes.get("n2"), B.notes.get("n2")), ((400.0, "y"), (400.0, "y")))

# --- Which name macOS uses for the Accessibility permission (mirror of PrivacyPane.current) ---
def pane(major, minor):
    if major < 27: return "accessibility"
    if major > 27 or minor >= 3: return "protectionOverride"
    return "deviceControl"
eq("macOS 14", pane(14, 0), "accessibility")
eq("macOS 26.5", pane(26, 5), "accessibility")
eq("macOS 27.0", pane(27, 0), "deviceControl")
eq("macOS 27.2", pane(27, 2), "deviceControl")
eq("macOS 27.3", pane(27, 3), "protectionOverride")
eq("macOS 27.4", pane(27, 4), "protectionOverride")
eq("macOS 28.0", pane(28, 0), "protectionOverride")
sys.exit(1 if fails else 0)

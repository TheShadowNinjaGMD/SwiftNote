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
<<<<<<< HEAD
def plan(local, files, known):
=======
def plan(local, files, known, unread=False):
>>>>>>> origin/main
    out = {}
    for i in set(local) | set(files):
        l, f, k = local.get(i), files.get(i), known.get(i)
        if l is not None and f is not None:
            out[i] = "pull" if f - l > TOL else ("write" if l - f > TOL else "nothing")
        elif l is not None and k is not None:
<<<<<<< HEAD
            out[i] = "deleteLocal" if l - k <= TOL else "write"
=======
            if unread: out[i] = "nothing"
            else: out[i] = "deleteLocal" if l - k <= TOL else "write"
>>>>>>> origin/main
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

<<<<<<< HEAD
=======
# --- Folder sync: files that can't be read yet must not look like deletions (mirror of FolderSyncPlanner) ---
def settled(modified, size, now): return size > 0 and now - modified >= 2
eq("empty file is not settled", settled(100, 0, 200), False)
eq("file written a second ago is not settled", settled(100, 10, 101), False)
eq("older file is settled", settled(100, 10, 103), True)
eq("unread file: note not deleted", plan({"a": 100}, {}, {"a": 100}, unread=True)["a"], "nothing")
eq("unread file: edited note not rewritten as a duplicate", plan({"a": 150}, {}, {"a": 100}, unread=True)["a"], "nothing")
eq("without unread files it is deleted", plan({"a": 100}, {}, {"a": 100})["a"], "deleteLocal")
eq("unread flag doesn't block new notes", plan({"b": 100}, {}, {}, unread=True)["b"], "write")

# --- Note links (mirror of NoteLinks.swift) ---
import unicodedata
LINK = re.compile(r"\[\[([^\[\]\n|]+)(?:\|([^\[\]\n]+))?\]\]")
def nkey(t):
    d = unicodedata.normalize("NFD", t.casefold())
    return "".join(c for c in d if not unicodedata.combining(c)).strip()
def extract(text):
    out = []
    for m in LINK.finditer(text):
        title = m.group(1).strip()
        if title: out.append((title, m.group(2).strip() if m.group(2) else None, m.span()))
    return out
def resolve(title, notes):
    w = nkey(title)
    if not w: return None
    hits = [n for n in notes if nkey(n["title"]) == w]
    return max(hits, key=lambda n: n["modified"])["id"] if hits else None
def link_safe(t):
    for b in "[]|\n": t = t.replace(b, " ")
    return " ".join(t.split())
def renaming(text, old, new):
    ok, rep = nkey(old), link_safe(new)
    if not ok or not rep: return text
    for title, label, (a, b) in reversed(extract(text)):
        if nkey(title) == ok:
            text = text[:a] + (f"[[{rep}|{label}]]" if label else f"[[{rep}]]") + text[b:]
    return text
def backlinks(target, notes):
    w = nkey(target["title"])
    if not w: return []
    out = [n for n in notes if n["id"] != target["id"] and any(nkey(t) == w for t, _, _ in extract(n["text"]))]
    return sorted([n["title"] for n in out], key=nkey)
eq("extract two links", [(t, l) for t, l, _ in extract("see [[Alpha]] and [[Beta|the beta]].")], [("Alpha", None), ("Beta", "the beta")])
eq("extract ignores empty and nested", extract("[[ ]] [[a[b]] []"), [])
eq("extract trims", extract("[[  Spaced  ]]")[0][0], "Spaced")
eq("key ignores case and accents", nkey("  Café ") == nkey("cafe"), True)
N = [{"id": 1, "title": "Alpha", "text": "", "modified": 1}, {"id": 2, "title": "alpha", "text": "", "modified": 5}, {"id": 3, "title": "Gamma", "text": "", "modified": 2}]
eq("resolve picks the newest of two same titles", resolve("ALPHA", N), 2)
eq("resolve missing", resolve("Nope", N), None)
eq("rename keeps labels", renaming("[[Old]] and [[old|shown]] and [[Other]]", "Old", "New"), "[[New]] and [[New|shown]] and [[Other]]")
eq("rename ignores empty new title", renaming("[[Old]]", "Old", "  "), "[[Old]]")
eq("rename cleans unsafe title", renaming("[[Old]]", "Old", "A|B [x]"), "[[A B x]]")
eq("link safe", link_safe("a [b]\n|c"), "a b c")
B = [{"id": 1, "title": "Target", "text": "", "modified": 0}, {"id": 2, "title": "Zed", "text": "see [[target]]", "modified": 0},
     {"id": 3, "title": "Ann", "text": "[[Target|here]] too", "modified": 0}, {"id": 4, "title": "No", "text": "[[Other]]", "modified": 0}]
eq("backlinks sorted by title, self excluded", backlinks(B[0], B), ["Ann", "Zed"])

# --- Attachment references (mirror of AttachmentRefs) ---
from urllib.parse import quote, unquote
ATT = re.compile(r"swiftnote-attachment://([^\s)\]]+)")
def att_names(text):
    seen, out = set(), []
    for m in ATT.finditer(text):
        n = unquote(m.group(1))
        if n not in seen: seen.add(n); out.append(n)
    return out
def att_md(stored, original):
    ext = stored.rsplit(".", 1)[-1].lower() if "." in stored else ""
    img = ext in {"png", "jpg", "jpeg", "gif", "heic", "tiff", "tif", "webp", "bmp"}
    label = original.rsplit(".", 1)[0].replace("]", " ").replace("[", " ")
    return ("!" if img else "") + f"[{label}](swiftnote-attachment://{quote(stored, safe='/')})"
md = att_md("a1b2c3-My photo.png", "My photo.png") + " and " + att_md("ffffff-notes.pdf", "notes.pdf")
eq("attachment markdown", md, "![My photo](swiftnote-attachment://a1b2c3-My%20photo.png) and [notes](swiftnote-attachment://ffffff-notes.pdf)")
eq("attachment names round trip", att_names(md + md), ["a1b2c3-My photo.png", "ffffff-notes.pdf"])
eq("attachment export rewrite", md.replace("swiftnote-attachment://", "attachments/"), "![My photo](attachments/a1b2c3-My%20photo.png) and [notes](attachments/ffffff-notes.pdf)")

# --- Templates (mirror of TemplateEngine.expand) ---
import datetime as dt
TOK = re.compile(r"\{\{([a-zA-Z]+)(?::([^{}]+))?\}\}")
def fmt_date(now, f):
    table = [("EEEE", "%A"), ("MMMM", "%B"), ("yyyy", "%Y"), ("MM", "%m"), ("dd", "%d"), ("HH", "%H"), ("mm", "%M")]
    out = f
    for k, v in table: out = out.replace(k, v)
    return now.strftime(out)
def expand(body, title, now):
    out, cursor, last = "", None, 0
    for m in TOK.finditer(body):
        out += body[last:m.start()]; last = m.end()
        name, arg = m.group(1).lower(), m.group(2)
        if name == "title": out += title
        elif name == "date": out += fmt_date(now, arg or "yyyy-MM-dd")
        elif name == "time": out += fmt_date(now, arg or "HH:mm")
        elif name == "weekday": out += now.strftime("%A")
        elif name == "cursor":
            if cursor is None: cursor = len(out.encode("utf-16-le")) // 2
        else: out += m.group(0)
    out += body[last:]
    return out, cursor if cursor is not None else len(out.encode("utf-16-le")) // 2
NOW = dt.datetime(2026, 12, 10, 8, 52)
eq("template tokens", expand("# {{title}} {{date:yyyy-MM-dd}} {{weekday}}", "Plan", NOW), ("# Plan 2026-12-10 Thursday", 26))
eq("template cursor position", expand("ab{{cursor}}cd", "t", NOW), ("abcd", 2))
eq("template without cursor ends at the end", expand("abc", "t", NOW), ("abc", 3))
eq("unknown token left alone", expand("{{nope}} x", "t", NOW), ("{{nope}} x", 10))
eq("only the first cursor counts", expand("a{{cursor}}b{{cursor}}c", "t", NOW), ("abc", 1))
eq("daily title", fmt_date(NOW, "yyyy-MM-dd"), "2026-12-10")

# --- Version history policy (mirror of VersionPolicy) ---
def should_snapshot(last, prev, new, now):
    if prev == new or not prev.strip(): return False
    return True if last is None else now - last >= 300
eq("first edit keeps a baseline", should_snapshot(None, "old", "new", 1000), True)
eq("edit within 5 minutes is skipped", should_snapshot(900, "old", "new", 1000), False)
eq("edit after 5 minutes is kept", should_snapshot(600, "old", "new", 1000), True)
eq("unchanged text never snapshots", should_snapshot(None, "same", "same", 1000), False)
eq("empty previous text never snapshots", should_snapshot(None, "  \n", "new", 1000), False)
def keep(dates, now, maxv=60):
    order = sorted(range(len(dates)), key=lambda i: -dates[i])
    kept, days, months = [], set(), set()
    for i in order:
        age = now - dates[i]
        d = dt.datetime.fromtimestamp(dates[i], dt.timezone.utc)
        if age <= 86400: kept.append(i)
        elif age <= 30 * 86400:
            k = (d.year, d.month, d.day)
            if k not in days: days.add(k); kept.append(i)
        else:
            k = (d.year, d.month)
            if k not in months: months.add(k); kept.append(i)
    return set(kept[:maxv])
NOWT = dt.datetime(2026, 12, 10, 12, 0, tzinfo=dt.timezone.utc).timestamp()
H = 3600
ds = [NOWT - 1 * H, NOWT - 2 * H, NOWT - 3 * H,                 # recent: all kept
      NOWT - 30 * H, NOWT - 31 * H,                             # same earlier day: newest only
      NOWT - 40 * 86400, NOWT - 41 * 86400, NOWT - 80 * 86400]  # months
eq("recent versions all stay", {0, 1, 2} <= keep(ds, NOWT), True)
eq("one per day after a day", (3 in keep(ds, NOWT), 4 in keep(ds, NOWT)), (True, False))
eq("cap at the maximum", len(keep([NOWT - i * 60 for i in range(200)], NOWT)), 60)

# --- Tasks and tags (mirror of TaskExtractor / TagSuggester) ---
CHK = re.compile(r"^\s*[-*+]\s+\[ \]\s+(.+)$")
LAB = re.compile(r"^\s*(?:[-*+]\s+)?(?:todo|to do|to-do|action|task)\s*[:\-]\s*(.+)$", re.I)
PHR = re.compile(r"^\s*(?:[-*+]\s+)?(?:remember to|don't forget to|dont forget to|need to|have to|must|i should|we should)\s+(.+)$", re.I)
def tasks(text):
    seen, out = set(), []
    for line in re.split(r"\r?\n", text):
        for rx in (CHK, LAB, PHR):
            m = rx.match(line)
            if not m: continue
            t = m.group(1).strip().strip(".;,")
            if len(t) < 2: break
            if rx is PHR: t = t[0].upper() + t[1:]
            if t.lower() not in seen: seen.add(t.lower()); out.append(t)
            break
    return out
eq("tasks from a note", tasks("- [ ] Call Sam\n- [x] Done thing\nTODO: buy milk.\nremember to water plants\nnothing here\n- [ ] call sam"),
   ["Call Sam", "buy milk", "Water plants"])
STOP = {"about","above","after","again","also","among","because","been","before","being","between","both","cannot","could","didn","does","doesn","doing","done","down","during","each","even","every","from","have","having","here","into","just","like","make","many","more","most","much","must","need","never","only","other","over","same","should","since","some","still","such","than","that","their","them","then","there","these","they","thing","things","this","those","through","under","until","very","want","were","what","when","where","which","while","will","with","within","without","would","your","http","https","www","todo"}
def tags(text, existing, limit=5):
    clean = re.sub(r"https?://\S+", " ", text); clean = re.sub(r"`[^`]*`", " ", clean)
    words = [w for w in re.split(r"[^A-Za-zÀ-ɏ]+", clean.lower()) if len(w) >= 4]
    counts = {}
    for w in words:
        if w not in STOP: counts[w] = counts.get(w, 0) + 1
    out = []
    for t in existing:
        t = t.lower()
        if t in counts and t not in out: out.append(t)
    for w, c in sorted([(w, c) for w, c in counts.items() if c >= 2], key=lambda p: (-p[1], p[0])):
        if w not in out: out.append(w)
    return out[:limit]
eq("tags: repeated words, not stop words or urls", tags("Garden plans: tomato garden beds, tomato seeds. https://garden.example/garden also the", []), ["garden", "tomato"])
eq("tags: existing tags that appear come first", tags("budget review and one garden note. garden garden", ["budget", "missing"]), ["budget", "garden"])

>>>>>>> origin/main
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
<<<<<<< HEAD
=======

# --- Daily greeting and summary (mirror of BriefWriter) ---
def part_of_day(h):
    return "morning" if 5 <= h < 12 else "afternoon" if 12 <= h < 17 else "evening" if 17 <= h < 22 else "night"
def first_name(full):
    parts = full.split()
    return parts[0] if parts else ""
def greeting(name, part):
    hello = {"morning": "Good morning", "afternoon": "Good afternoon", "evening": "Good evening", "night": "Burning the midnight oil"}[part]
    n = first_name(name)
    return f"{hello}, {n}" if n else hello
def clean_brief(raw, cap=240):
    s = raw.strip().split("\n\n")[0].replace("\n", " ")
    s = s.strip("\"\u201c\u201d'`*").strip()
    if not s: return None
    if len(s) > cap:
        cut = s[:cap]
        ends = [i for i, c in enumerate(cut) if c in ".!?"]
        s = cut[:ends[-1] + 1] if ends else cut.rstrip() + "\u2026"
    return s
eq("part of day: 4am is night", part_of_day(4), "night")
eq("part of day: 5am is morning", part_of_day(5), "morning")
eq("part of day: noon is afternoon", part_of_day(12), "afternoon")
eq("part of day: 5pm is evening", part_of_day(17), "evening")
eq("part of day: 10pm is night", part_of_day(22), "night")
eq("greeting uses first name only", greeting("Anay Patro", "morning"), "Good morning, Anay")
eq("greeting without a name", greeting("  ", "evening"), "Good evening")
eq("clean: strips quotes and takes first paragraph", clean_brief("\"Big day ahead!\"\n\nExtra"), "Big day ahead!")
eq("clean: empty reply is rejected", clean_brief("  \n "), None)
eq("clean: long reply stops at a sentence", clean_brief("Short one. " + "x" * 300), "Short one.")

# --- Onboarding answers (mirror of OnboardingCore) ---
GOAL_FEATURES = {"quickCapture": {"widgets"}, "clipping": {"capture"}, "dictation": {"dictation"}, "tasks": {"smart"}, "writing": {"smart"}}
PAIN_FEATURES = {"slowToOpen": {"widgets"}, "scattered": {"capture"}, "typing": {"dictation"}, "buriedTasks": {"smart"}, "missedDates": {"smart"}, "fearOfLoss": {"backups"}}
STATEMENT_FEATURES = {"lostThought": {"widgets"}, "fivePlaces": {"capture"}, "forgottenFriday": {"smart"}, "talkNotType": {"dictation"}}
def suggested(goal, pains, agreed):
    out = {"backups"}
    if goal: out |= GOAL_FEATURES[goal]
    for p in pains: out |= PAIN_FEATURES[p]
    for a in agreed: out |= STATEMENT_FEATURES[a]
    return out
def demo_note(lines):
    out = []
    for raw in lines:
        line = raw.strip()
        if not line: continue
        low = line.lower()
        if low.startswith("to do:") or low.startswith("todo:") or low.startswith("remember to"):
            item = line if low.startswith("remember to") else line.split(":", 1)[1].strip()
            out.append("- [ ] " + item)
        else:
            out.append("- " + line)
    return "\n".join(out)
eq("onboarding: backups always suggested", suggested(None, [], []), {"backups"})
eq("onboarding: answers feed suggestions", suggested("dictation", ["missedDates"], ["fivePlaces"]), {"backups", "dictation", "smart", "capture"})
eq("onboarding: demo note checkboxes", demo_note(["To do: send the invoice", "Idea: a weekly review", "Remember to call Sam"]),
   "- [ ] send the invoice\n- Idea: a weekly review\n- [ ] Remember to call Sam")

# --- Markdown editing (mirror of MarkdownEdit) ---
BUL = re.compile(r"^([ \t]*)([-*+])[ \t]+(\[[ xX]\][ \t]+)?(.*)$")
NUM = re.compile(r"^([ \t]*)(\d+)([.)])[ \t]+(.*)$")
QUO = re.compile(r"^([ \t]*>[ \t]?)(.*)$")
def cont(line):
    m = BUL.match(line)
    if m: return "clear" if not m.group(4).strip() else ("insert", m.group(1) + m.group(2) + " " + ("[ ] " if m.group(3) else ""))
    m = NUM.match(line)
    if m: return "clear" if not m.group(4).strip() else ("insert", m.group(1) + str(int(m.group(2)) + 1) + m.group(3) + " ")
    m = QUO.match(line)
    if m: return "clear" if not m.group(2).strip() else ("insert", m.group(1))
    return "none"
eq("md: bullet continues", cont("- item"), ("insert", "- "))
eq("md: done task continues open", cont("- [x] done"), ("insert", "- [ ] "))
eq("md: number counts up", cont("3. three"), ("insert", "4. "))
eq("md: empty item ends list", (cont("- "), cont("- [ ] ")), ("clear", "clear"))
eq("md: bold line is not a list", cont("**bold**"), "none")
TASK = re.compile(r"^([ \t]*[-*+][ \t]+\[)([ xX])\]")
def toggled(line):
    m = TASK.match(line)
    return None if not m else ("x" if m.group(2) == " " else " ")
eq("md: toggle open box", toggled("- [ ] a"), "x")
eq("md: toggle done box", toggled("  - [X] a"), " ")
eq("md: no box", toggled("plain"), None)
def snippet(t):
    parts = [l for l in re.split(r"[\n\r]", t) if l]
    return (parts[0].strip().lower()[:60]) if parts else ""
eq("dates: same note same key", snippet("Lunch with Sam\nmore"), snippet("lunch with sam"))
eq("dates: different notes differ", snippet("Lunch") != snippet("Dentist"), True)

# --- typed marks (mirror of MarkdownEdit.autoMark) ---
AM = re.compile(r"^([ \t]*)([-*+][ \t]+)?(\[(?:xx|XX|x|X)\]) $")
def auto(prefix):
    m = AM.match(prefix)
    if not m: return None
    if m.group(3).lower() == "[xx]": return "❌"
    return None if m.group(2) else "✅"
eq("marks: [x] becomes ✅", auto("[x] "), "✅")
eq("marks: [xx] becomes ❌", auto("[xx] "), "❌")
eq("marks: dashed [x] is left alone", auto("- [x] "), None)
SF = re.compile(r"sf==([A-Za-z0-9][A-Za-z0-9.]*)")
eq("symbols: sf==name found", SF.findall("hi sf==pencil.fill there sf==star"), ["pencil.fill", "star"])
MI = re.compile(r"(?<![\\$])\$(?![\s$])([^$\n]+?)(?<![\s\\])\$(?![\d$])")
eq("math: inline formula found", MI.findall("cost $5 and $x^2$ ok"), ["x^2"])
eq("math: prices are not formulas", MI.findall("it costs $5 or $6"), [])
# --- rendered view: only links with a safe scheme are kept (mirror of MarkdownHTML.allowedLink) ---
def allowed_link(url):
    return any(url.lower().startswith(p) for p in ["http://", "https://", "mailto:", "swiftnote://", "swiftnote-attachment://", "#"])
eq("html: https link allowed", allowed_link("https://example.com"), True)
eq("html: javascript link refused", allowed_link("javascript:alert(1)"), False)
eq("html: file link refused", allowed_link("file:///etc/passwd"), False)
TAGS = re.compile(r"&lt;(/?)(u|sub|sup|mark|kbd|b|i|em|strong|small|del|ins|s|abbr|code|br|wbr)\s*(/?)&gt;", re.I)
eq("html: allowed tags pass through", TAGS.sub(lambda m: "<%s%s>" % (m.group(1), m.group(2).lower()), "&lt;u&gt;x&lt;/u&gt;"), "<u>x</u>")
eq("html: script stays escaped", TAGS.search("&lt;script&gt;") is None, True)
>>>>>>> origin/main
sys.exit(1 if fails else 0)

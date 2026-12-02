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
sys.exit(1 if fails else 0)

#!/usr/bin/env python3
"""Checks the SwiftNote website's SEO and AI-readability files for mistakes. Run: python3 tools/check-site.py [docs-folder]"""
import json, re, sys, html, pathlib, xml.etree.ElementTree as ET
from html.parser import HTMLParser

DOCS = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent / "docs")
SITE = "https://theshadowninjagmd.github.io/SwiftNote/"
problems, passed = [], 0

def check(ok, message):
    global passed
    if ok: passed += 1
    else: problems.append(message)

class Parser(HTMLParser):
    def __init__(self):
        super().__init__(); self.meta, self.links, self.ld, self._ld, self.title, self._t = [], [], [], False, "", False
        self.faq, self._d, self._sum, self._p, self._cur = [], False, False, False, {}
        self.ids = set()
    def handle_starttag(self, tag, a):
        a = dict(a)
        if a.get("id"): self.ids.add(a["id"])
        if tag == "meta": self.meta.append(a)
        elif tag == "link": self.links.append(a)
        elif tag == "title": self._t = True
        elif tag == "script" and a.get("type") == "application/ld+json": self._ld = True; self.ld.append("")
        elif tag == "details": self._d = True; self._cur = {"q": "", "a": ""}
        elif tag == "summary" and self._d: self._sum = True
        elif tag == "p" and self._d: self._p = True
    def handle_endtag(self, tag):
        if tag == "title": self._t = False
        elif tag == "script": self._ld = False
        elif tag == "summary": self._sum = False
        elif tag == "p" and self._d: self._p = False
        elif tag == "details" and self._d: self.faq.append(self._cur); self._d = False
    def handle_data(self, d):
        if self._t: self.title += d
        if self._ld: self.ld[-1] += d
        if self._sum: self._cur["q"] += d
        if self._p: self._cur["a"] += d

def read(name):
    p = DOCS / name
    check(p.exists(), f"missing {name}")
    return p.read_text() if p.exists() else ""

page = Parser(); page.feed(read("index.html"))
meta = {m.get("name") or m.get("property"): m.get("content") for m in page.meta if (m.get("name") or m.get("property"))}

check(30 <= len(page.title) <= 90, f"title length is {len(page.title)} (aim for 30 to 90)")
check(70 <= len(meta.get("description", "")) <= 320, "meta description should be 70 to 320 characters")
for k in ("og:title", "og:description", "og:image", "og:url", "twitter:card", "twitter:image", "robots"):
    check(bool(meta.get(k)), f"missing <meta {k}>")
check(meta.get("og:image", "").startswith("https://"), "og:image must be an absolute https URL")
canon = [l["href"] for l in page.links if l.get("rel") == "canonical"]
check(canon == [SITE], f"canonical should be {SITE}, got {canon}")
check(any(l.get("rel") == "sitemap" for l in page.links), "missing <link rel=sitemap>")
check(any(l.get("href") == "llms.txt" for l in page.links), "missing <link> to llms.txt")

# JSON-LD parses and the FAQ matches what visitors can read.
graph = []
for block in page.ld:
    try: graph += json.loads(block)["@graph"]
    except Exception as e: check(False, f"JSON-LD does not parse: {e}")
types = {n.get("@type") for n in graph}
for t in ("WebSite", "SoftwareApplication", "FAQPage", "Person"):
    check(t in types, f"JSON-LD is missing {t}")
app = next((n for n in graph if n.get("@type") == "SoftwareApplication"), {})
check(app.get("offers", {}).get("price") == "0", "SoftwareApplication should list a price of 0")
norm = lambda s: re.sub(r"\s+", " ", html.unescape(s)).strip()
ld_faq = next((n for n in graph if n.get("@type") == "FAQPage"), {}).get("mainEntity", [])
ld_pairs = [(norm(q["name"]), norm(q["acceptedAnswer"]["text"])) for q in ld_faq]
vis_pairs = [(norm(f["q"]), norm(f["a"])) for f in page.faq]
check(ld_pairs == vis_pairs and len(ld_pairs) > 0, "FAQ in JSON-LD differs from the visible FAQ (Google requires them to match)")
for ref in re.findall(r'href="#([\w-]+)"', read("index.html")):
    check(ref in page.ids or ref == "top", f"link to #{ref} has no matching id")

# Version numbers agree everywhere.
v_ld = app.get("softwareVersion", "")
v_btn = re.search(r"Download SwiftNote ([0-9]+(?:\.[0-9]+)+)", read("index.html"))
v_llm = re.search(r"Latest version: ([0-9]+(?:\.[0-9]+)+)", read("llms.txt"))
check(bool(v_btn) and v_btn.group(1) == v_ld, f"button version {v_btn and v_btn.group(1)} vs JSON-LD {v_ld}")
check(bool(v_llm) and v_llm.group(1) == v_ld, f"llms.txt version {v_llm and v_llm.group(1)} vs JSON-LD {v_ld}")

# Sitemap, robots, llms, manifest, verification, IndexNow.
try:
    urls = [u.text for u in ET.fromstring(read("sitemap.xml")).iter("{http://www.sitemaps.org/schemas/sitemap/0.9}loc")]
    check(SITE in urls, "sitemap.xml should list the home page")
    for u in urls:
        rel = u[len(SITE):] or "index.html"
        check(u.startswith(SITE) and (DOCS / rel).exists(), f"sitemap lists {u} but docs/{rel} does not exist")
except ET.ParseError as e:
    check(False, f"sitemap.xml does not parse: {e}")
robots = read("robots.txt")
check(f"Sitemap: {SITE}sitemap.xml" in robots, "robots.txt should point at the sitemap")
check("Disallow: /\n" not in robots, "robots.txt must not block the whole site")
for ua in ("GPTBot", "ClaudeBot", "PerplexityBot", "Google-Extended"):
    check(f"User-agent: {ua}" in robots, f"robots.txt doesn't mention {ua}")
llms = read("llms.txt")
check(llms.startswith("# SwiftNote"), "llms.txt must start with an H1 title")
check(re.search(r"^> .+", llms, re.M) is not None, "llms.txt needs a > summary line")
for u in re.findall(r"\]\((" + re.escape(SITE) + r"[^)#]*)\)", llms + read("llms-full.txt")):
    rel = u[len(SITE):] or "index.html"
    check((DOCS / rel).exists(), f"llms files link to {u} but docs/{rel} does not exist")
try:
    m = json.loads(read("site.webmanifest")); check(bool(m.get("name")) and bool(m.get("icons")), "web manifest needs a name and icons")
except json.JSONDecodeError as e:
    check(False, f"site.webmanifest does not parse: {e}")
keys = [p for p in DOCS.glob("*.txt") if re.fullmatch(r"[0-9a-f]{32}\.txt", p.name)]
check(len(keys) == 1 and keys[0].read_text().strip() == keys[0].stem, "IndexNow key file must be <key>.txt containing exactly <key>")
check(any(DOCS.glob("google*.html")), "Google verification file is missing")
check((DOCS / ".nojekyll").exists(), "docs/.nojekyll is missing (the .well-known folder needs it)")
check((DOCS / ".well-known" / "security.txt").exists(), "security.txt is missing")
for img in ("og-image.png", "screenshot.png"):
    p = DOCS / img
    check(p.exists() and p.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", f"{img} is missing or not a PNG")

print(f"{passed} checks passed, {len(problems)} problems")
for p in problems: print("  ✗", p)
sys.exit(1 if problems else 0)

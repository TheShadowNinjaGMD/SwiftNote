# Website handoff: improving the SwiftNote site

Site lives in `docs/` (GitHub Pages). `docs/index.html` is one 66 KB file with 7 sections. Nothing here was rendered or measured in a browser, so start by looking at it.

## Ground rules (from AGENTS.md)
- No third-party analytics, trackers, fonts from CDNs, or remote scripts. Keep it one static page.
- Don't invent claims, stats or testimonials. Ask Anay before adding any.
- Version numbers and dates come from `./stamp-site.sh <version>`. Never hand-edit them.
- Run `python3 tools/check-site.py` after every change (59 checks: SEO, structured data, links, llms files).
- Keep `llms.txt`, `llms-full.txt`, `sitemap.xml`, `humans.txt` in step with page changes.

## Order of work
1. **Look first.** Screenshot desktop (1440) and mobile (390), light and dark. List what a stranger sees in 8 seconds.
2. **Hero.** Lead with the product's real screenshot and one plain headline. One primary button (Download or Homebrew), one secondary. Show v1.6 features (tables, tasks, math, emoji, widgets) as real captures, not mockups.
3. **Feature proof.** A short strip per feature group with a real screenshot each: Markdown editor, dictation, sticky notes, Calendar/Reminders, widgets. Replace any feature list that reads like a template.
4. **Install.** Homebrew command with a copy button, direct download, and the Gatekeeper note. Keep it above the fold on mobile.
5. **Trust.** Say what is true: notes stay on the Mac, only network calls are the Sparkle update check and optional Whisper download, open source. Link the repo.
6. **Performance and a11y.** Compress `screenshot.png` and `og-image.png` (WebP/AVIF with PNG fallback), set width/height to stop layout shift, check contrast, focus rings, reduced motion, alt text.
7. **Copy pass.** Cut hype words, exclamation marks, unverifiable claims.
8. **SEO.** Check title/description length, canonical, JSON-LD (`softwareVersion` is stamped), OG image, sitemap. Don't add keyword stuffing.

## Skills to use (in order)
| Step | Skill |
|---|---|
| Direction and audit | `impeccable` (shape, critique), `design-taste-collection` → `taste-landing-page`, `taste-design-review` |
| Strip template feel | `unslop` (it asks for approval of the direction before editing), `vectorlab-ux-skills:anti-slop`, `audit-ai-design-slop` |
| Copy | `design-taste-collection` → `taste-ux-copy`, `vectorlab-ux-skills:labels` |
| Type, colour, spacing | `taste-typography`, `taste-color`, `vectorlab-ux-skills:spacing` |
| Motion (sparingly) | `taste-motion`, `vectorlab-ux-skills:reduced-motion` |
| Quality gates | `taste-accessibility`, `taste-web-performance`, `brightdata-plugin:seo-audit` |
| Review | `taste-code-review`, `superpowers:verification-before-completion` |
| Process | `genius-brainstorm` (plan, brainstorm, build, test) and `make-it-better` for the final report |

Pick one visual direction from the product's world (a quiet notes app) and keep chrome calm. Put the richness in one real screenshot.

## Done means
`check-site.py` passes, screenshots at 390 and 1440 look right in light and dark, Lighthouse accessibility and performance are checked in a real browser, and `./stamp-site.sh` was run for the release.

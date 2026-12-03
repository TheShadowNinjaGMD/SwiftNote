# Building SwiftNote from source

Developer notes. The user-facing README is README.md.

## Build
1. Open `SwiftNote.xcodeproj` in Xcode 16 or later. Xcode downloads Sparkle (Swift Package) automatically the first time.
2. Target → Signing & Capabilities → pick your Team (or "Sign to Run Locally").
3. Press ⌘R.

Xcode 26 gives native Liquid Glass; older SDKs fall back to frosted glass. Minimum macOS 14. The App Sandbox is off on purpose (Desktop backup folder, whisper.cpp CLI).

## Make the DMG and ZIP
```bash
brew install node   # Node 20+; build.sh runs the npm create-dmg package through npx
./build.sh          # → dist/SwiftNote.dmg and dist/SwiftNote.zip (Homebrew uses the zip)
```
The DMG is made with the [create-dmg npm package](https://www.npmjs.com/package/create-dmg), which lays the window out itself and leaves it unsigned unless you run `DMG_SIGN=1 ./build.sh` with a Developer ID certificate. To use the older Homebrew script and its custom background in `dmg/` instead: `brew install create-dmg` and `DMG_TOOL=brew ./build.sh`.

## Auto-updates (Sparkle)
The app has **Check for Updates…** (app menu, menu bar icon, Settings → About & updates). To switch on real updates:
```bash
./setup-sparkle.sh   # once: creates your signing key, writes the public key into Info.plist
./release.sh 1.1.1     # builds, signs, updates docs/appcast.xml, pushes, creates the GitHub release
```
Until `setup-sparkle.sh` has run, Check for Updates simply opens the GitHub releases page. The update feed is `docs/appcast.xml`, served from this repo's `main` branch.

## Publish
`./publish.sh` creates the GitHub repo and pushes (options: `--private`, `--release`).
`docs/` is the product site; to host it on GitHub Pages: Settings → Pages → `main` / `/docs`.

## Data
`~/Library/Application Support/SwiftNote/` (notes, Saves, Backups, Models). Mirror: `~/Desktop/Swiftnote`.
Local dictation: `brew install whisper-cpp`, then download a model in Settings → Advanced → Whisper.

## Homebrew

`./release.sh <version>` updates the tap automatically (`publish-tap.sh`). To publish or refresh it by hand: `./publish-tap.sh [version]`.
Users install with `brew tap TheShadowNinjaGMD/swiftnote && brew install --cask swiftnote`.

## Apple Intelligence, widgets and Atoll

- **Apple Intelligence** (`SwiftNote/AI.swift`): uses FoundationModels behind `#if canImport(FoundationModels)` and `#available(macOS 26.0, *)`. Build with Xcode 26 or later. On older systems, or when Apple Intelligence is off, spelling fixes use `NSSpellChecker` and dates come from `NSDataDetector`.
- **Atoll live activity** (`AtollBridge.swift`): in Xcode choose File ▸ Add Package Dependencies…, paste `https://github.com/ebullioscopic/AtollExtensionKit`, and add the `AtollExtensionKit` library to the SwiftNote target. Without it the file compiles to a no-op. In Atoll ▸ Settings ▸ Extensions, allow SwiftNote.
- **Widgets and Control Center controls** (`Widgets/`): an opt-in build. Install XcodeGen (`brew install xcodegen`), then run `./add-widgets.sh <YOUR_TEAM_ID>` and open `SwiftNoteWidgets.xcodeproj`. It needs an Apple Developer team (a free Personal Team is enough to run it on your own Mac) because widgets can only read the app's data through an App Group. `./release.sh` keeps building the normal project without widgets.
- **Adding a Swift file:** this project's file list is edited by hand. Run `python3 tools/add-swift-file.py SwiftNote/MyFile.swift`.

## Website, search and AI discoverability

- `docs/` is the website (GitHub Pages, main /docs). It includes `llms.txt`, `llms-full.txt`, `robots.txt`, `sitemap.xml`, JSON-LD structured data, `install.sh` and an IndexNow key.
- `./stamp-site.sh <version>` updates version numbers and dates (`release.sh` runs it). `python3 tools/check-site.py` checks the SEO files, and `./publish-website.sh` runs that check before it publishes.
- `./grow-repo.sh` sets the GitHub description, topics, homepage and Discussions. `./seo-submit.sh` pings IndexNow (Bing, Yandex, Naver, Seznam).
- `./setup-root-site.sh` creates `theshadowninjagmd.github.io`, which hosts the **root** `robots.txt`, `sitemap.xml` and `llms.txt`. Search engines only read robots.txt at the root of a host, so a copy under `/SwiftNote/` is ignored.
- Google verification: `docs/google57055d4c480268cc.html` is already in place. Add the sitemap in Search Console. To use a meta tag instead, uncomment the lines in the `<head>` of `docs/index.html`.

## Your profile and your other repos

- `profile/README.template.md` is a ready-made profile README (save it as `README.md` in a repo named `TheShadowNinjaGMD/TheShadowNinjaGMD`).
- `python3 tools/more-projects.py` shows, and with `--apply` adds, a "Check out my other projects" section to every one of your repos' READMEs. SwiftNote is listed first. Copy `profile/more-projects.snippet.md` by hand if you'd rather add it yourself.

## Tests you can run anywhere

```sh
python3 tools/check-site.py          # SEO, structured data, sitemap, llms.txt, version agreement
./tools/test-install.sh              # the curl installer against a fake release server
./tools/test-more-projects.sh        # the "More projects" tool against a fake GitHub
```

## Date picker, date chip and dictation formatting
- `CalendarPicker.swift` holds `MonthGrid` (calendar maths), `CalendarGrid` and `DateTimeField`.
- `DateSniffer.swift` finds upcoming dates with `NSDataDetector`; `EditorEventBar` shows the chip (Settings ▸ Calendar ▸ Suggest adding a date I write).
- `TranscriptFormatter.swift` runs in `TranscriptCleaner.finalise` and, optionally, an Apple Intelligence pass in `DictationManager`.
- `python3 tools/test-logic.py` checks a Python mirror of the pure logic. It cannot compile Swift, so keep it in step with those files.

## One command
`./all.sh 1.3.3` pushes the code, builds the DMG and ZIP, publishes the GitHub release, updates the Homebrew tap and the site, sets the repo description and topics, creates the root site, and tells IndexNow about the pages. Add `--team <TEAM_ID>` to also generate the widgets project, `--skip-release` to skip the build, or `--no-extras` to skip the repo settings, root site and IndexNow steps.

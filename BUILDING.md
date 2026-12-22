# Building SwiftNote from source

Developer notes. The user-facing README is README.md.

## Build
1. Open `SwiftNote.xcodeproj` in Xcode 16 or later. Xcode downloads Sparkle (Swift Package) automatically the first time.
2. Target → Signing & Capabilities → pick your Team (or "Sign to Run Locally").
3. Press ⌘R.

Use Xcode 27 or later (the dictation code uses the macOS 27 audio tap). Minimum macOS 27. The App Sandbox is off on purpose (Desktop backup folder, whisper.cpp CLI).

## Make the DMG and ZIP
```bash
brew install node   # Node 20+; build.sh runs the npm create-dmg package through npx
./build.sh          # → dist/SwiftNote.dmg and dist/SwiftNote.zip (Homebrew uses the zip)
```
The DMG is made with the [create-dmg npm package](https://www.npmjs.com/package/create-dmg), which lays the window out itself and leaves it unsigned unless you run `DMG_SIGN=1 ./build.sh` with a Developer ID certificate. To use the older Homebrew script and its custom background in `dmg/` instead: `brew install create-dmg` and `DMG_TOOL=brew ./build.sh`.

## Auto-updates (Sparkle)
The app has **Check for Updates…** (app menu, menu bar icon, Settings → About & updates). To switch on real updates:
```bash
./prereqs.sh         # installs git-lfs if missing and downloads the Swift packages. Run it before opening the project in Xcode: AtollExtensionKit 1.0.0 has a Git LFS video that is missing on GitHub, so a normal checkout fails; the script skips LFS downloads (`GIT_LFS_SKIP_SMUDGE=1`) and Xcode then reuses the result. all.sh and build.sh run it for you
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
- **Atoll live activity** (`AtollBridge.swift`): `AtollExtensionKit` 1.0.0 is already a Swift package dependency of the SwiftNote target, so Xcode fetches it on the first build. In Atoll ▸ Settings ▸ Extensions, allow SwiftNote (the onboarding's Widgets & Atoll page can ask for you).
- **Two-way folder sync** (`FolderSync.swift`): works with a free Apple ID. Each note is a `.md` file with its id and edit time in `~/Desktop/<folder>/Sync`; iCloud's Desktop & Documents carries the folder between Macs. The newer edit wins, deletes propagate (with a guard that pauses if many notes would vanish at once), and iCloud conflict copies come in as separate notes ending in (conflict). Turn it on in Advanced Settings ▸ Backup & Saves.
- **iCloud sync** (`CloudSync.swift`, CloudKit): Apple only grants the iCloud capability to a **paid** Apple Developer Program team, so it is off in the normal project and in builds signed with a free Personal Team. With a paid team, run `./add-widgets.sh --cloudkit` (or `./all.sh <version> --cloudkit`). That adds the `SWIFTNOTE_CLOUDKIT` build flag and the iCloud, CloudKit and push entitlements for the container `iCloud.com.anaypatro.SwiftNote`, following [Enabling CloudKit in your app](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app). Run it once from Xcode, then open https://icloud.developer.apple.com, choose the container and **Deploy Schema Changes** to Production before shipping to other people. Turn it on in Advanced Settings ▸ Backup & Saves ▸ iCloud sync.
- **Accessibility** (`Accessibility.swift`): needed only for the Capture selected text shortcut. It uses `AXIsProcessTrusted` and shows a drag-in helper beside System Settings.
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

## Signing with your Apple Development certificate
`./build.sh` (and so `./release.sh` and `./all.sh`) signs with your **Apple Development** certificate when it finds one, and falls back to ad hoc otherwise. A free Apple ID works: in Xcode ▸ Settings ▸ Accounts add the ID, then Manage Certificates ▸ + ▸ Apple Development.
<<<<<<< HEAD
- The Team ID is read from that certificate. Override it with `TEAM_ID=…`, `./all.sh 1.4.4 --team …`, or a `.team-id` file (git-ignored).
=======
- Sparkle is not a Swift package: `prereqs.sh` downloads the official `Sparkle.framework` (2.11.0) into `Vendor/Sparkle` and the project links and embeds it from there. Xcode kept failing on Sparkle's package product ("Sparkle-product couldn't be opened"), and this avoids it. If you open the project in Xcode by hand, run `./prereqs.sh` first.
- AtollExtensionKit is pinned to commit 23d843e. Its repo lists two demo videos in Git LFS that are missing on GitHub, so `prereqs.sh` tells git to skip LFS downloads on checkout (`git lfs install --skip-smudge`; undo with `git lfs install --force`). That also lets Xcode itself fetch the package.
- The Team ID is read from that certificate. Override it with `TEAM_ID=…`, `./all.sh 1.6.2 --team …`, or a `.team-id` file (git-ignored).
>>>>>>> origin/main
- For ⌘R in Xcode, pick your team once under Signing & Capabilities.
- What it gives you: a stable app identity, so macOS keeps your microphone, calendar and notification permissions across updates, and notifications work. What it doesn't: an Apple Development signature is not a Developer ID, so other people's Macs still show the "unidentified developer" prompt. The Homebrew cask and `install.sh` already clear it. Removing it for everyone needs the paid Developer ID and notarisation.
- `python3`-free check: `./tools/test-signing.sh` tests the Team ID lookup with a fake keychain.

## Update reminders
Sparkle's gentle reminders are on (`UpdateReminders` in `Updates.swift`). A scheduled check that finds an update shows Sparkle's window straight away only when you're using SwiftNote. Otherwise you get a notification, a Dock badge, an "Update available" item in the menu bar menu and a banner in Settings ▸ About, until you look at it.

## If Xcode says Sparkle.framework "Autoupdate" already exists
Sparkle is now embedded by Xcode itself (Embed & Sign), not by a script. If an older build left a damaged copy behind, choose Product ▸ Clean Build Folder (⇧⌘K), then delete `~/Library/Developer/Xcode/DerivedData/SwiftNote-*` and build again.
<<<<<<< HEAD
=======

## If a build fails
Run `./doctor.sh`. It checks Xcode, Sparkle, git-lfs, signing, Node and GitHub CLI, and says how to fix each one. `build.sh` also clears the Swift package cache and retries once on its own when it sees a "couldn't be opened" error.
>>>>>>> origin/main

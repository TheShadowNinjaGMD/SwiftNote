# AGENTS.md

Guidance for AI coding agents (and humans) working on SwiftNote. For what the app does, read [README.md](README.md). For release steps, read [BUILDING.md](BUILDING.md).

## What this is
SwiftNote is a macOS menu bar notes app written in Swift (SwiftUI + AppKit). Source of truth: https://github.com/TheShadowNinjaGMD/SwiftNote. Website: `docs/` (plain HTML, served by GitHub Pages at https://theshadowninjagmd.github.io/SwiftNote/).

## Layout
<<<<<<< HEAD
- `SwiftNote/` app sources. `AppController.swift` is the app delegate and menu bar item; `Settings.swift` holds every user setting (`AppSettings`); `NoteStore.swift` is `NoteManager`; `Dictation.swift` has speech, Whisper and the `TranscriptCleaner`; `AI.swift` is Apple Intelligence (FoundationModels) with fallbacks; `Integrations.swift` has Spotlight, Shortcuts and `swiftnote://` links; `AtollBridge.swift` is the Atoll live activity (AtollExtensionKit package); `FolderSync.swift` is two-way sync through the Desktop `Sync` folder (a pure `FolderSyncPlanner` plus the file work); `prereqs.sh` installs git-lfs; `CloudSync.swift` is optional CloudKit sync (CKSyncEngine, compiled only with the `SWIFTNOTE_CLOUDKIT` flag from `./add-widgets.sh --cloudkit`); `MarkdownPortability.swift` and `BrowserClip.swift` are .md import/export and the clip hotkey; `Accessibility.swift` (PrivacyPane picks the permission's name by macOS version: Accessibility, Device Control and Data Access on 27.0-27.2, System & App Protection Override on 27.3+) has the permission watcher, the drag-in helper and selected-text capture; `Onboarding.swift` is the sidebar setup tour.
=======
- `SwiftNote/` app sources. `AppController.swift` is the app delegate and menu bar item; `Settings.swift` holds every user setting (`AppSettings`); `NoteStore.swift` is `NoteManager`; `Dictation.swift` has speech, Whisper and the `TranscriptCleaner`; `AI.swift` is Apple Intelligence (FoundationModels) with fallbacks; `Integrations.swift` has Spotlight, Shortcuts and `swiftnote://` links; `AtollBridge.swift` is the Atoll live activity (AtollExtensionKit package); `FolderSync.swift` is two-way sync through the Desktop `Sync` folder (a pure `FolderSyncPlanner` plus the file work); `prereqs.sh` installs git-lfs; `CloudSync.swift` is optional CloudKit sync (CKSyncEngine, compiled only with the `SWIFTNOTE_CLOUDKIT` flag from `./add-widgets.sh --cloudkit`); `MarkdownPortability.swift` and `BrowserClip.swift` are .md import/export and the clip hotkey; `Accessibility.swift` (PrivacyPane picks the permission's name by macOS version: Accessibility, Device Control and Data Access on 27.0-27.2, System & App Protection Override on 27.3+) has the permission watcher, the drag-in helper and selected-text capture; `Onboarding.swift` is the welcome tour: a questionnaire (`OnboardingCore.swift` holds the answers and what they switch on, one `Onboarding*Page.swift` per screen), then the sidebar setup pages, a setup pause and a first-capture demo.
>>>>>>> origin/main
- `Widgets/` and `project.widgets.yml` are the opt-in WidgetKit and Control Center extension (needs an Apple Developer team, built with `./add-widgets.sh`).
- `docs/` is the website plus `appcast.xml` (Sparkle), `llms.txt`, `sitemap.xml` and friends. `homebrew/` has the cask template. `tools/` has checks.
- `*.sh` at the repo root are release and publishing scripts. `release.sh` is the one that matters.

## Build and check
- Build: `xcodebuild -project SwiftNote.xcodeproj -scheme SwiftNote -configuration Release build` (needs macOS and a recent Xcode; it cannot be built on Linux).
- Website and SEO checks (run anywhere with Python 3): `python3 tools/check-site.py`
- Installer test (no network, no install): `./tools/test-install.sh`
- Shell scripts: `bash -n <script>`. Signing lookup: `./tools/test-signing.sh`.

## Conventions
- Swift 5 language mode, deployment target macOS 27. Wrap optional frameworks in `#if canImport(...)` (see `AI.swift`); `#available` checks for macOS 26 and earlier are no longer needed.
- UI types that touch settings or notes are `@MainActor`.
- Settings are computed properties on `AppSettings` using `get("key", default)` and `put("key", value)`. Add the property in `Settings.swift`, then a row in `AdvancedSettings.swift`.
- Match the existing look: `SoftButtonStyle`, `SettingsGroup`, `ToggleRow`. Use `ToastCenter.shared.show(...)` for short messages.
- The Xcode project is edited by hand, so a new Swift file must be registered: `python3 tools/add-swift-file.py SwiftNote/NewFile.swift`.
- No third-party analytics, ever. Notes stay on the Mac. The only network calls are the Sparkle update check and optional Whisper model download.
- Website: keep it plain HTML/CSS/JS with no build step. If you change the FAQ, change the visible text and the JSON-LD together; `tools/check-site.py` fails when they differ.

## Releasing
`./release.sh <version>` builds the DMG and ZIP, stamps the website, signs the Sparkle appcast, publishes a GitHub release and updates the Homebrew tap. Don't hand-edit `docs/appcast.xml`.

## Things not to do
- Don't commit `.sparkle/` (it holds the private signing key), `dist/` or `build.log`.
- Don't add the App Groups entitlement to `SwiftNote/SwiftNote.entitlements`. Ad-hoc signed builds refuse to launch with it. Widgets use their own generated entitlements.

## v1.5 layout notes
- Pure-Foundation logic lives in `StringExtras`, `NoteLinks`, `Templates`, `VersionPolicy`, `NoteInsights`, `MarkdownCore`, `MarkdownBlocks` (block parser, checkbox toggle, Enter list continuation, `HandledDates` lives in `DateSniffer`), `FolderSyncPlanner` and `DailyBriefCore`. They are compiled by `Package.swift` for `swift test`; keep them free of AppKit/SwiftUI. Mirror changes in `tools/test-logic.py`.
- App side: `NoteSupport` (links, daily note), `NoteLock`, `VersionHistory`, `Attachments`, `NoteTools`, `DailyBrief` (greeting card).
- Register new Swift files with `python3 tools/add-swift-file.py SwiftNote/File.swift`.
- Minimum macOS is 27.0, so don't add `#available(macOS 27…)` checks.
- Sparkle is vendored (`Vendor/Sparkle`, downloaded by `prereqs.sh`, git-ignored), not a Swift package. `python3 tools/check-project.py` validates the hand-edited project file.

## v1.6 notes
- The editor (`Editor.swift`, `MarkdownStyler`) styles tables, #tags, ==highlight==, footnotes, bare links and code fences. Checkboxes are `swiftnote-task://<offset>` link attributes; the coordinator flips them. Enter continues lists. `MarkdownPreview.swift` renders every block, with images from attachments or local files only (no network).
- Dates already sent to Calendar or Reminders are remembered (`AppSettings.markDatesHandled`) and Calendar is checked, so the chip never offers them twice.
- `EventKitManager.createSwiftNoteCalendar()` makes the "SwiftNote" calendar. Widgets: Tasks is interactive (`CompleteTaskIntent` queues a tick in the App Group, `Integrations.applyWidgetCompletions` applies it), plus a Countdown widget and more Control Center buttons. The menu bar item shows a red mic and timer while dictating.
- Tables keep their columns aligned (`MarkdownTables`): Tab and Shift-Tab move between cells, Enter adds a row. Tasks work as `[ ]` with or without a dash; typing `[x] ` gives ✅ and `[xx] ` gives ❌ (`MarkdownEdit.autoMark`), and `:shortcodes:` turn into emoji (`EmojiData`). `sf==name` is an SF Symbol, drawn in the preview. The format bar has to-do, table, emoji and symbol buttons (`InsertPickers.swift`); GitHub alerts (`> [!NOTE]`) render as callouts.

## v1.6.1 notes
- `MarkdownMath` (pure, in MarkdownBlocks.swift) turns LaTeX into Unicode text: no web view, no download. Block `$$…$$` and inline `$…$`. The regex is mirrored in `tools/test-logic.py`.
- `<details><summary>` parses to `MarkdownBlock.details` (recursive). The preview wraps children in `AnyView` to avoid a recursive opaque type.
- Code blocks in the preview have a Copy button. `MarkdownHelpView` is the "?" popover in `EditorInsertButtons`; update it when syntax is added.

## v1.6.2 notes
- The rendered view is a WKWebView (`MarkdownWebView.swift`) showing HTML from `MarkdownHTML` (pure, tested). It is styled like GitHub (`SwiftNote/Web/github.css`). KaTeX draws math and Mermaid draws ```mermaid blocks; both are bundled in `SwiftNote/Web` (a folder resource, registered with `tools/add-resource-folder.py`), so there are no network calls. `swiftnote-web://` serves the bundle and SF Symbols as PNG masks, `swiftnote-attachment://` serves note pictures, and a Content-Security-Policy blocks everything else.
- Inline HTML is limited to u, sub, sup, mark, kbd, b, i, em, strong, small, del, ins, s, abbr, code, br, with no attributes. Links must be http(s), mailto, swiftnote or an attachment. Remote images are never fetched.
- `MarkdownMath` (LaTeX to Unicode) is no longer used by the preview, but stays for the logic tests. Update KaTeX or Mermaid by copying their `dist` files into `SwiftNote/Web`.
- Settings: `markdownAutoFormat` (tables, typed marks, shortcodes) and `markdownRenderedOnly` (notes open rendered, formatting tools hidden until you press the pencil).

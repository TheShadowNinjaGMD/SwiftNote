<p align="center">
  <img src="docs/swiftnote-logo.png" alt="SwiftNote logo" width="80">
</p>

<h1 align="center">SwiftNote</h1>

<p align="center">
  <strong>A lightweight macOS menu bar app for quick notes.<br>
  Write in live Markdown, dictate with your voice, and pin sticky notes to your desktop, all from one click.</strong>
</p>

<p align="center">
  <a href="https://github.com/TheShadowNinjaGMD/SwiftNote/releases/latest">📦 <strong>Download</strong></a> &nbsp;•&nbsp;
  <a href="https://swiftnote.base44.app">🌐 <strong>Official Website</strong></a> &nbsp;•&nbsp;
  <a href="https://theshadowninjagmd.github.io/SwiftNote/">📄 <strong>Project Page</strong></a> &nbsp;•&nbsp;
  <a href="https://github.com/TheShadowNinjaGMD/SwiftNote/issues">🐞 <strong>Report an Issue</strong></a>
</p>

<p align="center">
  <a href="https://github.com/TheShadowNinjaGMD/SwiftNote/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/TheShadowNinjaGMD/SwiftNote?style=flat-square"></a>
  <a href="https://github.com/TheShadowNinjaGMD/SwiftNote/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/TheShadowNinjaGMD/SwiftNote?style=flat-square"></a>
  <a href="https://github.com/TheShadowNinjaGMD/SwiftNote/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/TheShadowNinjaGMD/SwiftNote/total?style=flat-square"></a>
  <img alt="macOS 27 or later" src="https://img.shields.io/badge/macOS-27%2B-blue?style=flat-square">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-orange?style=flat-square">
</p>

---

> [!NOTE]
> **Works offline.** SwiftNote needs no internet connection to take notes. It only goes online to check for app updates and, if you choose, to download a Whisper dictation model.

## Contents

- [Features](#-features)
- [Requirements](#-requirements)
- [Installation](#-installation)
- [Automation](#-automation)
- [Your data](#-your-data)
- [Building from source](#-building-from-source)
- [Support the project](#-support-the-project)
- [Issues and feedback](#-issues-and-feedback)
- [Privacy](#privacy)
- [Disclaimer](#-disclaimer)

## ✨ Features

- **Menu bar access:** open your notes with one click or a global shortcut, from any app.
- **Live Markdown:** bold, italics, underline, headings and lists render as you type.
- **Dictation:** use Apple speech recognition or local whisper.cpp models.
- **Desktop stickies:** pin any note to your desktop, then move and resize it.
- **Reminders and Calendar:** turn a note into a reminder or event. With Apple Intelligence, **Fill from note** reads the date, time and place from text like "dentist next Tue 3pm".
- **Dates in your notes:** write "lunch with Sam on Friday at 1pm" and a chip under the editor offers to add it to Calendar or Reminders. Pick dates with a month-grid calendar instead of typing.
- **Tidier dictation:** when you stop, SwiftNote formats times (3 PM), percentages, days, acronyms, spoken lists ("number one … number two …") and paragraph breaks. Apple Intelligence can then polish punctuation on your Mac, and its result is only kept if your words are unchanged.
- **Writing help:** the ✨ Assist menu fixes spelling and grammar, or improves, shortens, expands and summarises your note on your Mac.
- **Smart dictation clean-up:** removes filler words and repeats, fixes "I", adds punctuation and tidies the text when you stop.
- **Spotlight, Shortcuts and Siri:** find sticky notes in Spotlight, and add to or read your quick note from Shortcuts.
- **Two-way folder sync:** keep notes in step between Macs through your iCloud Desktop folder, with a free Apple ID. Edit a note in the app or its `.md` file in any editor.
- **iCloud sync** (CloudKit, optional): keep notes in step between your Macs through your own private iCloud database. It needs a build signed by a paid Apple Developer Program team; see [BUILDING.md](BUILDING.md).
- **Clip a page:** press ⌃⌥B to add the title and link of the page open in Safari, Chrome, Brave, Edge or Arc to your quick note as a Markdown link. macOS asks once to let SwiftNote control the browser.
- **Plain Markdown, no lock-in:** export every note as its own `.md` file with tags in front matter, or import `.md` and `.txt` files and folders (Obsidian vaults work). Search the Manager with ⌘F, including `#tags`.
<<<<<<< HEAD
- **macOS 27 ready:** the setup tour names the permission the way your Mac does: Accessibility (macOS 14 to 26), Device Control and Data Access (27.0 to 27.2), or System & App Protection Override (27.3 and later), with steps for each.
- **Capture selected text:** select text in any app and press ⌃⌥C to append it to your quick note. This is the only feature that needs Accessibility access, and the setup tour walks you through it, including dragging SwiftNote into the list.
- **Widgets and Control Center** (opt-in build) and a **Dictating activity in [Atoll](https://github.com/Ebullioscopic/Atoll)**, which the setup tour can check for you.
=======
- **Daily greeting:** the Manager window opens with a short, playful hello and summary of your day, written on-device by Apple Intelligence (or built from your notes and calendar without it).
- **Notes that connect:** `[[note links]]` with backlinks, a daily note, templates, version history, Touch ID locks, attachments, and Siri and Shortcuts actions.
- **macOS 27 ready:** the setup tour names the permission the way your Mac does: Device Control and Data Access (27.0 to 27.2) or System & App Protection Override (27.3 and later), with steps for each.
- **Capture selected text:** select text in any app and press ⌃⌥C to append it to your quick note. This is the only feature that needs Accessibility access, and the setup tour walks you through it, including dragging SwiftNote into the list.
- **Widgets and Control Center** (opt-in build): Quick Note, Tasks, Pinned Notes, Recent Notes, Daily Brief and Writing Stats widgets, plus New Note, Dictate and Today's Note controls.
- **Dictation live activity in [Atoll](https://github.com/Ebullioscopic/Atoll):** a live spectrum and timer while you speak, "Transcribing" while the text is made, then "Added to your note". The setup tour can check for Atoll for you.
>>>>>>> origin/main
- **Guided setup:** a Raycast-style tour with a sidebar, live permission status, a widget check and an Atoll check.
- **Liquid Glass design:** adjustable glass opacity, custom accent colours and an optional accent tint.
- **Custom keybinds:** change every shortcut, or turn global keybinds off.
- **Backups:** notes autosave and are mirrored to a Desktop folder.
- **Automatic updates** via [Sparkle](https://sparkle-project.org).

## 💻 Requirements

- macOS 27 or later
- Apple Intelligence features need a Mac that supports them (everything else works without them)

## 📦 Installation

### <img src="./docs/icons/homebrew.svg" alt="" width="22" height="22" /> Option 1: Homebrew (recommended)

[Homebrew](https://brew.sh) is the package manager for macOS. If you already use it, this is the quickest way to install and update SwiftNote. Open **Terminal** and run the following.

**1. Add the SwiftNote tap** (a tap is a small repository Homebrew reads to find the app):

```sh
brew tap TheShadowNinjaGMD/swiftnote
```

**2. Install the app:**

```sh
brew install --cask swiftnote
```

Prefer a single command? This taps and installs in one go:

```sh
brew install --cask TheShadowNinjaGMD/swiftnote/swiftnote
```

#### 🔧 Managing SwiftNote with Homebrew

| Task                          | Command                                  |
| ----------------------------- | ---------------------------------------- |
| Update SwiftNote              | `brew upgrade --cask swiftnote`          |
| Uninstall                     | `brew uninstall --cask swiftnote`        |
| Uninstall and remove settings | `brew uninstall --zap --cask swiftnote`  |
| Remove the tap                | `brew untap TheShadowNinjaGMD/swiftnote` |

> [!NOTE]
> SwiftNote also updates itself with Sparkle, so `brew upgrade` is optional. Uninstalling never deletes your notes.

> [!TIP]
> The cask removes the macOS quarantine flag after install, since SwiftNote isn't notarised yet. If macOS shows an "unidentified developer" warning after a Homebrew install, follow the manual steps below to approve the app.

### ⌨️ Option 2: curl

Downloads the latest release, checks its checksum, installs it into Applications and removes the macOS quarantine flag. [Read the script](install.sh) first if you like.

```sh
curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash
```

Install a specific version or uninstall (your notes are kept):

```sh
curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash -s -- --version 1.2.2
curl -fsSL https://theshadowninjagmd.github.io/SwiftNote/install.sh | bash -s -- --uninstall
```

### 🖱️ Option 3: Manual

1. Download `SwiftNote-<version>.dmg` or `SwiftNote-<version>.zip` from the [latest release](https://github.com/TheShadowNinjaGMD/SwiftNote/releases/latest) page.
2. Open the `.dmg` and drag **SwiftNote** into **Applications**, or unzip the `.zip` and move **SwiftNote.app** there.
3. Open SwiftNote. If macOS blocks it with a privacy warning:
   1. Go to **System Settings > Privacy & Security** and scroll down.
   2. Click **Open Anyway** next to SwiftNote.
   3. Open the app again and confirm.

## 🔗 Automation

| What | How |
| --- | --- |
| Open a new note | `open swiftnote://new` |
| Start dictating | `open swiftnote://dictate` |
| Open the manager | `open swiftnote://manager` |
| Shortcuts and Siri | **Add to Quick Note**, **New Sticky Note**, **Read Quick Note** |

AI assistants and search engines can read [`llms.txt`](https://theshadowninjagmd.github.io/SwiftNote/llms.txt) for a plain-text summary of the app.

## 🗂️ Your data

Notes are plain files stored on your Mac:

| Location                                   | Purpose                  |
| ------------------------------------------ | ------------------------ |
| `~/Library/Application Support/SwiftNote/` | Primary notes storage    |
| `~/Desktop/Swiftnote`                      | Automatic mirror (backup) |

## 🛠️ Building from source

Want to build it yourself? See [BUILDING.md](BUILDING.md).

## ⭐ Support the project

SwiftNote is free and made by one person. If it helps you:

- ⭐ [**Star the repo**](https://github.com/TheShadowNinjaGMD/SwiftNote) so other Mac users can find it.
- 👀 [**Watch**](https://github.com/TheShadowNinjaGMD/SwiftNote/subscription) ▸ *Custom* ▸ *Releases* to hear about new versions.
- 🍴 [**Fork**](https://github.com/TheShadowNinjaGMD/SwiftNote/fork) it to make it yours, and send a pull request if you improve it ([how to contribute](CONTRIBUTING.md)).
- 💬 Tell a friend, or share it in [Discussions](https://github.com/TheShadowNinjaGMD/SwiftNote/discussions).

## 💬 Issues and feedback

Found a bug or have an idea? [Open an issue on GitHub](https://github.com/TheShadowNinjaGMD/SwiftNote/issues).

## <img src="./docs/icons/privacy-hand.svg" alt="" width="18" height="22" /> Privacy

We value your privacy. SwiftNote **does not collect, track, or transmit any user data**. Your notes stay on your computer. The only network activity is the update check and, if you choose, downloading a Whisper dictation model.

## ⚠️ Disclaimer

> [!IMPORTANT]
> **Independent open-source project.** SwiftNote is a free, community-built app provided as is, without warranty. Please keep your own backups of important notes.

All product names, logos and brands are the property of their respective owners.
## License

MIT. See [LICENSE](LICENSE).

## Notarising and demo

- `./notarize.sh dist/SwiftNote-<version>.dmg` notarises and staples a build (needs a paid Developer ID and a saved `notarytool` profile). `release.sh` runs it when `NOTARY_PROFILE` is set.
- `tools/record-demo.sh` records the screen and writes `docs/demo.gif`.
- `swift test` runs the logic tests in `Tests/`.

<!-- more-projects:begin -->
## Check Out My Other Projects

| Project | Type |
|---|---|
| [Timely.app](https://github.com/TheShadowNinjaGMD/Timely.app) | Web app |
| [cobra-chess](https://github.com/TheShadowNinjaGMD/cobra-chess) | Chess tool |
| [Focus-Shade](https://github.com/TheShadowNinjaGMD/Focus-Shade) | macOS app |
| [remindersmenubar](https://github.com/TheShadowNinjaGMD/remindersmenubar) | macOS app |
| [All projects](https://theshadowninjagmd.github.io/) | Portfolio |
<!-- more-projects:end -->

//
//  FolderSync.swift
//  SwiftNote — two-way sync through a folder that iCloud Drive (or Dropbox, Syncthing…) copies between Macs.
//  Works with a free Apple ID: there is no CloudKit involved. Each note is a .md file in
//  ~/Desktop/<your folder>/Sync, with its id and edit time in the front matter. Edit a file in any editor and
//  the app picks it up; edit a note in the app and the file changes. The newer edit wins.
//

import Foundation
import AppKit
import CryptoKit

<<<<<<< HEAD
// MARK: - The decision rules (no files, no UI, so they are easy to test)
enum FolderSyncAction: Equatable {
    case writeFile      // the app's copy is newer or the file is missing
    case pullFile       // the file is newer
    case addLocal       // a file the app doesn't have yet
    case deleteFile     // deleted in the app since the last sync
    case deleteLocal    // deleted in the folder since the last sync
    case nothing
}

enum FolderSyncPlanner {
    /// Edits closer together than this count as the same edit (file times lose some precision).
    static let tolerance: TimeInterval = 1.0

    /// `local` and `files` map an id to its last edit time. `known` is what the last sync left behind.
    static func plan(local: [String: Date], files: [String: Date], known: [String: Date]) -> [String: FolderSyncAction] {
        var out: [String: FolderSyncAction] = [:]
        for id in Set(local.keys).union(files.keys) {
            switch (local[id], files[id], known[id]) {
            case let (l?, f?, _):
                if f.timeIntervalSince(l) > tolerance { out[id] = .pullFile }
                else if l.timeIntervalSince(f) > tolerance { out[id] = .writeFile }
                else { out[id] = .nothing }
            case let (l?, nil, k?):
                // Was synced before, and the file is gone. Delete the note only if it wasn't edited since.
                out[id] = l.timeIntervalSince(k) <= tolerance ? .deleteLocal : .writeFile
            case (_?, nil, nil):
                out[id] = .writeFile
            case let (nil, f?, k?):
                out[id] = f.timeIntervalSince(k) <= tolerance ? .deleteFile : .addLocal
            case (nil, _?, nil):
                out[id] = .addLocal
            default:
                break
            }
        }
        return out
    }

    /// True when so many notes would be deleted at once that something is probably wrong (a folder that didn't load).
    static func looksLikeMassDelete(deleting: Int, tracked: Int) -> Bool {
        deleting >= 3 && deleting * 2 > tracked
    }
}

=======
>>>>>>> origin/main
// MARK: - The syncer
@MainActor
final class FolderSync: ObservableObject {
    static let shared = FolderSync()
    static let quickID = "quick-note"

    @Published private(set) var status = "Off"
<<<<<<< HEAD
=======
    /// The last things sync did, newest first. Shown in Settings ▸ Backup & Saves ▸ Sync log.
    @Published private(set) var log: [LogLine] = FolderSync.loadLog()

    struct LogLine: Codable, Identifiable, Equatable {
        var id = UUID()
        var date: Date
        var text: String
    }
    private static var logFile: URL { AppPaths.appSupport.appendingPathComponent("foldersync-log.json") }
    private static func loadLog() -> [LogLine] {
        guard let data = try? Data(contentsOf: logFile) else { return [] }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([LogLine].self, from: data)) ?? []
    }
    private func record(_ lines: [String]) {
        guard !lines.isEmpty else { return }
        let now = Date()
        log = Array((lines.reversed().map { LogLine(date: now, text: $0) } + log).prefix(200))
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(log) { try? data.write(to: Self.logFile, options: .atomic) }
    }
    func clearLog() { log = []; try? FileManager.default.removeItem(at: Self.logFile) }
    private func title(of id: String) -> String {
        if id == Self.quickID { return "Quick Note" }
        guard let uuid = UUID(uuidString: id), let n = NoteManager.shared.note(uuid) else { return "a note" }
        return "“\(n.title)”"
    }
>>>>>>> origin/main

    private struct Entry: Codable { var modified: Date; var hash: String }
    private struct Saved: Codable { var entries: [String: Entry] = [:] }

    private var saved = FolderSync.loadSaved()
    private var timer: Timer?
    private var observer: NSObjectProtocol?
    private var running = false

    private static var stateFile: URL { AppPaths.appSupport.appendingPathComponent("foldersync-state.json") }
    private static func loadSaved() -> Saved {
        guard let data = try? Data(contentsOf: stateFile), let s = try? JSONDecoder().decode(Saved.self, from: data) else { return Saved() }
        return s
    }
    private func persist() { if let d = try? JSONEncoder().encode(saved) { try? d.write(to: Self.stateFile, options: .atomic) } }

    var folder: URL { BackupManager.shared.desktopFolderURL.appendingPathComponent("Sync", isDirectory: true) }

    // MARK: Start / stop
    func refresh() {
        timer?.invalidate(); timer = nil
        if let observer { NotificationCenter.default.removeObserver(observer); self.observer = nil }
        guard AppSettings.shared.folderSyncEnabled else { status = "Off"; return }
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sync() }
        }
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.sync() }
        }
        sync()
    }

    func showInFinder() {
        AppPaths.ensure(folder)
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    // MARK: One pass
    private struct FileItem { var url: URL; var parsed: ParsedMarkdownNote; var modified: Date; var id: String }

    func sync(manual: Bool = false) {
        guard !running, AppSettings.shared.folderSyncEnabled else { return }
        running = true
        defer { running = false }
        let fm = FileManager.default
        guard AppPaths.ensure(folder) else {
            status = "Couldn't open the sync folder. Allow Desktop access in System Settings ▸ Privacy & Security ▸ Files & Folders."
            return
        }
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else {
            status = "Couldn't read the sync folder"
            return
        }
        let manager = NoteManager.shared

<<<<<<< HEAD
        // 1. Read the folder. Files iCloud hasn't downloaded show up as hidden ".name.md.icloud" placeholders: ask for them and move on.
        var pending = 0
=======
        // 1. Read the folder. Files iCloud hasn't downloaded show up as hidden ".name.md.icloud" placeholders, and newer
        //    macOS keeps "dataless" files under their real names. Ask for them and move on. A file that is empty or was
        //    written a second ago may still be arriving, so it waits for the next pass too.
        var pending = 0
        var lines: [String] = []
>>>>>>> origin/main
        var items: [String: FileItem] = [:]
        var extras: [FileItem] = []          // a second file with an id already seen (an iCloud conflict copy)
        var adopt: [URL: ParsedMarkdownNote] = [:]   // files with no id yet
        for name in names.sorted() {
            if name.hasPrefix("."), name.hasSuffix(".icloud") {
                let real = String(name.dropFirst().dropLast(".icloud".count))
                try? fm.startDownloadingUbiquitousItem(at: folder.appendingPathComponent(real))
                pending += 1
                continue
            }
            guard !name.hasPrefix("."), name.lowercased().hasSuffix(".md") else { continue }
            let url = folder.appendingPathComponent(name)
<<<<<<< HEAD
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let parsed = MarkdownNotes.parse(fileName: name, contents: text)
            let mtime = (try? fm.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? Date()
=======
            let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]
            let values = try? url.resourceValues(forKeys: keys)
            if values?.isUbiquitousItem == true, let downloading = values?.ubiquitousItemDownloadingStatus, downloading != .current {
                try? fm.startDownloadingUbiquitousItem(at: url)
                pending += 1
                continue
            }
            let mtime = values?.contentModificationDate ?? Date()
            guard FolderSyncPlanner.isSettled(modified: mtime, size: values?.fileSize ?? 0, now: Date()) else { pending += 1; continue }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { pending += 1; continue }
            let parsed = MarkdownNotes.parse(fileName: name, contents: text)
>>>>>>> origin/main
            guard let id = parsed.id, !id.isEmpty else { adopt[url] = parsed; continue }
            let item = FileItem(url: url, parsed: parsed, modified: parsed.modified ?? mtime, id: id)
            if let first = items[id] {
                if item.modified > first.modified { extras.append(first); items[id] = item } else { extras.append(item) }
            } else {
                items[id] = item
            }
        }

        // 2. Files with no id and conflict copies become new notes, and get an id written into them.
<<<<<<< HEAD
        for (url, parsed) in adopt { adoptFile(url, parsed, title: parsed.title, into: &items) }
        for extra in extras { adoptFile(extra.url, extra.parsed, title: extra.parsed.title + " (conflict)", into: &items) }

        // 3. Decide.
        var local: [String: Date] = [:]
        for n in manager.notes {
=======
        for (url, parsed) in adopt { adoptFile(url, parsed, title: parsed.title, into: &items); lines.append("Added a note from the file \(url.lastPathComponent)") }
        for extra in extras { adoptFile(extra.url, extra.parsed, title: extra.parsed.title + " (conflict)", into: &items); lines.append("Kept a conflict copy: \(extra.url.lastPathComponent)") }

        // 3. Decide.
        // Locked notes never become plain files. Locking a note moves its old file to the Trash.
        let shareable = manager.shareableNotes
        var local: [String: Date] = [:]
        for n in shareable {
>>>>>>> origin/main
            var date = n.modifiedDate
            // A pin, tag or colour change doesn't touch modifiedDate. Notice it by its content and bump the date.
            if let entry = saved.entries[n.id.uuidString], entry.hash != Self.hash(of: n), abs(entry.modified.timeIntervalSince(date)) <= FolderSyncPlanner.tolerance,
               let i = manager.notes.firstIndex(where: { $0.id == n.id }) {
                manager.notes[i].modifiedDate = Date()
                date = manager.notes[i].modifiedDate
            }
            local[n.id.uuidString] = date
        }
        if !manager.noteText.trimmed().isEmpty || saved.entries[Self.quickID] != nil { local[Self.quickID] = quickModified() }
        var fileTimes: [String: Date] = [:]
        for (id, item) in items { fileTimes[id] = item.modified }
        let known = saved.entries.mapValues { $0.modified }
<<<<<<< HEAD
        let actions = FolderSyncPlanner.plan(local: local, files: fileTimes, known: known)
=======
        let actions = FolderSyncPlanner.plan(local: local, files: fileTimes, known: known, someFilesUnread: pending > 0)
>>>>>>> origin/main

        let deleting = actions.values.filter { $0 == .deleteLocal || $0 == .deleteFile }.count
        if FolderSyncPlanner.looksLikeMassDelete(deleting: deleting, tracked: saved.entries.count) {
            status = "Paused: \(deleting) notes would be deleted at once. Check the Sync folder, then press Sync now."
<<<<<<< HEAD
=======
            record(["Paused: \(deleting) notes would have been deleted at once"])
>>>>>>> origin/main
            if manual { ToastCenter.shared.show("Sync paused: that would delete \(deleting) notes") }
            return
        }

        // 4. Apply.
        var changed = 0
        var taken = Set(items.values.map { $0.url.deletingPathExtension().lastPathComponent })
        for (id, action) in actions {
            switch action {
            case .nothing: break
            case .writeFile:
                writeFile(id: id, existing: items[id]?.url, taken: &taken); changed += 1
<<<<<<< HEAD
            case .pullFile:
                if let item = items[id] { pull(item); changed += 1 }
            case .addLocal:
                if let item = items[id] { pull(item); changed += 1 }
            case .deleteFile:
                if let item = items[id] { try? fm.trashItem(at: item.url, resultingItemURL: nil); saved.entries[id] = nil; changed += 1 }
            case .deleteLocal:
=======
                lines.append("Wrote \(title(of: id)) to the folder")
            case .pullFile:
                if let item = items[id] { lines.append("Updated \(item.parsed.title.isEmpty ? "a note" : "“\(item.parsed.title)”") from its file"); pull(item); changed += 1 }
            case .addLocal:
                if let item = items[id] { pull(item); changed += 1; lines.append("Added “\(item.parsed.title)” from the folder") }
            case .deleteFile:
                if let item = items[id] {
                    try? fm.trashItem(at: item.url, resultingItemURL: nil); saved.entries[id] = nil; changed += 1
                    lines.append("Moved the file for “\(item.parsed.title)” to the Trash (note deleted or locked)")
                }
            case .deleteLocal:
                lines.append("Deleted \(title(of: id)) because its file was removed")
>>>>>>> origin/main
                if id != Self.quickID, let uuid = UUID(uuidString: id) { manager.deleteNote(uuid) }
                saved.entries[id] = nil
                changed += 1
            }
        }

        // 5. Remember what both sides look like now.
<<<<<<< HEAD
        for n in manager.notes { saved.entries[n.id.uuidString] = Entry(modified: n.modifiedDate, hash: Self.hash(of: n)) }
        if !manager.noteText.trimmed().isEmpty { saved.entries[Self.quickID] = Entry(modified: quickModified(), hash: Self.sha(manager.noteText)) }
        let alive = Set(manager.notes.map { $0.id.uuidString }).union([Self.quickID])
        for id in Array(saved.entries.keys) where !alive.contains(id) && items[id] == nil { saved.entries[id] = nil }
        persist()
=======
        for n in manager.shareableNotes { saved.entries[n.id.uuidString] = Entry(modified: n.modifiedDate, hash: Self.hash(of: n)) }
        if !manager.noteText.trimmed().isEmpty { saved.entries[Self.quickID] = Entry(modified: quickModified(), hash: Self.sha(manager.noteText)) }
        let alive = Set(manager.shareableNotes.map { $0.id.uuidString }).union([Self.quickID])
        for id in Array(saved.entries.keys) where !alive.contains(id) && items[id] == nil { saved.entries[id] = nil }
        persist()
        if pending > 0 { lines.append("Waiting for \(pending) file\(pending == 1 ? "" : "s") that \(pending == 1 ? "is" : "are") still downloading or being saved") }
        record(lines)
>>>>>>> origin/main
        if changed > 0 { manager.writeNow() }

        let time = Date().formatted(date: .omitted, time: .shortened)
        status = pending > 0 ? "Waiting for iCloud to download \(pending) file\(pending == 1 ? "" : "s")…"
                             : "Synced at \(time)" + (changed > 0 ? " (\(changed) changed)" : "")
        if manual { ToastCenter.shared.show(changed > 0 ? "Synced \(changed) changes" : "Already in sync") }
    }

    // MARK: Pieces
    private func adoptFile(_ url: URL, _ parsed: ParsedMarkdownNote, title: String, into items: inout [String: FileItem]) {
        let manager = NoteManager.shared
        let id = manager.addNote(title: title, text: parsed.text)
        let modified = Date()
        if let i = manager.notes.firstIndex(where: { $0.id == id }) {
            manager.notes[i].tags = parsed.tags
            manager.notes[i].isPinned = parsed.isPinned
            if let c = parsed.colorIndex { manager.notes[i].colorIndex = c }
            manager.notes[i].modifiedDate = modified
        }
        guard let note = manager.note(id) else { return }
        let body = MarkdownNotes.render(title: note.title, text: note.text, tags: note.tags, isPinned: note.isPinned,
                                        id: id.uuidString, modified: modified, colorIndex: note.colorIndex)
        try? body.write(to: url, atomically: true, encoding: .utf8)
        items[id.uuidString] = FileItem(url: url, parsed: parsed, modified: modified, id: id.uuidString)
    }

    private func writeFile(id: String, existing: URL?, taken: inout Set<String>) {
        let manager = NoteManager.shared
        let body: String
        let name: String
        if id == Self.quickID {
            body = MarkdownNotes.render(title: "Quick Note", text: manager.noteText, tags: [], isPinned: false,
                                        id: id, modified: quickModified())
            name = "Quick Note"
        } else {
            guard let uuid = UUID(uuidString: id), let n = manager.note(uuid) else { return }
            body = MarkdownNotes.render(title: n.title, text: n.text, tags: n.tags, isPinned: n.isPinned,
                                        id: id, modified: n.modifiedDate, colorIndex: n.colorIndex)
            name = MarkdownNotes.uniqueName(MarkdownNotes.fileName(for: n.title), taken: taken)
        }
        let url = existing ?? folder.appendingPathComponent(name + ".md")
        taken.insert(url.deletingPathExtension().lastPathComponent)
        try? body.write(to: url, atomically: true, encoding: .utf8)
    }

    private func pull(_ item: FileItem) {
        let manager = NoteManager.shared
        let p = item.parsed
        if item.id == Self.quickID {
            manager.noteText = p.text
            // Record it now, so the next pass sees the file's own edit time and the two Macs don't keep re-pulling each other.
            saved.entries[Self.quickID] = Entry(modified: item.modified, hash: Self.sha(p.text))
            return
        }
        guard let uuid = UUID(uuidString: item.id) else { return }
        if let i = manager.notes.firstIndex(where: { $0.id == uuid }) {
<<<<<<< HEAD
=======
            // Keep what the sync is about to overwrite, so a bad sync can be undone from Version history.
            VersionStore.shared.snapshot(id: uuid, title: manager.notes[i].title, text: manager.notes[i].text, reason: "Before sync")
>>>>>>> origin/main
            manager.notes[i].title = p.title
            manager.notes[i].text = p.text
            manager.notes[i].tags = p.tags
            manager.notes[i].isPinned = p.isPinned
            if let c = p.colorIndex { manager.notes[i].colorIndex = c }
            manager.notes[i].modifiedDate = item.modified
        } else {
            let note = StickyNote(id: uuid, title: p.title, text: p.text, colorIndex: p.colorIndex ?? 0,
                                  createdDate: item.modified, modifiedDate: item.modified, isPinned: p.isPinned, tags: p.tags,
                                  addedToCalendar: nil, addedToReminders: nil)
            manager.notes.insert(note, at: 0)
        }
    }

    /// The quick note has no edit time of its own, so remember when its text last changed.
    private func quickModified() -> Date {
        let text = NoteManager.shared.noteText
        if let entry = saved.entries[Self.quickID], entry.hash == Self.sha(text) { return entry.modified }
        return Date()
    }

    private static func sha(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
    private static func hash(of n: StickyNote) -> String {
        sha([n.title, n.text, String(n.colorIndex), n.isPinned ? "1" : "0", n.tags.joined(separator: "\u{1}")].joined(separator: "\u{0}"))
    }
}

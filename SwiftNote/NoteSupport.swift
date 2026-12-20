//
//  NoteSupport.swift
//  SwiftNote — what the new note features need from the note store: links, the daily note, templates,
//  and a way for other windows to ask the Manager to show a note.
//

import Foundation
import AppKit

/// Lets any part of the app ask the Manager to show a note (a link was clicked, Spotlight, the daily note…).
@MainActor
final class NoteNavigator: ObservableObject {
    static let shared = NoteNavigator()
    @Published var requested: UUID?
    /// Where the caret should start in a note that was just made from a template.
    var cursorHints: [UUID: Int] = [:]
}

@MainActor
extension NoteManager {
    // MARK: Links
    /// Notes as link logic sees them. Locked notes stay out, so they never appear in backlinks or suggestions.
    func linkTargets() -> [NoteLinkTarget] {
        notes.filter { !$0.locked }
            .map { NoteLinkTarget(id: $0.id, title: $0.title, text: $0.text, modified: $0.modifiedDate) }
    }

    func backlinks(for id: UUID) -> [Backlink] {
        let targets = linkTargets()
        guard let me = targets.first(where: { $0.id == id }) else { return [] }
        return NoteLinks.backlinks(to: me, in: targets)
    }

    func resolveLink(_ title: String) -> UUID? { NoteLinks.resolve(title, in: linkTargets()) }

    /// Shows a note in the Manager.
    func openNote(id: UUID) {
        Windows.manager.show()
        NoteNavigator.shared.requested = id
    }

    /// Follows `[[title]]`. A link to a note that doesn't exist yet makes the note, like most linked-notes apps do.
    func openNote(titled title: String, createIfMissing: Bool = true) {
        if let id = resolveLink(title) { openNote(id: id); return }
        guard createIfMissing else { return }
        let clean = NoteLinks.linkSafe(title)
        guard !clean.isEmpty else { return }
        let id = addNote(title: clean, text: "")
        writeNow()
        ToastCenter.shared.show("Created “\(clean)”")
        openNote(id: id)
    }

    /// After a title changes, points `[[old title]]` links in other notes at the new title.
    func propagateRename(of id: UUID, from old: String) {
        guard let note = note(id), old != note.title,
              !old.trimmed().isEmpty, !note.title.trimmed().isEmpty else { return }
        let new = note.title
        var changed = 0
        for i in notes.indices where notes[i].id != id {
            let updated = NoteLinks.renaming(notes[i].text, from: old, to: new)
            if updated != notes[i].text {
                notes[i].text = updated
                notes[i].modifiedDate = Date()
                changed += 1
            }
        }
        let quick = NoteLinks.renaming(noteText, from: old, to: new)
        if quick != noteText { noteText = quick; changed += 1 }
        if changed > 0 { ToastCenter.shared.show("Updated links in \(changed) note\(changed == 1 ? "" : "s")") }
    }

    // MARK: Templates and the daily note
    func templates() -> [NoteTemplate] {
        TemplateEngine.all(user: TemplateEngine.decodeUser(AppSettings.shared.userTemplatesJSON))
    }

    @discardableResult
    func addNote(from template: NoteTemplate, title: String, now: Date = Date()) -> UUID {
        let result = TemplateEngine.expand(template.body, title: title, now: now)
        let id = addNote(title: title, text: result.text)
        NoteNavigator.shared.cursorHints[id] = result.cursor
        writeNow()
        return id
    }

    /// Opens the note titled with today's date, making it from the daily template the first time.
    func openDailyNote(now: Date = Date()) {
        let settings = AppSettings.shared
        let title = TemplateEngine.dailyTitle(now: now, format: settings.dailyNoteFormat)
        if let existing = notes.first(where: { NoteLinks.key($0.title) == NoteLinks.key(title) }) {
            openNote(id: existing.id)
            return
        }
        let all = templates()
        let template = all.first { $0.id == settings.dailyNoteTemplateID } ?? TemplateEngine.builtIns[0]
        openNote(id: addNote(from: template, title: title, now: now))
    }
}

// MARK: - Clicks on [[links]] and attachment links in the editor
enum NoteLinkRouter {
    /// A `swiftnote://note?title=…` URL for a link, used as the text attribute that makes it clickable.
    static func url(forTitle title: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "swiftnote"
        parts.host = "note"
        parts.queryItems = [URLQueryItem(name: "title", value: title)]
        return parts.url
    }

    @MainActor
    static func open(_ url: URL) -> Bool {
        if url.scheme == AttachmentRefs.scheme {
            let raw = url.absoluteString.dropFirst(AttachmentRefs.prefix.count)
            AttachmentStore.open(String(raw).removingPercentEncoding ?? String(raw))
            return true
        }
        guard url.scheme == "swiftnote", url.host == "note",
              let title = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "title" })?.value
        else { return false }
        NoteManager.shared.openNote(titled: title)
        return true
    }
}

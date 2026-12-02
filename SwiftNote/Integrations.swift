import AppIntents
import AppKit
import CoreSpotlight
import Foundation
import UniformTypeIdentifiers
#if canImport(WidgetKit)
import WidgetKit
#endif

//
//  SwiftNote — ways for the rest of the Mac (and AI agents) to find and use your notes:
//    • swiftnote:// links, used by the widget and the Control Center controls
//    • Spotlight indexing of sticky notes (local to this Mac, can be turned off)
//    • Shortcuts / Siri actions: add to the quick note, make a sticky note, read the quick note
//    • the snapshot that widgets read (see SharedSnapshot.swift)
//

@MainActor
enum Integrations {
    private static var lastPublish = Date.distantPast
    private static var pending: Task<Void, Never>?

    /// Call at launch.
    static func start() {
        publish(force: true)
        reindexSpotlight()
    }

    // MARK: Links

    /// swiftnote://new, swiftnote://dictate, swiftnote://manager
    static func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "swiftnote" else { return }
        switch url.host?.lowercased() {
        case "dictate":
            PanelController.shared.show()
            DictationManager.shared.start()
        case "manager":
            Windows.manager.show()
        default:
            PanelController.shared.show()
        }
    }

    /// Opens the manager when the user picks a note in Spotlight.
    static func handle(activity: NSUserActivity) -> Bool {
        guard activity.activityType == CSSearchableItemActionType else { return false }
        Windows.manager.show()
        return true
    }

    // MARK: Widgets

    /// Writes the snapshot widgets read, at most every few seconds.
    static func publish(force: Bool = false) {
        guard SharedStore.isConfigured else { return }
        if !force, Date().timeIntervalSince(lastPublish) < 5 {
            if pending == nil {
                pending = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    pending = nil
                    publish(force: true)
                }
            }
            return
        }
        lastPublish = Date()
        let manager = NoteManager.shared
        let text = manager.noteText.trimmed()
        SharedStore.save(NoteSnapshot(preview: String(text.prefix(280)),
                                      words: text.wordCountValue,
                                      stickies: manager.notes.count,
                                      secondsInApp: UsageTracker.shared.totalSeconds,
                                      updated: Date()))
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    // MARK: Spotlight

    private static let domain = "com.anaypatro.SwiftNote.notes"
    private static var indexTask: Task<Void, Never>?

    /// Re-indexes sticky notes (title and the start of the text) so Spotlight and Siri can find them.
    static func reindexSpotlight() {
        indexTask?.cancel()
        let enabled = AppSettings.shared.spotlightIndexing
        let notes = NoteManager.shared.notes
        indexTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            let index = CSSearchableIndex.default()
            try? await index.deleteSearchableItems(withDomainIdentifiers: [domain])
            guard enabled else { return }
            let items: [CSSearchableItem] = notes.map { note in
                let attributes = CSSearchableItemAttributeSet(contentType: .text)
                attributes.title = note.title.isEmpty ? "Untitled note" : note.title
                attributes.contentDescription = String(note.text.prefix(200))
                attributes.keywords = note.tags + ["SwiftNote", "note"]
                attributes.contentModificationDate = note.modifiedDate
                return CSSearchableItem(uniqueIdentifier: note.id.uuidString, domainIdentifier: domain, attributeSet: attributes)
            }
            guard !items.isEmpty else { return }
            try? await index.indexSearchableItems(items)
        }
    }
}

// MARK: - Shortcuts and Siri

struct AddToQuickNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to Quick Note"
    static let description = IntentDescription("Adds a line of text to the end of your SwiftNote quick note.")

    @Parameter(title: "Text")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = NoteManager.shared
        let line = text.trimmed()
        guard !line.isEmpty else { return .result() }
        manager.noteText = manager.noteText.trimmed().isEmpty ? line : manager.noteText + "\n" + line
        manager.writeNow()
        return .result()
    }
}

struct NewStickyNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "New Sticky Note"
    static let description = IntentDescription("Creates a sticky note in SwiftNote.")

    @Parameter(title: "Title")
    var noteTitle: String

    @Parameter(title: "Text", default: "")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = NoteManager.shared
        _ = manager.addNote(title: noteTitle.trimmed().isEmpty ? "Note" : noteTitle.trimmed(), text: text)
        manager.writeNow()
        return .result()
    }
}

struct ReadQuickNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "Read Quick Note"
    static let description = IntentDescription("Returns the text of your SwiftNote quick note.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: NoteManager.shared.noteText)
    }
}

struct SwiftNoteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddToQuickNoteIntent(),
                    phrases: ["Add to \(.applicationName)", "Add to my \(.applicationName) quick note"],
                    shortTitle: "Add to Quick Note", systemImageName: "square.and.pencil")
        AppShortcut(intent: NewStickyNoteIntent(),
                    phrases: ["New sticky note in \(.applicationName)"],
                    shortTitle: "New Sticky Note", systemImageName: "note.text.badge.plus")
        AppShortcut(intent: ReadQuickNoteIntent(),
                    phrases: ["Read my \(.applicationName) quick note"],
                    shortTitle: "Read Quick Note", systemImageName: "text.alignleft")
    }
}

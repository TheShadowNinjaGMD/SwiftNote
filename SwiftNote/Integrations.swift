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
        // Tasks ticked in the Tasks widget are written to a small file; pick them up every few seconds.
        guard SharedStore.isConfigured else { return }
        Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { _ in
            Task { @MainActor in if applyWidgetCompletions() { publish(force: true) } }
        }
    }

    /// Checks off tasks that were ticked in the widget. Returns true when a note changed.
    @discardableResult
    static func applyWidgetCompletions() -> Bool {
        let ticked = SharedStore.takeCompletions()
        guard !ticked.isEmpty else { return false }
        let manager = NoteManager.shared
        var changed = false
        for task in ticked {
            for note in manager.shareableNotes.sorted(by: { $0.modifiedDate > $1.modifiedDate }) {
                guard let updated = MarkdownEdit.completeTask(task, in: note.text),
                      let i = manager.notes.firstIndex(where: { $0.id == note.id }) else { continue }
                manager.notes[i].text = updated
                manager.notes[i].modifiedDate = Date()
                changed = true
                break
            }
        }
        return changed
    }

    // MARK: Links

    /// swiftnote://new, swiftnote://dictate, swiftnote://manager, swiftnote://daily, swiftnote://note?title=…
    static func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "swiftnote" else { return }
        switch url.host?.lowercased() {
        case "dictate":
            PanelController.shared.show()
            DictationManager.shared.start()
        case "manager":
            Windows.manager.show()
        case "daily":
            NoteManager.shared.openDailyNote()
        case "sticky":
            NoteManager.shared.openNote(id: NoteManager.shared.addNote(title: ""))
        case "search", "tasks":
            Windows.manager.show()
        case "note":
            if !NoteLinkRouter.open(url) { Windows.manager.show() }
        default:
            PanelController.shared.show()
        }
    }

    /// Opens the manager when the user picks a note in Spotlight.
    static func handle(activity: NSUserActivity) -> Bool {
        guard activity.activityType == CSSearchableItemActionType else { return false }
        // Open the note that was picked, not just the window.
        if let raw = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String, let id = UUID(uuidString: raw) {
            NoteManager.shared.openNote(id: id)
        } else {
            Windows.manager.show()
        }
        return true
    }

    // MARK: Widgets

    /// Writes the snapshot widgets read, at most every few seconds.
    static func publish(force: Bool = false) {
        guard SharedStore.isConfigured else { return }
        if !force, Date().timeIntervalSince(lastPublish) < 5 {
            if pending == nil {
                pending = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(5))
                    pending = nil
                    publish(force: true)
                }
            }
            return
        }
        lastPublish = Date()
        let manager = NoteManager.shared
        let text = manager.noteText.trimmed()
        // Only unlocked notes go to widgets: a widget can sit on a desktop that other people see.
        _ = applyWidgetCompletions()
        let open = manager.shareableNotes.sorted { $0.modifiedDate > $1.modifiedDate }
        var tasks: [String] = []
        for note in open.prefix(40) {
            tasks += TaskExtractor.extract(from: note.text)
            if tasks.count >= 12 { break }
        }
        func title(_ n: StickyNote) -> String { n.title.trimmed().isEmpty ? "Untitled" : n.title.trimmed() }
        var snapshot = NoteSnapshot(preview: String(text.prefix(280)),
                                    words: text.wordCountValue,
                                    stickies: manager.notes.count,
                                    secondsInApp: UsageTracker.shared.totalSeconds,
                                    updated: Date())
        snapshot.tasks = Array(tasks.prefix(8))
        snapshot.pinned = open.filter { $0.isPinned }.prefix(6).map(title)
        snapshot.recent = open.prefix(6).map(title)
        var countdowns: [CountdownItem] = []
        for note in open.prefix(30) {
            if let found = DateSniffer.find(in: note.text) { countdowns.append(CountdownItem(title: title(note), date: found.date)) }
        }
        snapshot.countdowns = Array(countdowns.sorted { $0.date < $1.date }.prefix(3))
        let settings = AppSettings.shared
        if settings.dailyBriefEnabled, settings.briefCacheKey == BriefWriter.cacheKey(now: Date()),
           let data = settings.briefCacheJSON.data(using: .utf8),
           let brief = try? JSONDecoder().decode(BriefText.self, from: data) {
            snapshot.greeting = brief.greeting
            snapshot.summary = brief.summary
        }
        SharedStore.save(snapshot)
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
        let notes = NoteManager.shared.shareableNotes   // locked notes stay out of Spotlight
        indexTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1500))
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
        NoteManager.shared.appendLine(text)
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

// MARK: - Notes as Shortcuts and Siri entities
/// A sticky note, as Shortcuts sees it. Locked notes are never offered.
struct NoteEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Note")
    static let defaultQuery = NoteEntityQuery()

    var id: UUID

    @Property(title: "Title")
    var title: String

    init(id: UUID, title: String) {
        self.id = id
        self.title = title
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: LocalizedStringResource(stringLiteral: title.isEmpty ? "Untitled" : title))
    }
}

struct NoteEntityQuery: EntityStringQuery {
    @MainActor
    private func entities(from notes: [StickyNote]) -> [NoteEntity] {
        notes.filter { !$0.locked }.map { NoteEntity(id: $0.id, title: $0.title) }
    }

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [NoteEntity] {
        entities(from: NoteManager.shared.notes.filter { identifiers.contains($0.id) })
    }

    @MainActor
    func entities(matching string: String) async throws -> [NoteEntity] {
        let q = NoteLinks.key(string)
        return entities(from: NoteManager.shared.sortedNotes.filter { NoteLinks.key($0.title).contains(q) })
    }

    @MainActor
    func suggestedEntities() async throws -> [NoteEntity] {
        Array(entities(from: NoteManager.shared.sortedNotes).prefix(10))
    }
}

struct AppendToNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to a Note"
    static let description = IntentDescription("Adds a line of text to the end of one of your SwiftNote notes.")

    @Parameter(title: "Note")
    var note: NoteEntity

    @Parameter(title: "Text")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = NoteManager.shared
        guard let current = manager.note(note.id), !current.locked else {
            throw IntentError.message("That note is locked or no longer exists.")
        }
        let separator = current.text.isEmpty || current.text.hasSuffix("\n") ? "" : "\n"
        manager.updateNote(note.id, text: current.text + separator + text)
        manager.writeNow()
        return .result()
    }
}

struct GetNoteTextIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Note Text"
    static let description = IntentDescription("Returns the text of one of your SwiftNote notes.")

    @Parameter(title: "Note")
    var note: NoteEntity

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard let current = NoteManager.shared.note(note.id), !current.locked else {
            throw IntentError.message("That note is locked or no longer exists.")
        }
        return .result(value: current.text)
    }
}

struct OpenDailyNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Today's Note"
    static let description = IntentDescription("Opens today's note in SwiftNote, making it from your daily template the first time.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NoteManager.shared.openDailyNote()
        return .result()
    }
}

enum IntentError: Error, CustomLocalizedStringResourceConvertible {
    case message(String)
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .message(let text): return LocalizedStringResource(stringLiteral: text)
        }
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
        AppShortcut(intent: OpenDailyNoteIntent(),
                    phrases: ["Open today's note in \(.applicationName)", "Open my \(.applicationName) daily note"],
                    shortTitle: "Today's Note", systemImageName: "sun.max")
        AppShortcut(intent: AppendToNoteIntent(),
                    phrases: ["Add to a note in \(.applicationName)"],
                    shortTitle: "Add to a Note", systemImageName: "text.append")
    }
}

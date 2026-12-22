import Foundation

//
//  SwiftNote — the small snapshot the app shares with its widgets and Control Center controls.
//  Compiled into both the app and the widget extension.
//
//  Sharing only works when the build is signed with an Apple Developer team, because a widget runs in a
//  sandbox and can only read an App Group container. The group ID comes from the `SNGroupID` key in
//  Info.plist (add-widgets.sh sets it). Without that key, nothing is written and widgets show a prompt to open SwiftNote.
//

/// A date found in a note, for the countdown widget.
struct CountdownItem: Codable, Equatable {
    var title: String
    var date: Date
}

struct NoteSnapshot: Codable, Equatable {
    var preview: String
    var words: Int
    var stickies: Int
    var secondsInApp: Int
    var updated: Date
    /// Open tasks found in unlocked notes, newest note first.
    var tasks: [String] = []
    /// Titles of pinned, unlocked notes.
    var pinned: [String] = []
    /// Titles of the most recently edited, unlocked notes.
    var recent: [String] = []
    /// The daily greeting and summary, when the daily brief has been written today.
    var greeting: String = ""
    var summary: String = ""
    /// The next dates written in notes, soonest first.
    var countdowns: [CountdownItem] = []

    static let empty = NoteSnapshot(preview: "", words: 0, stickies: 0, secondsInApp: 0, updated: .distantPast)
}

/// Decoding is written by hand (in an extension, so the memberwise initializer stays) so a snapshot saved by an
/// older version, without the newer fields, still loads.
extension NoteSnapshot {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        preview = try c.decodeIfPresent(String.self, forKey: .preview) ?? ""
        words = try c.decodeIfPresent(Int.self, forKey: .words) ?? 0
        stickies = try c.decodeIfPresent(Int.self, forKey: .stickies) ?? 0
        secondsInApp = try c.decodeIfPresent(Int.self, forKey: .secondsInApp) ?? 0
        updated = try c.decodeIfPresent(Date.self, forKey: .updated) ?? .distantPast
        tasks = try c.decodeIfPresent([String].self, forKey: .tasks) ?? []
        pinned = try c.decodeIfPresent([String].self, forKey: .pinned) ?? []
        recent = try c.decodeIfPresent([String].self, forKey: .recent) ?? []
        greeting = try c.decodeIfPresent(String.self, forKey: .greeting) ?? ""
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        countdowns = try c.decodeIfPresent([CountdownItem].self, forKey: .countdowns) ?? []
    }
}

enum SharedStore {
    static var groupID: String? {
        let id = Bundle.main.object(forInfoDictionaryKey: "SNGroupID") as? String
        return (id?.isEmpty ?? true) ? nil : id
    }

    private static var fileURL: URL? {
        guard let id = groupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) else { return nil }
        return container.appendingPathComponent("snapshot.json")
    }

    static var isConfigured: Bool { fileURL != nil }

    static func save(_ snapshot: NoteSnapshot) {
        guard let url = fileURL, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func load() -> NoteSnapshot {
        guard let url = fileURL, let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(NoteSnapshot.self, from: data) else { return .empty }
        return snapshot
    }

    // MARK: Tasks ticked in the widget
    private static var completionsURL: URL? { fileURL?.deletingLastPathComponent().appendingPathComponent("completions.json") }

    /// The widget calls this when a task is ticked; the app applies it to the note the next time it looks.
    static func queueCompletion(_ task: String) {
        guard let url = completionsURL else { return }
        var list = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        list.append(task)
        if let data = try? JSONEncoder().encode(list) { try? data.write(to: url, options: .atomic) }
    }

    /// Returns the ticked tasks and clears the queue.
    static func takeCompletions() -> [String] {
        guard let url = completionsURL, let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([String].self, from: data), !list.isEmpty else { return [] }
        try? FileManager.default.removeItem(at: url)
        return list
    }
}

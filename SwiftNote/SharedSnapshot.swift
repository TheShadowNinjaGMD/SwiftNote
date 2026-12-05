import Foundation

//
//  SwiftNote — the small snapshot the app shares with its widgets and Control Center controls.
//  Compiled into both the app and the widget extension.
//
//  Sharing only works when the build is signed with an Apple Developer team, because a widget runs in a
//  sandbox and can only read an App Group container. The group ID comes from the `SNGroupID` key in
//  Info.plist (add-widgets.sh sets it). Without that key, nothing is written and widgets show a prompt to open SwiftNote.
//

struct NoteSnapshot: Codable, Equatable {
    var preview: String
    var words: Int
    var stickies: Int
    var secondsInApp: Int
    var updated: Date

    static let empty = NoteSnapshot(preview: "", words: 0, stickies: 0, secondsInApp: 0, updated: .distantPast)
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
}

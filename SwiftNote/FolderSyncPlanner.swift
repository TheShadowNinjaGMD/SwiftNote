//
//  FolderSyncPlanner.swift
//  SwiftNote — the decision rules for folder sync, with no files and no UI, so they are easy to test.
//

import Foundation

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

    /// A file this new, or this empty, may still be arriving from iCloud or Dropbox, or be half saved. Wait one pass.
    static let settleSeconds: TimeInterval = 2

    static func isSettled(modified: Date, size: Int, now: Date) -> Bool {
        size > 0 && now.timeIntervalSince(modified) >= settleSeconds
    }

    /// `local` and `files` map an id to its last edit time. `known` is what the last sync left behind.
    /// `someFilesUnread`: some files couldn't be read yet (still downloading, still being written). A note whose
    /// file isn't in `files` might just be one of those, so it is left alone instead of being treated as deleted.
    static func plan(local: [String: Date], files: [String: Date], known: [String: Date],
                     someFilesUnread: Bool = false) -> [String: FolderSyncAction] {
        var out: [String: FolderSyncAction] = [:]
        for id in Set(local.keys).union(files.keys) {
            switch (local[id], files[id], known[id]) {
            case let (l?, f?, _):
                if f.timeIntervalSince(l) > tolerance { out[id] = .pullFile }
                else if l.timeIntervalSince(f) > tolerance { out[id] = .writeFile }
                else { out[id] = .nothing }
            case let (l?, nil, k?):
                // Was synced before, and the file is gone. Delete the note only if it wasn't edited since.
                if someFilesUnread { out[id] = .nothing }
                else { out[id] = l.timeIntervalSince(k) <= tolerance ? .deleteLocal : .writeFile }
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

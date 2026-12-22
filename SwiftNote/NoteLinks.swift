//
//  NoteLinks.swift
//  SwiftNote — [[Note title]] links between notes, and the backlinks that come from them.
//  Pure logic (Foundation only): finding links, matching them to notes, listing backlinks and
//  rewriting links when a note is renamed. `[[Title|label]]` shows "label" but points at "Title".
//

import Foundation

/// A note, reduced to what link logic needs.
struct NoteLinkTarget: Equatable {
    var id: UUID
    var title: String
    var text: String
    var modified: Date = .distantPast
}

struct NoteLinkRef: Equatable {
    var title: String
    var label: String?
    /// The whole `[[…]]`, in UTF-16 units (what NSTextView uses).
    var range: NSRange
}

struct Backlink: Equatable {
    var id: UUID
    var title: String
    var snippet: String
}

enum NoteLinks {
    private static let pattern = try! NSRegularExpression(pattern: "\\[\\[([^\\[\\]\\n|]+)(?:\\|([^\\[\\]\\n]+))?\\]\\]")

    static func extract(from text: String) -> [NoteLinkRef] {
        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        return pattern.matches(in: text, range: all).compactMap { m in
            let title = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
            guard !title.isEmpty else { return nil }
            let labelRange = m.range(at: 2)
            let label = labelRange.location == NSNotFound ? nil : ns.substring(with: labelRange).trimmingCharacters(in: .whitespaces)
            return NoteLinkRef(title: title, label: label, range: m.range)
        }
    }

    /// Titles match without regard to case, accents or spaces at the ends.
    static func key(_ title: String) -> String {
        title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The note a title points at. If two notes share a title, the most recently edited one wins.
    static func resolve(_ title: String, in notes: [NoteLinkTarget]) -> UUID? {
        let wanted = key(title)
        guard !wanted.isEmpty else { return nil }
        return notes.filter { key($0.title) == wanted }.max(by: { $0.modified < $1.modified })?.id
    }

    static func titleKeys(_ notes: [NoteLinkTarget]) -> Set<String> {
        Set(notes.map { key($0.title) }.filter { !$0.isEmpty })
    }

    /// Notes that link to `target`, with a bit of the surrounding text.
    static func backlinks(to target: NoteLinkTarget, in notes: [NoteLinkTarget]) -> [Backlink] {
        let wanted = key(target.title)
        guard !wanted.isEmpty else { return [] }
        var out: [Backlink] = []
        for note in notes where note.id != target.id {
            let hit = extract(from: note.text).first { key($0.title) == wanted }
            if let hit { out.append(Backlink(id: note.id, title: note.title, snippet: snippet(around: hit.range, in: note.text))) }
        }
        return out.sorted { key($0.title) < key($1.title) }
    }

    /// About `radius` characters either side of a link, on one line.
    static func snippet(around range: NSRange, in text: String, radius: Int = 40) -> String {
        let ns = text as NSString
        let start = max(0, range.location - radius)
        let end = min(ns.length, range.location + range.length + radius)
        var s = ns.substring(with: NSRange(location: start, length: end - start))
        s = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return (start > 0 ? "…" : "") + s + (end < ns.length ? "…" : "")
    }

    /// A title that is safe to put inside `[[ ]]`.
    static func linkSafe(_ title: String) -> String {
        var t = title
        for bad in ["[", "]", "|"] { t = t.replacingOccurrences(of: bad, with: " ") }
        t = t.replacingOccurrences(of: "\n", with: " ")
        return t.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    static func link(to title: String) -> String { "[[\(linkSafe(title))]]" }

    /// Rewrites links to `old` so they point at `new`. Labels (`[[old|label]]`) stay.
    static func renaming(_ text: String, from old: String, to new: String) -> String {
        let oldKey = key(old)
        let replacement = linkSafe(new)
        guard !oldKey.isEmpty, !replacement.isEmpty else { return text }
        var result = text as NSString
        for ref in extract(from: text).reversed() where key(ref.title) == oldKey {
            let rebuilt = ref.label.map { "[[\(replacement)|\($0)]]" } ?? "[[\(replacement)]]"
            result = result.replacingCharacters(in: ref.range, with: rebuilt) as NSString
        }
        return result as String
    }

    /// Titles starting with `prefix`, for a "link to…" list. Empty prefix lists the most recent notes.
    static func suggestions(prefix: String, in notes: [NoteLinkTarget], excluding: UUID? = nil, limit: Int = 8) -> [NoteLinkTarget] {
        let p = key(prefix)
        let pool = notes.filter { $0.id != excluding && !key($0.title).isEmpty }
        let matched = p.isEmpty ? pool : pool.filter { key($0.title).hasPrefix(p) || key($0.title).contains(p) }
        return Array(matched.sorted { $0.modified > $1.modified }.prefix(limit))
    }
}

// MARK: - Attachment references
/// Files attached to a note live in Application Support/SwiftNote/Attachments. A note points at one with
/// `[name](swiftnote-attachment://stored-name)`, or `![name](…)` for an image.
enum AttachmentRefs {
    static let scheme = "swiftnote-attachment"
    static let prefix = "swiftnote-attachment://"
    static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "heic", "tiff", "tif", "webp", "bmp"]

    private static let pattern = try! NSRegularExpression(pattern: "swiftnote-attachment://([^\\s)\\]]+)")

    static func isImage(_ name: String) -> Bool {
        imageExtensions.contains((name as NSString).pathExtension.lowercased())
    }

    /// The name a file is stored under: a short unique prefix, then a cleaned-up original name.
    static func storedName(original: String, unique: String) -> String {
        let ext = (original as NSString).pathExtension
        var base = (original as NSString).deletingPathExtension
        for bad in ["/", ":", "\\", "\n", "\t", "(", ")", "[", "]", "#", "%", "?"] { base = base.replacingOccurrences(of: bad, with: "-") }
        base = base.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = "file" }
        let cut = String(base.prefix(60))
        return unique + "-" + cut + (ext.isEmpty ? "" : "." + ext.lowercased())
    }

    static func markdown(stored: String, original: String) -> String {
        let encoded = stored.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? stored
        let label = (original as NSString).deletingPathExtension.replacingOccurrences(of: "]", with: " ").replacingOccurrences(of: "[", with: " ")
        return (isImage(stored) ? "!" : "") + "[\(label)](\(prefix)\(encoded))"
    }

    /// Stored names mentioned in a note, in order, without repeats.
    static func names(in text: String) -> [String] {
        let ns = text as NSString
        var seen = Set<String>()
        var out: [String] = []
        for m in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let raw = ns.substring(with: m.range(at: 1))
            let name = raw.removingPercentEncoding ?? raw
            if seen.insert(name).inserted { out.append(name) }
        }
        return out
    }

    /// Points attachment links at a folder next to the exported files, so other apps can open them.
    static func rewrite(_ text: String, toFolder folder: String) -> String {
        text.replacingOccurrences(of: prefix, with: folder.hasSuffix("/") ? folder : folder + "/")
    }
}

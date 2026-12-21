//
//  MarkdownCore.swift
//  SwiftNote — the pure part of Markdown import and export: front matter, titles, file names.
//  Foundation only, so the logic tests can compile it.
//

import Foundation

struct ParsedMarkdownNote: Equatable {
    var title: String
    var text: String
    var tags: [String]
    var isPinned: Bool
    /// Only present in files SwiftNote's folder sync wrote.
    var id: String? = nil
    var modified: Date? = nil
    var colorIndex: Int? = nil
}

enum MarkdownNotes {
    // MARK: Writing
    /// The file contents for one note: front matter, then the text.
    static func render(title: String, text: String, tags: [String], isPinned: Bool,
                       id: String? = nil, modified: Date? = nil, colorIndex: Int? = nil) -> String {
        var head = "---\n"
        if let id { head += "id: \(id)\n" }
        head += "title: \(yamlValue(title))\n"
        if !tags.isEmpty { head += "tags: [\(tags.map(yamlValue).joined(separator: ", "))]\n" }
        if isPinned { head += "pinned: true\n" }
        if let colorIndex { head += "color: \(colorIndex)\n" }
        if let modified { head += "modified: \(isoString(modified))\n" }
        head += "---\n\n"
        return head + text + (text.hasSuffix("\n") ? "" : "\n")
    }

    static func isoString(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }

    static func isoDate(_ text: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: text) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: text)
    }

    private static func yamlValue(_ value: String) -> String {
        let plain = value.range(of: "^[A-Za-z0-9 _.()+-]+$", options: .regularExpression) != nil
        guard !plain else { return value }
        return "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// A file name (without extension) that is safe on macOS and Windows.
    static func fileName(for title: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?*\"<>|").union(.controlCharacters)
        var name = title.components(separatedBy: bad).joined(separator: "-")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        if name.count > 80 { name = String(name.prefix(80)).trimmingCharacters(in: .whitespaces) }
        return name.isEmpty ? "Untitled" : name
    }

    /// `base`, or `base 2`, `base 3`… when that name is already taken. Case-insensitive, like the Mac file system.
    static func uniqueName(_ base: String, taken: Set<String>) -> String {
        let used = Set(taken.map { $0.lowercased() })
        if !used.contains(base.lowercased()) { return base }
        var n = 2
        while used.contains("\(base) \(n)".lowercased()) { n += 1 }
        return "\(base) \(n)"
    }

    // MARK: Reading
    static func parse(fileName: String, contents: String) -> ParsedMarkdownNote {
        var body = contents.replacingOccurrences(of: "\r\n", with: "\n")
        var title: String?
        var tags: [String] = []
        var pinned = false
        var noteID: String?
        var modifiedDate: Date?
        var color: Int?

        if body.hasPrefix("---\n"), let close = body.range(of: "\n---", range: body.index(body.startIndex, offsetBy: 3)..<body.endIndex) {
            let block = String(body[body.index(body.startIndex, offsetBy: 4)..<close.lowerBound])
            var rest = body[close.upperBound...]
            if let nl = rest.firstIndex(of: "\n") { rest = rest[rest.index(after: nl)...] } else { rest = "" }
            body = String(rest)
            var inTagList = false
            for raw in block.components(separatedBy: "\n") {
                let line = raw.trimmingCharacters(in: .whitespaces)
                if inTagList, line.hasPrefix("- ") {
                    tags.append(clean(String(line.dropFirst(2))))
                    continue
                }
                inTagList = false
                guard let colon = line.firstIndex(of: ":") else { continue }
                let key = line[..<colon].lowercased()
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                switch key {
                case "title": title = unquote(value)
                case "pinned": pinned = value.lowercased() == "true"
                case "id": noteID = unquote(value)
                case "color": color = Int(value)
                case "modified": modifiedDate = isoDate(unquote(value))
                case "tags", "tag":
                    if value.isEmpty { inTagList = true }
                    else if value.hasPrefix("[") {
                        tags += value.trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
                            .components(separatedBy: ",").map { clean($0) }
                    } else {
                        tags += value.components(separatedBy: CharacterSet(charactersIn: ", ")).map { clean($0) }
                    }
                default: break
                }
            }
        }

        body = body.trimmingCharacters(in: .newlines)
        if title == nil, body.hasPrefix("# ") {
            let first = body.prefix(while: { $0 != "\n" })
            title = String(first.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            body = String(body.dropFirst(first.count)).trimmingCharacters(in: .newlines)
        }
        // A line made only of #tags directly under the title, which is how SwiftNote's own export writes them.
        if let first = body.components(separatedBy: "\n").first, isTagLine(first) {
            tags += first.split(separator: " ").map { clean(String($0)) }
            body = String(body.dropFirst(first.count)).trimmingCharacters(in: .newlines)
        }

        var seen = Set<String>()
        let uniqueTags = tags.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
        let stem = (fileName as NSString).deletingPathExtension
        let finalTitle = (title?.isEmpty == false ? title! : stem).trimmingCharacters(in: .whitespaces)
        return ParsedMarkdownNote(title: finalTitle.isEmpty ? "Untitled" : finalTitle, text: body, tags: uniqueTags, isPinned: pinned,
                                  id: noteID, modified: modifiedDate, colorIndex: color)
    }

    private static func isTagLine(_ line: String) -> Bool {
        let parts = line.split(separator: " ")
        return !parts.isEmpty && parts.allSatisfy { $0.hasPrefix("#") && $0.count > 1 && !$0.hasPrefix("##") && !$0.contains("#", after: 1) }
    }

    private static func clean(_ tag: String) -> String {
        var t = tag.trimmingCharacters(in: .whitespaces)
        t = unquote(t)
        if t.hasPrefix("#") { t.removeFirst() }
        return t
    }

    private static func unquote(_ value: String) -> String {
        guard value.count >= 2, let q = value.first, q == "\"" || q == "'", value.last == q else { return value }
        return String(value.dropFirst().dropLast())
            .replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\")
    }
}

private extension StringProtocol {
    /// True when `character` appears at or after offset `after`.
    func contains(_ character: Character, after offset: Int) -> Bool {
        dropFirst(offset).contains(character)
    }
}

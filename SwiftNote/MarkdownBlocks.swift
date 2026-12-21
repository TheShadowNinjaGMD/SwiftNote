//
//  MarkdownBlocks.swift
//  SwiftNote — the pure part of Markdown editing: a block parser for the preview, checkbox toggling,
//  list continuation on Enter and code-fence ranges. Foundation only, so the logic tests can compile it.
//

import Foundation

enum MarkdownBlock: Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullet(indent: Int, text: String)
    case numbered(indent: Int, number: String, text: String)
    /// `offset` is the UTF-16 offset of the character inside `[ ]`, which is what `MarkdownEdit.toggleTask` takes.
    case task(indent: Int, checked: Bool, text: String, offset: Int)
    case quote(String)
    case code(language: String, text: String)
    case rule
    case table(header: [String], rows: [[String]])
    case image(alt: String, source: String)
    case blank
}

enum MarkdownBlocks {
    private static func rx(_ pattern: String) -> NSRegularExpression {
        // Patterns are constants, so a failure here is a programming error.
        try! NSRegularExpression(pattern: pattern)
    }

    private static let headingRx = rx("^(#{1,6})[ \\t]+(.*)$")
    private static let taskRx = rx("^([ \\t]*)[-*+][ \\t]+\\[([ xX])\\](?:[ \\t]+(.*))?$")
    private static let bulletRx = rx("^([ \\t]*)[-*+][ \\t]+(.*)$")
    private static let numberedRx = rx("^([ \\t]*)(\\d+)[.)][ \\t]+(.*)$")
    private static let quoteRx = rx("^[ \\t]*>[ \\t]?(.*)$")
    private static let ruleRx = rx("^[ \\t]*([-*_])([ \\t]*\\1){2,}[ \\t]*$")
    private static let imageRx = rx("^[ \\t]*!\\[([^\\]\\n]*)\\]\\(([^)\\n]+)\\)[ \\t]*$")
    private static let tableSeparatorRx = rx("^[ \\t]*\\|?[ \\t]*:?-{3,}:?[ \\t]*(\\|[ \\t]*:?-{3,}:?[ \\t]*)*\\|?[ \\t]*$")

    private static func match(_ regex: NSRegularExpression, _ line: String) -> (ns: NSString, result: NSTextCheckingResult)? {
        let ns = line as NSString
        guard let m = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (ns, m)
    }

    private static func group(_ hit: (ns: NSString, result: NSTextCheckingResult), _ i: Int) -> String {
        let r = hit.result.range(at: i)
        return r.location == NSNotFound ? "" : hit.ns.substring(with: r)
    }

    /// Two spaces, or one tab, per nesting level (at most 6).
    private static func level(of leading: String) -> Int {
        let width = leading.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        return min(width / 2, 6)
    }

    private static func fenceMarker(_ line: String) -> String? {
        let t = line.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("```") { return "```" }
        if t.hasPrefix("~~~") { return "~~~" }
        return nil
    }

    /// The text of a `(…)` image target without a trailing "title".
    static func imageSource(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("<"), let close = t.firstIndex(of: ">") { return String(t[t.index(after: t.startIndex)..<close]) }
        return t.split(separator: " ", maxSplits: 1).first.map(String.init) ?? t
    }

    static func tableCells(_ line: String) -> [String] {
        var t = line.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("|") { t.removeFirst() }
        if t.hasSuffix("|") { t.removeLast() }
        return t.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    // MARK: Parsing
    static func parse(_ text: String) -> [MarkdownBlock] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var offset = 0
        var i = 0
        while i < lines.count {
            let line = lines[i]
            let lineStart = offset
            offset += (line as NSString).length + 1

            if let marker = fenceMarker(line) {
                let language = line.trimmingCharacters(in: .whitespaces).dropFirst(3).trimmingCharacters(in: .whitespaces)
                var body: [String] = []
                var j = i + 1
                while j < lines.count, !lines[j].trimmingCharacters(in: .whitespaces).hasPrefix(marker) {
                    body.append(lines[j])
                    offset += (lines[j] as NSString).length + 1
                    j += 1
                }
                if j < lines.count { offset += (lines[j] as NSString).length + 1 }   // the closing fence
                blocks.append(.code(language: language, text: body.joined(separator: "\n")))
                i = j + 1
                continue
            }

            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                blocks.append(.blank)
            } else if let h = match(headingRx, line) {
                blocks.append(.heading(level: group(h, 1).count, text: group(h, 2).trimmingCharacters(in: .whitespaces)))
            } else if match(ruleRx, line) != nil {
                blocks.append(.rule)
            } else if let img = match(imageRx, line) {
                blocks.append(.image(alt: group(img, 1), source: imageSource(group(img, 2))))
            } else if let t = match(taskRx, line) {
                let box = t.result.range(at: 2)
                blocks.append(.task(indent: level(of: group(t, 1)), checked: group(t, 2) != " ",
                                    text: group(t, 3), offset: lineStart + box.location))
            } else if let b = match(bulletRx, line) {
                blocks.append(.bullet(indent: level(of: group(b, 1)), text: group(b, 2)))
            } else if let n = match(numberedRx, line) {
                blocks.append(.numbered(indent: level(of: group(n, 1)), number: group(n, 2), text: group(n, 3)))
            } else if let q = match(quoteRx, line) {
                blocks.append(.quote(group(q, 1)))
            } else if line.contains("|"), i + 1 < lines.count, match(tableSeparatorRx, lines[i + 1]) != nil {
                let header = tableCells(line)
                var rows: [[String]] = []
                offset += (lines[i + 1] as NSString).length + 1
                var j = i + 2
                while j < lines.count, lines[j].contains("|"), !lines[j].trimmingCharacters(in: .whitespaces).isEmpty {
                    rows.append(tableCells(lines[j]))
                    offset += (lines[j] as NSString).length + 1
                    j += 1
                }
                blocks.append(.table(header: header, rows: rows))
                i = j
                continue
            } else {
                blocks.append(.paragraph(line.trimmingCharacters(in: .whitespaces)))
            }
            i += 1
        }
        return blocks
    }

    // MARK: Code fences
    /// UTF-16 ranges of fenced code blocks, from the opening fence to the end of the closing fence
    /// (or to the end of the text when it is never closed).
    static func fencedRanges(in text: String) -> [NSRange] {
        let ns = text as NSString
        var ranges: [NSRange] = []
        var openStart: Int? = nil
        var openMarker = ""
        var location = 0
        while location < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: location, length: 0))
            var contentEnd = NSMaxRange(lineRange)
            if contentEnd > lineRange.location, ns.character(at: contentEnd - 1) == 10 { contentEnd -= 1 }
            let line = ns.substring(with: NSRange(location: lineRange.location, length: contentEnd - lineRange.location))
            if let start = openStart {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix(openMarker) {
                    ranges.append(NSRange(location: start, length: contentEnd - start))
                    openStart = nil
                }
            } else if let marker = fenceMarker(line) {
                openStart = lineRange.location
                openMarker = marker
            }
            location = NSMaxRange(lineRange)
        }
        if let start = openStart { ranges.append(NSRange(location: start, length: ns.length - start)) }
        return ranges
    }
}

// MARK: - Editing helpers
enum ListContinuation: Equatable {
    case none
    /// Type this after the new line break.
    case insert(String)
    /// The list item is empty: remove its marker instead of starting another one.
    case clear
}

enum MarkdownEdit {
    static let taskPrefix = "swiftnote-task://"

    private static let taskLineRx = try! NSRegularExpression(pattern: "^([ \\t]*[-*+][ \\t]+\\[)([ xX])\\]")
    private static let bulletLineRx = try! NSRegularExpression(pattern: "^([ \\t]*)([-*+])[ \\t]+(\\[[ xX]\\][ \\t]+)?(.*)$")
    private static let numberedLineRx = try! NSRegularExpression(pattern: "^([ \\t]*)(\\d+)([.)])[ \\t]+(.*)$")
    private static let quoteLineRx = try! NSRegularExpression(pattern: "^([ \\t]*>[ \\t]?)(.*)$")

    /// The attribute value that makes a checkbox clickable in the editor.
    static func taskURL(offset: Int) -> URL? { URL(string: taskPrefix + String(offset)) }

    static func taskOffset(_ url: URL) -> Int? {
        let s = url.absoluteString
        guard s.hasPrefix(taskPrefix) else { return nil }
        return Int(s.dropFirst(taskPrefix.count))
    }

    /// The change that flips the checkbox on the line holding `offset`: the character inside `[ ]` becomes
    /// "x" or a space. Nil when that line has no checkbox.
    static func toggleTask(in text: String, at offset: Int) -> (range: NSRange, replacement: String)? {
        let ns = text as NSString
        guard offset >= 0, offset <= ns.length else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: min(offset, max(ns.length - 1, 0)), length: 0))
        let line = ns.substring(with: lineRange)
        guard let m = taskLineRx.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { return nil }
        let box = m.range(at: 2)
        let current = (line as NSString).substring(with: box)
        return (NSRange(location: lineRange.location + box.location, length: 1), current == " " ? "x" : " ")
    }

    private static let openTaskRx = try! NSRegularExpression(pattern: "^([ \\t]*[-*+][ \\t]+\\[) (\\][ \\t]+)(.+)$")

    private static func normalised(_ task: String) -> String {
        task.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ".;,")).lowercased()
    }

    /// Checks off the first open checkbox whose text is `task` (as `TaskExtractor` reports it). Nil when none matches.
    static func completeTask(_ task: String, in text: String) -> String? {
        let want = normalised(task)
        guard !want.isEmpty else { return nil }
        var lines = text.components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            let ns = line as NSString
            guard let m = openTaskRx.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                  normalised(ns.substring(with: m.range(at: 3))) == want else { continue }
            lines[i] = ns.substring(with: m.range(at: 1)) + "x" + ns.substring(with: m.range(at: 2)) + ns.substring(with: m.range(at: 3))
            return lines.joined(separator: "\n")
        }
        return nil
    }

    /// What pressing Enter at the end of `line` should do for lists, tasks and quotes.
    static func continuation(forLine line: String) -> ListContinuation {
        let ns = line as NSString
        let all = NSRange(location: 0, length: ns.length)
        func part(_ m: NSTextCheckingResult, _ i: Int) -> String {
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
        if let m = bulletLineRx.firstMatch(in: line, range: all) {
            if part(m, 4).trimmingCharacters(in: .whitespaces).isEmpty { return .clear }
            return .insert(part(m, 1) + part(m, 2) + " " + (part(m, 3).isEmpty ? "" : "[ ] "))
        }
        if let m = numberedLineRx.firstMatch(in: line, range: all) {
            if part(m, 4).trimmingCharacters(in: .whitespaces).isEmpty { return .clear }
            let next = (Int(part(m, 2)) ?? 0) + 1
            return .insert(part(m, 1) + String(next) + part(m, 3) + " ")
        }
        if let m = quoteLineRx.firstMatch(in: line, range: all) {
            if part(m, 2).trimmingCharacters(in: .whitespaces).isEmpty { return .clear }
            return .insert(part(m, 1))
        }
        return .none
    }
}

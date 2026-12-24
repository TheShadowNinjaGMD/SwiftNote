//
//  MarkdownBlocks.swift
//  SwiftNote — the pure part of Markdown editing: a block parser for the preview, checkbox toggling,
//  list continuation on Enter and code-fence ranges. Foundation only, so the logic tests can compile it.
//

import Foundation

enum MarkdownTaskState: Equatable {
    case open, done, cancelled
}

enum MarkdownBlock: Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullet(indent: Int, text: String)
    case numbered(indent: Int, number: String, text: String)
    /// `offset` is a UTF-16 offset on the task's line, which is what `MarkdownEdit.toggleTask` takes.
    case task(indent: Int, state: MarkdownTaskState, text: String, offset: Int)
    case quote(String)
    /// GitHub-style alert: `> [!NOTE]`, TIP, IMPORTANT, WARNING or CAUTION, followed by quoted lines.
    case alert(kind: String, text: String)
    case code(language: String, text: String)
    case rule
    /// `align` holds "left", "right", "center" or "" for each column, read from the `:---:` row.
    case table(header: [String], rows: [[String]], align: [String])
    case image(alt: String, source: String)
    /// A `$$ … $$` formula (LaTeX source).
    case math(String)
    /// `<details><summary>…</summary> … </details>`, with its content already parsed.
    case details(summary: String, blocks: [MarkdownBlock])
    case blank
}

enum MarkdownBlocks {
    private static func rx(_ pattern: String) -> NSRegularExpression {
        // Patterns are constants, so a failure here is a programming error.
        try! NSRegularExpression(pattern: pattern)
    }

    private static let alertRx = try! NSRegularExpression(pattern: "^\\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\\][ \\t]*$", options: [.caseInsensitive])
    private static let headingRx = rx("^(#{1,6})[ \\t]+(.*)$")
    private static let taskRx = rx("^([ \\t]*)(?:[-*+][ \\t]+)?(\\[[ xX]\\]|✅|❌)(?!\\()(?:[ \\t]+(.*))?$")
    private static let bulletRx = rx("^([ \\t]*)[-*+][ \\t]+(.*)$")
    private static let numberedRx = rx("^([ \\t]*)(\\d+)[.)][ \\t]+(.*)$")
    private static let quoteRx = rx("^[ \\t]*>[ \\t]?(.*)$")
    private static let ruleRx = rx("^[ \\t]*([-*_])([ \\t]*\\1){2,}[ \\t]*$")
    private static let imageRx = rx("^[ \\t]*!\\[([^\\]\\n]*)\\]\\(([^)\\n]+)\\)[ \\t]*$")
    private static let tableSeparatorRx = rx("^[ \\t]*\\|?[ \\t]*:?-+:?[ \\t]*(\\|[ \\t]*:?-+:?[ \\t]*)*\\|?[ \\t]*$")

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
    static func parse(_ text: String) -> [MarkdownBlock] { parse(text, baseOffset: 0) }

    /// `baseOffset` is where `text` starts in the whole note, so task offsets stay right inside <details>.
    private static func parse(_ text: String, baseOffset: Int) -> [MarkdownBlock] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var offset = baseOffset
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

            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // $$ formula $$ on one line, or $$ on its own line ... $$
            if trimmed.hasPrefix("$$") {
                if trimmed.count > 4, trimmed.hasSuffix("$$") {
                    blocks.append(.math(String(trimmed.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)))
                    i += 1
                    continue
                }
                var body: [String] = [String(trimmed.dropFirst(2))]
                var j = i + 1
                var closed = false
                while j < lines.count {
                    offset += (lines[j] as NSString).length + 1
                    let t = lines[j].trimmingCharacters(in: .whitespaces)
                    if t.hasSuffix("$$") { body.append(String(t.dropLast(2))); closed = true; j += 1; break }
                    body.append(lines[j])
                    j += 1
                }
                if closed {
                    blocks.append(.math(body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)))
                    i = j
                    continue
                }
                offset = lineStart + (line as NSString).length + 1   // never closed: an ordinary line
            }

            // <details><summary>…</summary> … </details>
            if trimmed.lowercased().hasPrefix("<details") {
                var depth = 0
                var summary = ""
                var body: [String] = []
                var bodyStart: Int? = nil
                var j = i
                var running = lineStart
                var closed = false
                while j < lines.count {
                    let raw = lines[j]
                    let low = raw.lowercased()
                    let lineLength = (raw as NSString).length
                    depth += low.components(separatedBy: "<details").count - 1
                    depth -= low.components(separatedBy: "</details>").count - 1
                    var content = raw
                    if j == i, let r = content.range(of: "<details[^>]*>", options: [.regularExpression, .caseInsensitive]) {
                        content.removeSubrange(content.startIndex..<r.upperBound)
                    }
                    if depth == 0 { if let r = content.range(of: "</details>", options: .caseInsensitive) { content.removeSubrange(r.lowerBound..<content.endIndex) } }
                    if summary.isEmpty, let r = content.range(of: "<summary>(.*?)</summary>", options: [.regularExpression, .caseInsensitive]) {
                        let inner = String(content[r]).replacingOccurrences(of: "</?summary>", with: "", options: [.regularExpression, .caseInsensitive])
                        summary = inner.trimmingCharacters(in: .whitespaces)
                        content.removeSubrange(r)
                    }
                    let onlyClosing = depth == 0 && content.trimmingCharacters(in: .whitespaces).isEmpty
                    if !onlyClosing, !content.trimmingCharacters(in: .whitespaces).isEmpty || bodyStart != nil {
                        if bodyStart == nil { bodyStart = running + (j == i || content == raw ? 0 : 0) }
                        body.append(content)
                    }
                    running += lineLength + 1
                    if depth == 0 { closed = true; j += 1; break }
                    j += 1
                }
                if closed {
                    offset = running
                    let inner = body.joined(separator: "\n")
                    blocks.append(.details(summary: summary.isEmpty ? "Details" : summary,
                                           blocks: parse(inner, baseOffset: bodyStart ?? running)))
                    i = j
                    continue
                }
            }

            if trimmed.isEmpty {
                blocks.append(.blank)
            } else if let h = match(headingRx, line) {
                blocks.append(.heading(level: group(h, 1).count, text: group(h, 2).trimmingCharacters(in: .whitespaces)))
            } else if match(ruleRx, line) != nil {
                blocks.append(.rule)
            } else if let img = match(imageRx, line) {
                blocks.append(.image(alt: group(img, 1), source: imageSource(group(img, 2))))
            } else if let t = match(taskRx, line) {
                let mark = t.result.range(at: 2)
                let markText = group(t, 2)
                let state: MarkdownTaskState = markText == "[ ]" ? .open : (markText == "❌" ? .cancelled : .done)
                blocks.append(.task(indent: level(of: String(line.prefix { $0 == " " || $0 == "\t" })), state: state,
                                    text: group(t, 3), offset: lineStart + mark.location))
            } else if let b = match(bulletRx, line) {
                blocks.append(.bullet(indent: level(of: group(b, 1)), text: group(b, 2)))
            } else if let n = match(numberedRx, line) {
                blocks.append(.numbered(indent: level(of: group(n, 1)), number: group(n, 2), text: group(n, 3)))
            } else if let q = match(quoteRx, line) {
                if let a = match(alertRx, group(q, 1)) {
                    var body: [String] = []
                    var j = i + 1
                    while j < lines.count, let next = match(quoteRx, lines[j]) {
                        body.append(group(next, 1))
                        offset += (lines[j] as NSString).length + 1
                        j += 1
                    }
                    blocks.append(.alert(kind: group(a, 1).uppercased(), text: body.joined(separator: "\n")))
                    i = j
                    continue
                }
                blocks.append(.quote(group(q, 1)))
            } else if line.contains("|"), i + 1 < lines.count, match(tableSeparatorRx, lines[i + 1]) != nil {
                let header = tableCells(line)
                let align = tableCells(lines[i + 1]).map { cell -> String in
                    let c = cell.trimmingCharacters(in: .whitespaces)
                    if c.hasPrefix(":") && c.hasSuffix(":") && c.count > 1 { return "center" }
                    if c.hasSuffix(":") { return "right" }
                    if c.hasPrefix(":") { return "left" }
                    return ""
                }
                var rows: [[String]] = []
                offset += (lines[i + 1] as NSString).length + 1
                var j = i + 2
                while j < lines.count, lines[j].contains("|"), !lines[j].trimmingCharacters(in: .whitespaces).isEmpty {
                    rows.append(tableCells(lines[j]))
                    offset += (lines[j] as NSString).length + 1
                    j += 1
                }
                blocks.append(.table(header: header, rows: rows, align: align))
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

    private static let taskLineRx = try! NSRegularExpression(pattern: "^([ \\t]*(?:[-*+][ \\t]+)?)(\\[[ xX]\\]|✅|❌)(?!\\()")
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
        let mark = m.range(at: 2)
        let markText = (line as NSString).substring(with: mark)
        if markText.hasPrefix("[") {
            // [ ] and [x]: flip the letter inside the brackets.
            return (NSRange(location: lineRange.location + mark.location + 1, length: 1), markText == "[ ]" ? "x" : " ")
        }
        // ✅ and ❌ go back to an open box.
        return (NSRange(location: lineRange.location + mark.location, length: mark.length), "[ ]")
    }

    private static let openTaskRx = try! NSRegularExpression(pattern: "^([ \\t]*(?:[-*+][ \\t]+)?\\[) (\\][ \\t]+)(.+)$")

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

    private static let autoMarkRx = try! NSRegularExpression(pattern: "^([ \\t]*)([-*+][ \\t]+)?(\\[(?:xx|XX|x|X)\\]) $")
    private static let shortcodeRx = try! NSRegularExpression(pattern: ":([a-z0-9_+-]{2,}):$")

    /// Called with the text of the line up to the caret. Typing `[x] ` at the start of a line turns the mark into ✅,
    /// `[xx] ` into ❌, and a finished `:shortcode:` into its emoji. `- [x]` is left alone because other apps read it.
    /// The range is inside `linePrefix`.
    static func autoMark(linePrefix: String) -> (range: NSRange, replacement: String)? {
        let ns = linePrefix as NSString
        let all = NSRange(location: 0, length: ns.length)
        if let m = autoMarkRx.firstMatch(in: linePrefix, range: all) {
            let mark = m.range(at: 3)
            let hasDash = m.range(at: 2).location != NSNotFound
            if ns.substring(with: mark).lowercased() == "[xx]" { return (mark, "❌") }
            if !hasDash { return (mark, "✅") }
            return nil
        }
        if let m = shortcodeRx.firstMatch(in: linePrefix, range: all) {
            let name = ns.substring(with: m.range(at: 1))
            if let emoji = EmojiData.shortcodes[name] { return (m.range, emoji) }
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

// MARK: - Tables
/// Keeps pipe tables tidy while you type: columns are padded to line up, Tab jumps between cells and Enter adds a row.
enum MarkdownTables {
    struct Edit: Equatable {
        var range: NSRange
        var replacement: String
        var caret: Int
        var selectionLength = 0
    }

    private enum Alignment { case left, center, right }

    static func isRow(_ line: String) -> Bool { line.trimmingCharacters(in: .whitespaces).hasPrefix("|") }

    private static func isSeparatorCell(_ cell: String) -> Bool {
        let c = cell.trimmingCharacters(in: .whitespaces)
        return c.contains("-") && c.allSatisfy { $0 == "-" || $0 == ":" }
    }

    private static func isSeparatorRow(_ cells: [String]) -> Bool { !cells.isEmpty && cells.allSatisfy(isSeparatorCell) }

    /// How many terminal columns a string takes: emoji and CJK count two.
    static func displayWidth(_ s: String) -> Int {
        var width = 0
        for scalar in s.unicodeScalars {
            let v = scalar.value
            if v == 0x200D || (0xFE00...0xFE0F).contains(v) || (0x0300...0x036F).contains(v) { continue }
            let wide = scalar.properties.isEmojiPresentation || (0x1100...0x115F).contains(v) || (0x2E80...0xA4CF).contains(v)
                || (0xAC00...0xD7A3).contains(v) || (0xF900...0xFAFF).contains(v) || (0xFF00...0xFF60).contains(v)
            width += wide ? 2 : 1
        }
        return width
    }

    /// The same table with every column padded to its widest cell.
    static func format(_ lines: [String]) -> [String] {
        let rows = lines.map { MarkdownBlocks.tableCells($0) }
        let isSeparator = rows.map(isSeparatorRow)
        let columns = rows.map(\.count).max() ?? 0
        guard columns > 0 else { return lines }
        var widths = Array(repeating: 3, count: columns)
        var alignments = Array(repeating: Alignment.left, count: columns)
        for (r, cells) in rows.enumerated() {
            for (c, cell) in cells.enumerated() {
                if isSeparator[r] {
                    let t = cell.trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix(":"), t.hasSuffix(":"), t.count > 1 { alignments[c] = .center }
                    else if t.hasSuffix(":") { alignments[c] = .right }
                } else {
                    widths[c] = max(widths[c], displayWidth(cell))
                }
            }
        }
        return rows.enumerated().map { r, cells in
            var parts: [String] = []
            for c in 0..<columns {
                let cell = c < cells.count ? cells[c] : ""
                if isSeparator[r] {
                    let w = widths[c]
                    switch alignments[c] {
                    case .left: parts.append(cell.trimmingCharacters(in: .whitespaces).hasPrefix(":") ? ":" + String(repeating: "-", count: w - 1) : String(repeating: "-", count: w))
                    case .right: parts.append(String(repeating: "-", count: w - 1) + ":")
                    case .center: parts.append(":" + String(repeating: "-", count: w - 2) + ":")
                    }
                } else {
                    let gap = widths[c] - displayWidth(cell)
                    switch alignments[c] {
                    case .left: parts.append(cell + String(repeating: " ", count: gap))
                    case .right: parts.append(String(repeating: " ", count: gap) + cell)
                    case .center: parts.append(String(repeating: " ", count: gap / 2) + cell + String(repeating: " ", count: gap - gap / 2))
                    }
                }
            }
            return "| " + parts.joined(separator: " | ") + " |"
        }
    }

    /// A new two-column table with a header, a separator and one empty row.
    static func template(columns: Int = 2) -> String {
        let header = (1...max(columns, 1)).map { "Column \($0)" }
        let blank = Array(repeating: "", count: header.count)
        let lines = ["| " + header.joined(separator: " | ") + " |",
                     "| " + Array(repeating: "---", count: header.count).joined(separator: " | ") + " |",
                     "| " + blank.joined(separator: " | ") + " |"]
        return format(lines).joined(separator: "\n")
    }

    /// Where a cell's text starts on a formatted line: two past that cell's opening pipe.
    private static func cellStart(in line: String, column: Int) -> Int {
        let ns = line as NSString
        var seen = 0
        for i in 0..<ns.length where ns.character(at: i) == 124 {   // "|"
            if seen == column { return min(i + 2, ns.length) }
            seen += 1
        }
        return min(2, ns.length)
    }

    /// The whole table around `location`, as full lines without the final line break.
    static func blockRange(in ns: NSString, around location: Int) -> NSRange? {
        guard ns.length > 0 else { return nil }
        var probe = location
        if probe >= ns.length {
            // At the very end: only a table row if the text does not end in a line break.
            guard ns.character(at: ns.length - 1) != 10 else { return nil }
            probe = ns.length - 1
        }
        let here = ns.lineRange(for: NSRange(location: probe, length: 0))
        func line(_ r: NSRange) -> String { ns.substring(with: r) }
        guard isRow(line(here)) else { return nil }
        var start = here.location
        var end = NSMaxRange(here)
        while start > 0 {
            let previous = ns.lineRange(for: NSRange(location: start - 1, length: 0))
            guard isRow(line(previous)) else { break }
            start = previous.location
        }
        while end < ns.length {
            let next = ns.lineRange(for: NSRange(location: end, length: 0))
            guard isRow(line(next)) else { break }
            end = NSMaxRange(next)
        }
        if end > start, ns.character(at: end - 1) == 10 { end -= 1 }
        return NSRange(location: start, length: end - start)
    }

    private struct Located {
        var block: NSRange
        var lines: [String]
        var row: Int
        var column: Int
    }

    private static func locate(_ text: String, caret: Int) -> Located? {
        let ns = text as NSString
        guard let block = blockRange(in: ns, around: caret) else { return nil }
        let lines = ns.substring(with: block).components(separatedBy: "\n")
        var row = 0
        var cursor = block.location
        for (i, l) in lines.enumerated() {
            let length = (l as NSString).length
            if caret <= cursor + length { row = i; break }
            cursor += length + 1
            row = i
        }
        let current = lines[row] as NSString
        let prefix = current.substring(to: max(0, min(caret - cursor, current.length)))
        let pipes = prefix.filter { $0 == "|" }.count
        return Located(block: block, lines: lines, row: row, column: max(0, pipes - 1))
    }

    private static func caret(in lines: [String], block: NSRange, row: Int, column: Int) -> Int {
        var location = block.location
        for i in 0..<row { location += (lines[i] as NSString).length + 1 }
        return location + cellStart(in: lines[row], column: column)
    }

    /// Tab moves to the next cell (and adds a row after the last one); Shift-Tab moves back.
    static func tab(in text: String, caret location: Int, backwards: Bool) -> Edit? {
        guard var spot = locate(text, caret: location) else { return nil }
        var lines = spot.lines
        let columns = MarkdownBlocks.tableCells(lines[spot.row]).count
        var row = spot.row
        var column = spot.column
        func separator(_ i: Int) -> Bool { isSeparatorRow(MarkdownBlocks.tableCells(lines[i])) }
        if backwards {
            if column > 0 { column -= 1 }
            else {
                var r = row - 1
                while r >= 0, separator(r) { r -= 1 }
                if r >= 0 { row = r; column = max(MarkdownBlocks.tableCells(lines[r]).count - 1, 0) }
            }
        } else if column < columns - 1 {
            column += 1
        } else {
            var r = row + 1
            while r < lines.count, separator(r) { r += 1 }
            if r >= lines.count {
                lines.append("| " + Array(repeating: "", count: max(columns, 1)).joined(separator: " | ") + " |")
            }
            row = r
            column = 0
        }
        spot.lines = lines
        let formatted = format(lines)
        return Edit(range: spot.block, replacement: formatted.joined(separator: "\n"),
                    caret: caret(in: formatted, block: spot.block, row: row, column: column))
    }

    /// Enter in a table row adds a row below it; Enter on an empty row ends the table.
    static func enter(in text: String, caret location: Int) -> Edit? {
        guard let spot = locate(text, caret: location) else { return nil }
        var lines = spot.lines
        let cells = MarkdownBlocks.tableCells(lines[spot.row])
        if isSeparatorRow(cells) { return nil }
        if cells.allSatisfy({ $0.isEmpty }) {
            // An empty row ends the table: the row becomes an empty line.
            var start = spot.block.location
            for i in 0..<spot.row { start += (lines[i] as NSString).length + 1 }
            return Edit(range: NSRange(location: start, length: (lines[spot.row] as NSString).length), replacement: "", caret: start)
        }
        var insertAt = spot.row + 1
        if insertAt < lines.count, isSeparatorRow(MarkdownBlocks.tableCells(lines[insertAt])) { insertAt += 1 }
        let columns = lines.map { MarkdownBlocks.tableCells($0).count }.max() ?? cells.count
        lines.insert("| " + Array(repeating: "", count: max(columns, 1)).joined(separator: " | ") + " |", at: insertAt)
        let formatted = format(lines)
        return Edit(range: spot.block, replacement: formatted.joined(separator: "\n"),
                    caret: caret(in: formatted, block: spot.block, row: insertAt, column: 0))
    }
}

// MARK: - SF Symbols in text
/// `sf==pencil.fill` stands for the SF Symbol with that name.
enum MarkdownSymbols {
    enum Segment: Equatable {
        case text(String)
        case symbol(String)
    }

    private static let rx = try! NSRegularExpression(pattern: "sf==([A-Za-z0-9][A-Za-z0-9.]*)")

    static func segments(_ text: String) -> [Segment] {
        let ns = text as NSString
        var out: [Segment] = []
        var last = 0
        for m in rx.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > last { out.append(.text(ns.substring(with: NSRange(location: last, length: m.range.location - last)))) }
            out.append(.symbol(ns.substring(with: m.range(at: 1))))
            last = NSMaxRange(m.range)
        }
        if last < ns.length { out.append(.text(ns.substring(from: last))) }
        return out
    }

    /// Symbols offered in the picker.
    static let popular: [String] = [
        "pencil", "pencil.fill", "star", "star.fill", "heart", "heart.fill", "flag", "flag.fill", "bookmark", "bookmark.fill",
        "bell", "bell.fill", "calendar", "clock", "alarm", "checkmark", "checkmark.circle.fill", "xmark", "xmark.circle.fill",
        "exclamationmark.triangle.fill", "info.circle", "questionmark.circle", "lightbulb", "lightbulb.fill", "bolt", "bolt.fill",
        "flame", "flame.fill", "leaf", "sun.max", "moon", "cloud", "folder", "folder.fill", "doc", "doc.text", "paperclip",
        "link", "tag", "tag.fill", "pin", "pin.fill", "lock", "lock.fill", "key", "gear", "wrench", "hammer", "trash",
        "magnifyingglass", "eye", "person", "person.2", "house", "building.2", "cart", "creditcard", "gift", "mappin",
        "location", "airplane", "car", "bicycle", "music.note", "mic", "camera", "photo", "play.fill", "pause.fill",
        "envelope", "phone", "bubble.left", "paperplane", "globe", "wifi", "battery.100", "cpu", "terminal", "chevron.left.forwardslash.chevron.right"
    ]
}


// MARK: - LaTeX math
/// Turns `$x^2$` and `$$\frac{a}{b}$$` into readable Unicode (x², a⁄b). No web view, nothing to download.
enum MarkdownMath {
    enum Segment: Equatable {
        case text(String)
        case math(String)
    }

    private static let inlineRx = try! NSRegularExpression(pattern: "(?<![\\\\$])\\$(?![\\s$])([^$\\n]+?)(?<![\\s\\\\])\\$(?![\\d$])")

    /// Splits text into plain parts and `$…$` formulas.
    static func segments(_ text: String) -> [Segment] {
        guard text.contains("$") else { return [.text(text)] }
        let ns = text as NSString
        var out: [Segment] = []
        var last = 0
        for m in inlineRx.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > last { out.append(.text(ns.substring(with: NSRange(location: last, length: m.range.location - last)))) }
            out.append(.math(ns.substring(with: m.range(at: 1))))
            last = NSMaxRange(m.range)
        }
        if last < ns.length { out.append(.text(ns.substring(from: last))) }
        return out
    }

    private static func pairs(_ a: String, _ b: String) -> [Character: Character] {
        Dictionary(uniqueKeysWithValues: zip(Array(a), Array(b)))
    }

    private static let superscripts = pairs("0123456789+-=()nixyabcdefghjklmoprstuvwz", "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿⁱˣʸᵃᵇᶜᵈᵉᶠᵍʰʲᵏˡᵐᵒᵖʳˢᵗᵘᵛʷᶻ")
    private static let subscripts = pairs("0123456789+-=()aehijklmnoprstuvx", "₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎ₐₑₕᵢⱼₖₗₘₙₒₚᵣₛₜᵤᵥₓ")

    private static let symbols: [String: String] = [
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ε", "varepsilon": "ε", "zeta": "ζ", "eta": "η",
        "theta": "θ", "iota": "ι", "kappa": "κ", "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ", "pi": "π", "rho": "ρ",
        "sigma": "σ", "tau": "τ", "upsilon": "υ", "phi": "φ", "varphi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
        "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Xi": "Ξ", "Pi": "Π", "Sigma": "Σ", "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
        "infty": "∞", "partial": "∂", "nabla": "∇", "sum": "∑", "prod": "∏", "int": "∫", "oint": "∮", "sqrt": "√",
        "times": "×", "cdot": "·", "div": "÷", "pm": "±", "mp": "∓", "ast": "∗", "circ": "∘", "bullet": "•",
        "leq": "≤", "le": "≤", "geq": "≥", "ge": "≥", "neq": "≠", "ne": "≠", "approx": "≈", "equiv": "≡", "sim": "∼", "propto": "∝",
        "ll": "≪", "gg": "≫", "to": "→", "rightarrow": "→", "leftarrow": "←", "leftrightarrow": "↔", "Rightarrow": "⇒",
        "Leftarrow": "⇐", "Leftrightarrow": "⇔", "implies": "⟹", "iff": "⟺", "mapsto": "↦", "uparrow": "↑", "downarrow": "↓",
        "in": "∈", "notin": "∉", "subset": "⊂", "subseteq": "⊆", "supset": "⊃", "supseteq": "⊇", "cup": "∪", "cap": "∩",
        "emptyset": "∅", "varnothing": "∅", "forall": "∀", "exists": "∃", "neg": "¬", "lnot": "¬", "land": "∧", "lor": "∨",
        "ldots": "…", "cdots": "⋯", "dots": "…", "vdots": "⋮", "ddots": "⋱", "angle": "∠", "degree": "°", "prime": "′",
        "hbar": "ℏ", "ell": "ℓ", "Re": "ℜ", "Im": "ℑ", "aleph": "ℵ", "perp": "⊥", "parallel": "∥", "therefore": "∴", "because": "∵",
        "langle": "⟨", "rangle": "⟩", "lfloor": "⌊", "rfloor": "⌋", "lceil": "⌈", "rceil": "⌉", "quad": "  ", "qquad": "    ",
        "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln", "exp": "exp", "lim": "lim", "min": "min", "max": "max",
        "det": "det", "dim": "dim", "gcd": "gcd", "arcsin": "arcsin", "arccos": "arccos", "arctan": "arctan", "sinh": "sinh", "cosh": "cosh", "tanh": "tanh"
    ]

    private static let doubleStruck: [Character: String] = ["R": "ℝ", "N": "ℕ", "Z": "ℤ", "Q": "ℚ", "C": "ℂ", "P": "ℙ", "H": "ℍ"]
    private static let passThrough: Set<String> = ["text", "mathrm", "mathbf", "mathit", "mathsf", "mathtt", "mathcal", "boldsymbol", "operatorname", "textbf", "textit", "displaystyle", "textstyle"]
    private static let dropped: Set<String> = ["left", "right", "big", "Big", "bigg", "Bigg", "limits", "nolimits"]

    /// The formula as Unicode text.
    static func unicode(_ latex: String) -> String {
        var parser = Parser(chars: Array(latex))
        return parser.sequence(until: nil).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func script(_ text: String, superscript: Bool) -> String {
        let table = superscript ? superscripts : subscripts
        let mapped = text.map { table[$0] }
        if !text.isEmpty, !mapped.contains(where: { $0 == nil }) { return String(mapped.map { $0! }) }
        if text.count <= 1 { return (superscript ? "^" : "_") + text }
        return (superscript ? "^(" : "_(") + text + ")"
    }

    private struct Parser {
        let chars: [Character]
        var i = 0

        init(chars: [Character]) { self.chars = chars }

        /// Reads until `close` (not consumed) or the end.
        mutating func sequence(until close: Character?) -> String {
            var out = ""
            while i < chars.count {
                let c = chars[i]
                if let close, c == close { break }
                switch c {
                case "\\": out += command()
                case "^": i += 1; out += MarkdownMath.script(argument(), superscript: true)
                case "_": i += 1; out += MarkdownMath.script(argument(), superscript: false)
                case "{": i += 1; out += sequence(until: "}"); if i < chars.count { i += 1 }
                case "}": i += 1
                case "~": out += " "; i += 1
                case "&": out += "  "; i += 1
                default: out.append(c); i += 1
                }
            }
            return out
        }

        /// One argument: a {group}, a \command or a single character.
        mutating func argument() -> String {
            while i < chars.count, chars[i] == " " { i += 1 }
            guard i < chars.count else { return "" }
            if chars[i] == "{" {
                i += 1
                let inner = sequence(until: "}")
                if i < chars.count { i += 1 }
                return inner
            }
            if chars[i] == "\\" { return command() }
            let c = chars[i]
            i += 1
            return String(c)
        }

        /// `[n]` right after \\sqrt, or an empty string.
        mutating func optionalBracketArgument() -> String {
            guard i < chars.count, chars[i] == "[" else { return "" }
            i += 1
            var text = ""
            while i < chars.count {
                if chars[i] == "]" { i += 1; break }
                text.append(chars[i])
                i += 1
            }
            return text
        }

        private func isLetter(_ c: Character) -> Bool { c.isLetter }

        mutating func command() -> String {
            i += 1   // the backslash
            guard i < chars.count else { return "" }
            if !isLetter(chars[i]) {
                let c = chars[i]
                i += 1
                switch c {
                case ",", ";", ":": return " "
                case "!": return ""
                case "\\": return "\n"
                case " ": return " "
                default: return String(c)   // \{ \} \% \$ \# \_ \&
                }
            }
            var name = ""
            while i < chars.count, isLetter(chars[i]) { name.append(chars[i]); i += 1 }
            switch name {
            case "frac", "dfrac", "tfrac":
                let a = argument(), b = argument()
                let simple: (String) -> Bool = { $0.count <= 1 || $0.allSatisfy { $0.isLetter || $0.isNumber } }
                return (simple(a) ? a : "(" + a + ")") + "⁄" + (simple(b) ? b : "(" + b + ")")
            case "sqrt":
                let root = optionalBracketArgument()
                let body = argument()
                var lead = "√"
                if root == "3" { lead = "∛" }
                else if root == "4" { lead = "∜" }
                else if !root.isEmpty { lead = MarkdownMath.script(root, superscript: true) + "√" }
                let wrapped = body.count <= 1 ? body : "(\(body))"
                return lead + wrapped
            case "binom":
                let a = argument(), b = argument()
                return "(" + a + " choose " + b + ")"
            case "overline", "bar": return argument() + "\u{0305}"
            case "hat": return argument() + "\u{0302}"
            case "vec": return argument() + "\u{20D7}"
            case "tilde": return argument() + "\u{0303}"
            case "dot": return argument() + "\u{0307}"
            case "mathbb":
                let a = argument()
                return a.count == 1 ? (MarkdownMath.doubleStruck[a.first!] ?? a) : a
            default:
                if MarkdownMath.passThrough.contains(name) { return argument() }
                if MarkdownMath.dropped.contains(name) {
                    if i < chars.count, chars[i] == "." { i += 1 }
                    return ""
                }
                return MarkdownMath.symbols[name] ?? name
            }
        }
    }
}

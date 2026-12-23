//
//  MarkdownHTML.swift
//  SwiftNote — turns parsed Markdown blocks into the HTML the rendered view shows (GitHub style).
//  Pure Foundation so the logic tests can compile it. Nothing here touches the network:
//  math and diagrams are drawn by scripts bundled in the app, symbols by a local scheme handler.
//

import Foundation

enum MarkdownHTML {
    // MARK: Blocks

    static func body(_ blocks: [MarkdownBlock]) -> String {
        var out = ""
        var i = 0
        while i < blocks.count {
            if let list = listItem(blocks[i]) {
                var items = [list]
                var j = i + 1
                while j < blocks.count, let next = listItem(blocks[j]) { items.append(next); j += 1 }
                out += renderList(items)
                i = j
                continue
            }
            out += block(blocks[i])
            i += 1
        }
        return out
    }

    private struct ListItem {
        let indent: Int
        let ordered: Bool
        let html: String
        let isTask: Bool
    }

    private static func listItem(_ block: MarkdownBlock) -> ListItem? {
        switch block {
        case .bullet(let indent, let text):
            return ListItem(indent: indent, ordered: false, html: inline(text), isTask: false)
        case .numbered(let indent, _, let text):
            return ListItem(indent: indent, ordered: true, html: inline(text), isTask: false)
        case .task(let indent, let state, let text, let offset):
            let box: String
            switch state {
            case .open: box = "<input type=\"checkbox\" data-offset=\"\(offset)\"> "
            case .done: box = "<input type=\"checkbox\" data-offset=\"\(offset)\" checked> "
            case .cancelled: box = "<span class=\"cancelled\" data-offset=\"\(offset)\" title=\"Cancelled. Click to reopen\">❌</span> "
            }
            let cls = state == .done ? "<span class=\"done\">" + inline(text) + "</span>" : inline(text)
            return ListItem(indent: indent, ordered: false, html: box + cls, isTask: true)
        default:
            return nil
        }
    }

    /// Builds nested lists from flat items by indent level.
    private static func renderList(_ items: [ListItem]) -> String {
        var out = ""
        var stack: [(indent: Int, ordered: Bool)] = []
        for item in items {
            while let top = stack.last, item.indent < top.indent {
                out += "</li></\(top.ordered ? "ol" : "ul")>"
                stack.removeLast()
            }
            if let top = stack.last, item.indent == top.indent {
                out += "</li>"
            } else {
                stack.append((item.indent, item.ordered))
                out += item.ordered ? "<ol>" : "<ul\(item.isTask ? " class=\"tasks\"" : "")>"
            }
            out += "<li\(item.isTask ? " class=\"task\"" : "")>" + item.html
        }
        while let top = stack.last {
            out += "</li></\(top.ordered ? "ol" : "ul")>"
            stack.removeLast()
        }
        return out
    }

    private static let alertInfo: [String: (symbol: String, title: String)] = [
        "NOTE": ("info.circle", "Note"),
        "TIP": ("lightbulb", "Tip"),
        "IMPORTANT": ("exclamationmark.bubble", "Important"),
        "WARNING": ("exclamationmark.triangle", "Warning"),
        "CAUTION": ("flame", "Caution")
    ]

    private static func block(_ block: MarkdownBlock) -> String {
        switch block {
        case .heading(let level, let text):
            let n = min(max(level, 1), 6)
            return "<h\(n)>\(inline(text))</h\(n)>"
        case .paragraph(let text):
            return "<p>\(inline(text))</p>"
        case .quote(let text):
            return "<blockquote>\(body(MarkdownBlocks.parse(text)))</blockquote>"
        case .alert(let kind, let text):
            let info = alertInfo[kind] ?? alertInfo["NOTE"]!
            return "<div class=\"alert alert-\(kind.lowercased())\"><p class=\"alert-title\">\(symbol(info.symbol)) \(info.title)</p>\(body(MarkdownBlocks.parse(text)))</div>"
        case .code(let language, let text):
            let lang = language.lowercased()
            if lang == "mermaid" {
                return "<div class=\"mermaid-box\"><pre class=\"mermaid\">\(escape(text))</pre></div>"
            }
            let label = language.isEmpty ? "Code" : escape(language)
            return "<div class=\"code\"><div class=\"code-bar\"><span>\(label)</span><button type=\"button\" data-copy>Copy</button></div><pre><code>\(escape(text))</code></pre></div>"
        case .rule:
            return "<hr>"
        case .table(let header, let rows, let align):
            return table(header: header, rows: rows, align: align)
        case .image(let alt, let source):
            return image(alt: alt, source: source)
        case .math(let tex):
            return "<div class=\"math block\" data-tex=\"\(attribute(tex))\">\(escape(tex))</div>"
        case .details(let summary, let blocks):
            return "<details><summary>\(inline(summary))</summary>\(body(blocks))</details>"
        case .blank:
            return ""
        case .bullet, .numbered, .task:
            return ""
        }
    }

    private static func table(header: [String], rows: [[String]], align: [String]) -> String {
        // A column of plain numbers is centred, like the GitHub tables people paste in.
        let numeric = (0..<header.count).map { col -> Bool in
            let cells = rows.compactMap { col < $0.count ? $0[col].trimmingCharacters(in: .whitespaces) : nil }.filter { !$0.isEmpty }
            return !cells.isEmpty && cells.allSatisfy { Double($0.replacingOccurrences(of: ",", with: "")) != nil }
        }
        func cell(_ tag: String, _ text: String, _ col: Int) -> String {
            // A `:---:` row decides the alignment. Without one, a column of plain numbers is centred.
            let chosen = col < align.count ? align[col] : ""
            let style: String
            if !chosen.isEmpty { style = " class=\"a-\(chosen)\"" }
            else { style = col < numeric.count && numeric[col] ? " class=\"num\"" : "" }
            return "<\(tag)\(style)>\(inline(text))</\(tag)>"
        }
        var out = "<div class=\"table-wrap\"><table><thead><tr>"
        for (c, h) in header.enumerated() { out += cell("th", h, c) }
        out += "</tr></thead><tbody>"
        for row in rows {
            out += "<tr>"
            for c in 0..<header.count { out += cell("td", c < row.count ? row[c] : "", c) }
            out += "</tr>"
        }
        return out + "</tbody></table></div>"
    }

    private static func image(alt: String, source: String) -> String {
        let src = source.trimmingCharacters(in: .whitespaces)
        if src.hasPrefix("swiftnote-attachment://") || src.hasPrefix("data:image/") {
            return "<p><img src=\"\(attribute(src))\" alt=\"\(attribute(alt))\"></p>"
        }
        // Remote pictures are never fetched, so a note can't phone home. The address stays a link.
        let label = alt.isEmpty ? src : alt
        return "<p class=\"remote-image\">\(symbol("photo")) <a href=\"\(attribute(src))\">\(escape(label))</a></p>"
    }

    // MARK: Inline

    private static func rx(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static let codeSpanRx = rx("(`+)(.+?)\\1")
    private static let linkRx = rx("\\[([^\\]\\n]+)\\]\\(([^)\\s]+)(?:\\s+&quot;[^&]*&quot;)?\\)")
    private static let boldRx = rx("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1")
    private static let italicStarRx = rx("(?<![*\\w])\\*(?=[^\\s*])(.+?)(?<=[^\\s*])\\*(?![*\\w])")
    private static let italicUnderRx = rx("(?<![_\\w])_(?=[^\\s_])(.+?)(?<=[^\\s_])_(?![_\\w])")
    private static let strikeRx = rx("~~(?=\\S)(.+?)(?<=\\S)~~")
    private static let markRx = rx("==(?=\\S)(.+?)(?<=\\S)==")
    private static let footnoteRx = rx("\\[\\^([^\\]\\s]+)\\]")
    private static let tagRx = rx("(?<![\\w&#/])#([A-Za-z][\\w-]*)")
    private static let autolinkRx = rx("(?<![\"=>\\w])(https?://[^\\s<]+[^\\s<.,;:!?)\\]])")
    private static let htmlTagRx = rx("&lt;(/?)(u|sub|sup|mark|kbd|b|i|em|strong|small|del|ins|s|abbr|code|br|wbr)\\s*(/?)&gt;", [.caseInsensitive])

    static func inline(_ raw: String) -> String {
        var stash: [String] = []
        func hold(_ html: String) -> String {
            stash.append(html)
            return "\u{E000}\(stash.count - 1)\u{E001}"
        }
        var text = EmojiData.replaceShortcodes(in: raw)

        // 1. Code spans, formulas and symbols are set aside so nothing below touches their insides.
        text = replace(codeSpanRx, in: text) { ns, m in
            hold("<code>\(escape(ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)))</code>")
        }
        var withMath = ""
        for part in MarkdownMath.segments(text) {
            switch part {
            case .text(let t): withMath += t
            case .math(let tex): withMath += hold("<span class=\"math\" data-tex=\"\(attribute(tex))\">\(escape(tex))</span>")
            }
        }
        var withSymbols = ""
        for part in MarkdownSymbols.segments(withMath) {
            switch part {
            case .text(let t): withSymbols += t
            case .symbol(let name): withSymbols += hold(symbol(name))
            }
        }

        // 2. Escape, then let a short list of HTML tags (no attributes) through.
        text = escape(withSymbols)
        text = replace(htmlTagRx, in: text) { ns, m in
            let closing = ns.substring(with: m.range(at: 1))
            let tag = ns.substring(with: m.range(at: 2)).lowercased()
            return tag == "br" || tag == "wbr" ? "<\(tag)>" : "<\(closing)\(tag)>"
        }

        // 3. Markdown inline styles.
        text = replace(linkRx, in: text) { ns, m in
            let label = ns.substring(with: m.range(at: 1))
            let url = unescape(ns.substring(with: m.range(at: 2)))
            guard allowedLink(url) else { return label }
            return hold("<a href=\"\(attribute(url))\">\(label)</a>")
        }
        text = replace(autolinkRx, in: text) { ns, m in
            let url = unescape(ns.substring(with: m.range(at: 1)))
            return hold("<a href=\"\(attribute(url))\">\(escape(url))</a>")
        }
        text = replace(boldRx, in: text) { ns, m in "<strong>\(ns.substring(with: m.range(at: 2)))</strong>" }
        text = replace(italicStarRx, in: text) { ns, m in "<em>\(ns.substring(with: m.range(at: 1)))</em>" }
        text = replace(italicUnderRx, in: text) { ns, m in "<em>\(ns.substring(with: m.range(at: 1)))</em>" }
        text = replace(strikeRx, in: text) { ns, m in "<del>\(ns.substring(with: m.range(at: 1)))</del>" }
        text = replace(markRx, in: text) { ns, m in "<mark>\(ns.substring(with: m.range(at: 1)))</mark>" }
        text = replace(footnoteRx, in: text) { ns, m in "<sup class=\"fn\">\(ns.substring(with: m.range(at: 1)))</sup>" }
        text = replace(tagRx, in: text) { ns, m in "<span class=\"tag\">#\(ns.substring(with: m.range(at: 1)))</span>" }

        // 4. Put the set-aside pieces back (they can nest, so repeat while any remain).
        for _ in 0..<4 where text.contains("\u{E000}") {
            text = replace(rx("\u{E000}(\\d+)\u{E001}"), in: text) { ns, m in
                let index = Int(ns.substring(with: m.range(at: 1))) ?? -1
                return stash.indices.contains(index) ? stash[index] : ""
            }
        }
        return text
    }

    /// `<span class="sf">` is painted by a mask the app serves from the real SF Symbol.
    static func symbol(_ name: String) -> String {
        let safe = name.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "_" }
        return "<span class=\"sf\" style=\"--sf:url(swiftnote-web://app/symbol/\(safe).png)\" role=\"img\" aria-label=\"\(safe)\"></span>"
    }

    static func allowedLink(_ url: String) -> Bool {
        let lower = url.lowercased()
        return ["http://", "https://", "mailto:", "swiftnote://", "swiftnote-attachment://", "#"].contains { lower.hasPrefix($0) }
    }

    // MARK: Escaping helpers

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    /// Safe inside a double-quoted HTML attribute.
    static func attribute(_ s: String) -> String { escape(s).replacingOccurrences(of: "'", with: "&#39;") }

    private static func replace(_ regex: NSRegularExpression, in text: String,
                                with make: (NSString, NSTextCheckingResult) -> String) -> String {
        let ns = text as NSString
        var out = ""
        var last = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            out += make(ns, m)
            last = m.range.location + m.range.length
        }
        return out + ns.substring(from: last)
    }
}

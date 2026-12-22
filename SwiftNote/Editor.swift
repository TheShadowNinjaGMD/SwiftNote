//
//  Editor.swift
//  SwiftNote — the text editor (NSTextView), formatting actions, Markdown preview,
//  dictation controls.
//

import SwiftUI
import AppKit

// MARK: - Formatting controller (talks to the NSTextView)
@MainActor
final class EditorController: ObservableObject {
    weak var textView: NSTextView?

    func focus() {
        guard let tv = textView else { return }
        tv.window?.makeFirstResponder(tv)
    }

    /// Types `text` at the caret, replacing the selection.
    func insert(_ text: String) {
        guard let tv = textView else { return }
        let range = tv.selectedRange()
        guard range.location != NSNotFound, tv.shouldChangeText(in: range, replacementString: text) else { return }
        tv.replaceCharacters(in: range, with: text)
        tv.didChangeText()
        tv.setSelectedRange(NSRange(location: range.location + (text as NSString).length, length: 0))
        focus()
    }

    /// Starts a new table at the caret, with the first heading selected so you can type over it.
    func insertTable() {
        guard let tv = textView else { return }
        let range = tv.selectedRange()
        guard range.location != NSNotFound else { return }
        let ns = tv.string as NSString
        let lineStart = ns.lineRange(for: NSRange(location: min(range.location, ns.length), length: 0)).location
        let atLineStart = range.location == lineStart
        let table = MarkdownTables.template()
        let text = (atLineStart ? "" : "\n") + table + "\n"
        guard tv.shouldChangeText(in: range, replacementString: text) else { return }
        tv.replaceCharacters(in: range, with: text)
        tv.didChangeText()
        let first = range.location + (atLineStart ? 0 : 1) + 2
        tv.setSelectedRange(NSRange(location: first, length: "Column 1".count))
        focus()
    }

    /// Puts the caret at a UTF-16 offset (used when a template says where to start typing).
    func placeCaret(at offset: Int) {
        guard let tv = textView else { return }
        let location = min(max(0, offset), (tv.string as NSString).length)
        tv.setSelectedRange(NSRange(location: location, length: 0))
        tv.scrollRangeToVisible(tv.selectedRange())
        focus()
    }

    /// Wraps the selection (or the word at the caret) in Markdown markers; unwraps when already wrapped.
    func wrap(_ open: String, _ close: String? = nil) {
        guard let tv = textView else { return }
        let close = close ?? open
        let ns = tv.string as NSString
        var range = tv.selectedRange()
        guard range.location != NSNotFound else { return }

        if range.length == 0 {
            let word = tv.selectionRange(forProposedRange: range, granularity: .selectByWord)
            if word.length > 0 { range = word }
        }

        let replacement: String
        var caretInside = false
        if range.length == 0 {
            replacement = open + close
            caretInside = true
        } else {
            let selected = ns.substring(with: range)
            if selected.hasPrefix(open), selected.hasSuffix(close), selected.count >= open.count + close.count {
                replacement = String(selected.dropFirst(open.count).dropLast(close.count))
            } else {
                replacement = open + selected + close
            }
        }

        guard tv.shouldChangeText(in: range, replacementString: replacement) else { return }
        tv.replaceCharacters(in: range, with: replacement)
        tv.didChangeText()
        if caretInside {
            tv.setSelectedRange(NSRange(location: range.location + (open as NSString).length, length: 0))
        } else {
            tv.setSelectedRange(NSRange(location: range.location, length: (replacement as NSString).length))
        }
        focus()
    }

    /// Adds (or removes) a prefix such as "- " or "# " on every selected line.
    func prefixLines(_ prefix: String) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        let lineRange = ns.lineRange(for: tv.selectedRange())
        let block = ns.substring(with: lineRange)
        var lines = block.components(separatedBy: "\n")
        let hadTrailingNewline = block.hasSuffix("\n")
        if hadTrailingNewline { lines.removeLast() }

        let allPrefixed = !lines.isEmpty && lines.allSatisfy { $0.hasPrefix(prefix) }
        let converted = lines.map { allPrefixed ? String($0.dropFirst(prefix.count)) : prefix + $0 }
        let replacement = converted.joined(separator: "\n") + (hadTrailingNewline ? "\n" : "")

        guard tv.shouldChangeText(in: lineRange, replacementString: replacement) else { return }
        tv.replaceCharacters(in: lineRange, with: replacement)
        tv.didChangeText()
        tv.setSelectedRange(NSRange(location: lineRange.location, length: (replacement as NSString).length - (hadTrailingNewline ? 1 : 0)))
        focus()
    }
}


// MARK: - Live Markdown styling (markers stay visible but dimmed; content is actually bold / italic / underlined…)
@MainActor
enum MarkdownStyler {
    private static func rx(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        // Patterns are constants, so a failure here is a programming error.
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static let heading = rx("^(#{1,6})[ \\t]+(.*)$", [.anchorsMatchLines])
    private static let boldItalic = rx("\\*\\*\\*(?=\\S)(.+?)(?<=\\S)\\*\\*\\*")
    private static let bold = rx("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1")
    private static let italicStar = rx("(?<![\\*\\w])\\*(?=[^\\s\\*])([^\\*\\n]+?)(?<=[^\\s\\*])\\*(?![\\*\\w])")
    private static let italicUnder = rx("(?<![_\\w])_(?=[^\\s_])([^_\\n]+?)(?<=[^\\s_])_(?![_\\w])")
    private static let strike = rx("~~(?=\\S)(.+?)(?<=\\S)~~")
    private static let underline = rx("<u>(.+?)</u>", [.caseInsensitive])
    private static let code = rx("`([^`\\n]+)`")
    private static let quote = rx("^(>[ \\t]?)(.*)$", [.anchorsMatchLines])
    private static let bullet = rx("^([ \\t]*(?:[-*+]|\\d+\\.)[ \\t]+)", [.anchorsMatchLines])
    private static let link = rx("\\[([^\\]\\n]+)\\]\\(([^)\\n]+)\\)")
    private static let taskItem = rx("^([ \\t]*(?:[-*+][ \\t]+)?)(\\[[ xX]\\]|✅|❌)(?!\\()(?:([ \\t]+)(.*))?$", [.anchorsMatchLines])
    private static let rule = rx("^[ \\t]*([-*_])(?:[ \\t]*\\1){2,}[ \\t]*$", [.anchorsMatchLines])
    private static let tableRow = rx("^[ \\t]*\\|.*$", [.anchorsMatchLines])
    private static let tableDivider = rx("^[ \\t]*\\|?[ \\t:]*-{3,}[-|\\t :]*$", [.anchorsMatchLines])
    private static let image = rx("(!)\\[([^\\]\\n]*)\\]\\(([^)\\n]+)\\)")
    private static let tag = rx("(?<![\\w#&/\\\\])#([\\p{L}][\\p{L}\\p{N}_/-]*)")
    private static let highlight = rx("(?<!sf)==(?=\\S)((?:(?!sf==).)+?)(?<=\\S)==")
    private static let mathBlock = rx("\\$\\$.+?\\$\\$", [.dotMatchesLineSeparators])
    private static let mathInline = rx("(?<![\\\\$])\\$(?![\\s$])[^$\\n]+?(?<![\\s\\\\])\\$(?![\\d$])")
    private static let symbolRef = rx("(sf==)([A-Za-z0-9][A-Za-z0-9.]*)")
    private static let alertMark = rx("^[ \\t]*>[ \\t]*(\\[![A-Za-z]+\\])", [.anchorsMatchLines])
    private static let bareURL = rx("(?<![(<\\[\"'])\\bhttps?://[^\\s<>)\\]]+")
    private static let htmlComment = rx("<!--.*?-->")
    private static let footnote = rx("\\[\\^[^\\]\\n]+\\](:?)")
    private static let noteLink = rx("\\[\\[([^\\[\\]\\n|]+)(?:\\|([^\\[\\]\\n]+))?\\]\\]")

    /// `linkTitles`: the note titles that exist (as `NoteLinks.key` values), so links to missing notes look different.
    static func apply(to tv: NSTextView, baseFont: NSFont, paragraph: NSParagraphStyle, accent: NSColor, linkTitles: Set<String> = []) {
        guard let storage = tv.textStorage, storage.length > 0, !tv.hasMarkedText() else { return }
        let text = storage.string
        let full = NSRange(location: 0, length: (text as NSString).length)
        let dim = NSColor.tertiaryLabelColor
        let fm = NSFontManager.shared
        let fenced = MarkdownBlocks.fencedRanges(in: text)
        let monoFont = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize * 0.92, weight: .regular)

        let savedSelection = tv.selectedRanges
        storage.beginEditing()
        // Reset to the plain look first.
        storage.setAttributes([.font: baseFont, .paragraphStyle: paragraph, .foregroundColor: NSColor.labelColor], range: full)

        func trait(_ t: NSFontTraitMask, _ range: NSRange) {
            guard range.length > 0 else { return }
            storage.enumerateAttribute(.font, in: range) { value, r, _ in
                let f = (value as? NSFont) ?? baseFont
                storage.addAttribute(.font, value: fm.convert(f, toHaveTrait: t), range: r)
            }
        }
        func scale(_ factor: CGFloat, _ range: NSRange) {
            guard range.length > 0 else { return }
            storage.enumerateAttribute(.font, in: range) { value, r, _ in
                let f = (value as? NSFont) ?? baseFont
                storage.addAttribute(.font, value: fm.convert(f, toSize: baseFont.pointSize * factor), range: r)
            }
        }
        func dimMarkers(_ whole: NSRange, content: NSRange) {
            let before = NSRange(location: whole.location, length: content.location - whole.location)
            let afterStart = content.location + content.length
            let after = NSRange(location: afterStart, length: whole.location + whole.length - afterStart)
            if before.length > 0 { storage.addAttribute(.foregroundColor, value: dim, range: before) }
            if after.length > 0 { storage.addAttribute(.foregroundColor, value: dim, range: after) }
        }
        func each(_ regex: NSRegularExpression, _ body: (NSTextCheckingResult) -> Void) {
            regex.enumerateMatches(in: text, options: [], range: full) { m, _, _ in
                guard let m = m, !fenced.contains(where: { NSLocationInRange(m.range.location, $0) }) else { return }
                body(m)
            }
        }

        // Block level
        each(heading) { m in
            let level = m.range(at: 1).length
            let factors: [CGFloat] = [1.6, 1.4, 1.25, 1.15, 1.08, 1.0]
            scale(factors[min(level, 6) - 1], m.range)
            trait(.boldFontMask, m.range)
            storage.addAttribute(.foregroundColor, value: dim, range: m.range(at: 1))
        }
        each(quote) { m in
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: m.range(at: 2))
            storage.addAttribute(.foregroundColor, value: dim, range: m.range(at: 1))
            trait(.italicFontMask, m.range(at: 2))
        }
        each(bullet) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 1))
        }
        each(taskItem) { m in
            let box = m.range(at: 2)
            let checked = (text as NSString).substring(with: box) != "[ ]"
            storage.addAttribute(.foregroundColor, value: accent, range: box)
            // Clicking the box flips it (handled in the coordinator).
            if let url = MarkdownEdit.taskURL(offset: box.location) { storage.addAttribute(.link, value: url, range: box) }
            let rest = m.range(at: 4)
            if checked, rest.location != NSNotFound, rest.length > 0 {
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: rest)
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: rest)
            }
        }
        each(rule) { m in
            storage.addAttribute(.foregroundColor, value: dim, range: m.range)
        }
        each(mathBlock) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range)
            storage.addAttribute(.font, value: monoFont, range: m.range)
        }
        each(mathInline) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range)
        }
        each(symbolRef) { m in
            storage.addAttribute(.foregroundColor, value: dim, range: m.range(at: 1))
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 2))
        }
        each(alertMark) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 1))
            storage.addAttribute(.font, value: fm.convert(baseFont, toHaveTrait: .boldFontMask), range: m.range(at: 1))
        }
        each(tableRow) { m in
            storage.addAttribute(.font, value: NSFont.monospacedSystemFont(ofSize: baseFont.pointSize * 0.88, weight: .regular), range: m.range)
        }
        each(tableDivider) { m in
            storage.addAttribute(.foregroundColor, value: dim, range: m.range)
        }

        // Inline
        each(boldItalic) { m in
            trait(.boldFontMask, m.range(at: 1)); trait(.italicFontMask, m.range(at: 1))
            dimMarkers(m.range, content: m.range(at: 1))
        }
        each(bold) { m in
            trait(.boldFontMask, m.range(at: 2))
            dimMarkers(m.range, content: m.range(at: 2))
        }
        each(italicStar) { m in
            trait(.italicFontMask, m.range(at: 1)); dimMarkers(m.range, content: m.range(at: 1))
        }
        each(italicUnder) { m in
            trait(.italicFontMask, m.range(at: 1)); dimMarkers(m.range, content: m.range(at: 1))
        }
        each(strike) { m in
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 1))
            dimMarkers(m.range, content: m.range(at: 1))
        }
        each(underline) { m in
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 1))
            dimMarkers(m.range, content: m.range(at: 1))
        }
        each(code) { m in
            let mono = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize * 0.92, weight: .regular)
            storage.addAttribute(.font, value: mono, range: m.range(at: 1))
            storage.addAttribute(.backgroundColor, value: NSColor.labelColor.withAlphaComponent(0.09), range: m.range(at: 1))
            dimMarkers(m.range, content: m.range(at: 1))
        }
        each(link) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 1))
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 1))
            storage.addAttribute(.foregroundColor, value: dim, range: m.range(at: 2))
            // Links to attached files open the file when clicked.
            let target = (text as NSString).substring(with: m.range(at: 2))
            let isWeb = target.hasPrefix("http://") || target.hasPrefix("https://") || target.hasPrefix("mailto:")
            if target.hasPrefix(AttachmentRefs.prefix) || isWeb, let url = URL(string: target) {
                storage.addAttribute(.link, value: url, range: m.range(at: 1))
            }
        }
        each(highlight) { m in
            storage.addAttribute(.backgroundColor, value: NSColor.systemYellow.withAlphaComponent(0.35), range: m.range(at: 1))
            dimMarkers(m.range, content: m.range(at: 1))
        }
        each(bareURL) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range)
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range)
            if let url = URL(string: (text as NSString).substring(with: m.range)) { storage.addAttribute(.link, value: url, range: m.range) }
        }
        each(footnote) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range)
            storage.addAttribute(.baselineOffset, value: m.range(at: 1).length == 0 ? 4 : 0, range: m.range)
        }
        each(htmlComment) { m in
            storage.addAttribute(.foregroundColor, value: dim, range: m.range)
        }
        each(tag) { m in
            // #tags read as accent-coloured chips of text; the note's tag list is built from them elsewhere.
            storage.addAttribute(.foregroundColor, value: accent, range: m.range)
            storage.addAttribute(.font, value: fm.convert(baseFont, toHaveTrait: .boldFontMask), range: m.range)
        }
        each(image) { m in
            // ![alt](source): the "!" fades; the alt text is the link that opens the picture.
            storage.addAttribute(.foregroundColor, value: dim, range: m.range(at: 1))
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 2))
            let target = MarkdownBlocks.imageSource((text as NSString).substring(with: m.range(at: 3)))
            let local = target.hasPrefix("/") || target.hasPrefix("file://")
            let web = target.hasPrefix("http://") || target.hasPrefix("https://")
            if m.range(at: 2).length > 0, !target.hasPrefix(AttachmentRefs.prefix), local || web {
                let url = local && !target.hasPrefix("file://") ? URL(fileURLWithPath: target) : URL(string: target)
                if let url { storage.addAttribute(.link, value: url, range: m.range(at: 2)) }
            }
        }
        each(noteLink) { m in
            let ns = text as NSString
            let title = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
            let shown = m.range(at: 2).location == NSNotFound ? m.range(at: 1) : m.range(at: 2)
            let exists = linkTitles.contains(NoteLinks.key(title))
            // The brackets (and the part before a "|") fade; the shown words look like a link.
            storage.addAttribute(.foregroundColor, value: dim, range: m.range)
            storage.addAttribute(.foregroundColor, value: exists ? accent : accent.withAlphaComponent(0.55), range: shown)
            storage.addAttribute(.underlineStyle,
                                 value: exists ? NSUnderlineStyle.single.rawValue : (NSUnderlineStyle.single.rawValue | NSUnderlineStyle.patternDot.rawValue),
                                 range: shown)
            if let url = NoteLinkRouter.url(forTitle: title) { storage.addAttribute(.link, value: url, range: shown) }
        }
        // Fenced code blocks: plain monospace on a tinted band, with the fences themselves faded.
        for block in fenced {
            storage.setAttributes([.font: monoFont, .paragraphStyle: paragraph, .foregroundColor: NSColor.labelColor,
                                   .backgroundColor: NSColor.labelColor.withAlphaComponent(0.07)], range: block)
            (text as NSString).enumerateSubstrings(in: block, options: .byLines) { line, lineRange, _, _ in
                let t = (line ?? "").trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("```") || t.hasPrefix("~~~") { storage.addAttribute(.foregroundColor, value: dim, range: lineRange) }
            }
        }
        storage.endEditing()
        if tv.selectedRanges != savedSelection { tv.selectedRanges = savedSelection }

        // Text typed next should use the plain look, not whatever styling the character before it has.
        tv.typingAttributes = [.font: baseFont, .paragraphStyle: paragraph, .foregroundColor: NSColor.labelColor]
    }
}

// MARK: - NSTextView wrapper
struct NoteTextEditor: NSViewRepresentable {
    @Binding var text: String
    var controller: EditorController? = nil
    var listensForFocus = false
    var forceLight = false
    @ObservedObject private var settings = AppSettings.shared

    init(text: Binding<String>, controller: EditorController? = nil, listensForFocus: Bool = false, forceLight: Bool = false) {
        self._text = text
        self.controller = controller
        self.listensForFocus = listensForFocus
        self.forceLight = forceLight
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        guard let tv = scroll.documentView as? NSTextView else { return scroll }
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.drawsBackground = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.textContainerInset = NSSize(width: 12, height: 14)
        tv.linkTextAttributes = [.cursor: NSCursor.pointingHand]   // our own colours are already on the link text
        tv.string = text
        context.coordinator.lastSent = text
        if forceLight { tv.appearance = NSAppearance(named: .aqua) }

        controller?.textView = tv
        context.coordinator.attach(to: tv)
        applyStyle(tv, coordinator: context.coordinator, force: true)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? NSTextView else { return }
        context.coordinator.parent = self
        controller?.textView = tv

        // The text view is the source of truth while the user types: never overwrite it with the
        // value we just sent up (SwiftUI may deliver it a beat later), or the caret jumps.
        let isOwnEcho = (text == context.coordinator.lastSent)
        if tv.string != text && !isOwnEcho {
            context.coordinator.lastSent = text
            let selection = tv.selectedRange()
            let oldLength = (tv.string as NSString).length
            tv.string = text
            let newLength = (text as NSString).length
            let isTyping = tv.window?.firstResponder === tv
            let wasAtEnd = !isTyping && selection.location >= oldLength
            let location = wasAtEnd ? newLength : min(selection.location, newLength)
            tv.setSelectedRange(NSRange(location: location, length: 0))
            applyStyle(tv, coordinator: context.coordinator, force: true)
            if !isTyping { tv.scrollRangeToVisible(tv.selectedRange()) }
        } else {
            applyStyle(tv, coordinator: context.coordinator, force: false)
        }
    }

    // MARK: Styling
    /// Re-applies live Markdown styling after an edit.
    func restyle(_ tv: NSTextView) {
        guard settings.liveMarkdown else { return }
        let font = Self.font(size: CGFloat(settings.fontSize), design: settings.editorFontDesign)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = CGFloat(settings.lineSpacing)
        MarkdownStyler.apply(to: tv, baseFont: font, paragraph: paragraph, accent: NSColor(settings.accentColor),
                             linkTitles: NoteLinks.titleKeys(NoteManager.shared.linkTargets()))
    }

    static func font(size: CGFloat, design: String) -> NSFont {
        let base = NSFont.systemFont(ofSize: size)
        switch EditorFontDesign(rawValue: design) ?? .standard {
        case .standard: return base
        case .mono:     return NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        case .serif:
            if let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: size) { return f }
            return base
        case .rounded:
            if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f }
            return base
        }
    }

    private func applyStyle(_ tv: NSTextView, coordinator: Coordinator, force: Bool) {
        let key = "\(settings.fontSize)|\(settings.lineSpacing)|\(settings.editorFontDesign)|\(settings.spellCheck)|\(settings.smartQuotes)|\(settings.autoCorrect)|\(settings.liveMarkdown)|\(settings.accentHex)"
        guard force || key != coordinator.styleKey else { return }
        coordinator.styleKey = key

        let font = Self.font(size: CGFloat(settings.fontSize), design: settings.editorFontDesign)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = CGFloat(settings.lineSpacing)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .paragraphStyle: paragraph, .foregroundColor: NSColor.labelColor
        ]
        tv.font = font
        tv.defaultParagraphStyle = paragraph
        tv.typingAttributes = attributes
        if settings.liveMarkdown {
            MarkdownStyler.apply(to: tv, baseFont: font, paragraph: paragraph, accent: NSColor(settings.accentColor),
                                 linkTitles: NoteLinks.titleKeys(NoteManager.shared.linkTargets()))
        } else if let storage = tv.textStorage, storage.length > 0 {
            storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        }
        tv.isContinuousSpellCheckingEnabled = settings.spellCheck
        tv.isAutomaticSpellingCorrectionEnabled = settings.autoCorrect
        tv.isAutomaticQuoteSubstitutionEnabled = settings.smartQuotes
    }

    // MARK: Coordinator
    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NoteTextEditor
        var styleKey = ""
        var lastSent = ""
        private var observer: NSObjectProtocol?

        init(_ parent: NoteTextEditor) { self.parent = parent }

        func attach(to textView: NSTextView) {
            guard parent.listensForFocus else { return }
            observer = NotificationCenter.default.addObserver(forName: .focusEditor, object: nil, queue: .main) { [weak textView] _ in
                guard let tv = textView else { return }
                tv.window?.makeFirstResponder(tv)
            }
        }

        /// [[Note links]] and attachment links.
        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            let url = (link as? URL) ?? (link as? String).flatMap { URL(string: $0) }
            guard let url else { return false }
            if let offset = MarkdownEdit.taskOffset(url) {
                if let change = MarkdownEdit.toggleTask(in: textView.string, at: offset),
                   textView.shouldChangeText(in: change.range, replacementString: change.replacement) {
                    textView.replaceCharacters(in: change.range, with: change.replacement)
                    textView.didChangeText()
                }
                return true
            }
            if NoteLinkRouter.open(url) { return true }
            if url.scheme == "http" || url.scheme == "https" || url.scheme == "mailto" || url.isFileURL {
                NSWorkspace.shared.open(url)
                return true
            }
            return false
        }

        /// Enter keeps a list going: the next bullet, number, checkbox or quote mark; Enter on an empty one ends the list.
        /// Replaces a table with its tidied version and puts the caret where the edit says.
        private func apply(_ edit: MarkdownTables.Edit, in tv: NSTextView) {
            guard tv.shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return }
            tv.replaceCharacters(in: edit.range, with: edit.replacement)
            tv.didChangeText()
            tv.setSelectedRange(NSRange(location: edit.caret, length: edit.selectionLength))
            tv.scrollRangeToVisible(tv.selectedRange())
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            let selection = textView.selectedRange()
            guard selection.length == 0, !textView.hasMarkedText() else { return false }
            // Tables: Tab and Shift-Tab move between cells, Enter adds a row.
            let autoFormat = AppSettings.shared.markdownAutoFormat
            if autoFormat, selector == #selector(NSResponder.insertTab(_:)) || selector == #selector(NSResponder.insertBacktab(_:)) {
                guard let edit = MarkdownTables.tab(in: textView.string, caret: selection.location,
                                                    backwards: selector == #selector(NSResponder.insertBacktab(_:))) else { return false }
                apply(edit, in: textView)
                return true
            }
            guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
            if autoFormat, let edit = MarkdownTables.enter(in: textView.string, caret: selection.location) {
                apply(edit, in: textView)
                return true
            }
            let ns = textView.string as NSString
            let lineRange = ns.lineRange(for: selection)
            var end = NSMaxRange(lineRange)
            if end > lineRange.location, ns.character(at: end - 1) == 10 { end -= 1 }
            guard selection.location == end else { return false }
            let content = NSRange(location: lineRange.location, length: end - lineRange.location)
            switch MarkdownEdit.continuation(forLine: ns.substring(with: content)) {
            case .none: return false
            case .insert(let prefix):
                textView.insertText("\n" + prefix, replacementRange: selection)
                return true
            case .clear:
                textView.insertText("", replacementRange: content)
                return true
            }
        }

        /// `[x] ` at the start of a line becomes ✅, `[xx] ` becomes ❌ and `:tada:` becomes 🎉 as you type.
        private func convertTypedMark(in tv: NSTextView) -> Bool {
            guard AppSettings.shared.markdownAutoFormat else { return false }
            if let undo = tv.undoManager, undo.isUndoing || undo.isRedoing { return false }
            let selection = tv.selectedRange()
            guard selection.length == 0, selection.location > 0, !tv.hasMarkedText() else { return false }
            let ns = tv.string as NSString
            let lineStart = ns.lineRange(for: NSRange(location: selection.location - 1, length: 0)).location
            let prefix = ns.substring(with: NSRange(location: lineStart, length: selection.location - lineStart))
            guard let change = MarkdownEdit.autoMark(linePrefix: prefix) else { return false }
            let range = NSRange(location: lineStart + change.range.location, length: change.range.length)
            guard tv.shouldChangeText(in: range, replacementString: change.replacement) else { return false }
            tv.replaceCharacters(in: range, with: change.replacement)
            tv.didChangeText()
            return true
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            if convertTypedMark(in: tv) { return }   // the edit it made comes back through here
            lastSent = tv.string
            if parent.text != tv.string { parent.text = tv.string }
            parent.restyle(tv)
            if !DictationManager.shared.isRecording { SoundManager.shared.play(.keyTap) }
        }
    }
}

<<<<<<< HEAD
// MARK: - Markdown preview
struct MarkdownPreviewView: View {
    let text: String
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                row(line.trimmingCharacters(in: .whitespaces))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func row(_ line: String) -> some View {
        if line.hasPrefix("### ") {
            inline(String(line.dropFirst(4))).font(.system(size: 15, weight: .semibold)).padding(.top, 4)
        } else if line.hasPrefix("## ") {
            inline(String(line.dropFirst(3))).font(.system(size: 17, weight: .bold)).padding(.top, 6)
        } else if line.hasPrefix("# ") {
            inline(String(line.dropFirst(2))).font(.system(size: 20, weight: .heavy)).padding(.top, 8)
        } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(Color.primary.opacity(0.6)).frame(width: 5, height: 5).padding(.top, 7)
                inline(String(line.dropFirst(2)))
            }
        } else if line.hasPrefix("> ") {
            HStack(spacing: 8) {
                Rectangle().fill(settings.accentColor).frame(width: 3)
                inline(String(line.dropFirst(2))).foregroundStyle(.secondary)
            }
        } else if line.hasPrefix("---") {
            Divider().padding(.vertical, 4)
        } else if line.isEmpty {
            Spacer().frame(height: 4)
        } else {
            inline(line)
        }
    }

    private func parse(_ raw: String) -> AttributedString {
        (try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(raw)
    }

    /// Markdown inline styles plus <u>underline</u>.
    private func inline(_ raw: String) -> Text {
        // Built as one AttributedString, because joining Text values with + is deprecated on macOS 26.
        let parts = raw.components(separatedBy: "<u>")
        var result = parse(parts[0])
        for part in parts.dropFirst() {
            let pieces = part.components(separatedBy: "</u>")
            var underlined = parse(pieces[0])
            underlined[AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self] = .single
            result.append(underlined)
            if pieces.count > 1 { result.append(parse(pieces.dropFirst().joined(separator: "</u>"))) }
        }
        return Text(result)
    }
}

=======
>>>>>>> origin/main
// MARK: - Dictation controls (mic button, level meter, save / cancel)
struct DictationControls: View {
    var getText: (() -> String)? = nil
    var setText: ((String) -> Void)? = nil

    @ObservedObject private var dictation = DictationManager.shared
    @ObservedObject private var settings = AppSettings.shared

    private var elapsedText: String {
        let total = Int(dictation.elapsed)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var body: some View {
        HStack(spacing: 8) {
            if !settings.dictationEnabled {
                Image(systemName: "mic.slash.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .frame(width: 28, height: 24)
                    .help("Dictation is turned off in Settings")
            } else {
                Button(action: toggle) {
                    Group {
                        if dictation.isRecording {
                            WaveformView(levels: Array(dictation.levels.suffix(14)), width: 56, height: 22)
                        } else if dictation.isTranscribing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "mic.fill").font(.system(size: 14))
                        }
                    }
                    .frame(width: dictation.isRecording ? 56 : 28, height: 24)
                }
                .buttonStyle(.plain)
                .foregroundStyle(dictation.isRecording ? Color.red : settings.accentColor)
                .help(helpText)

                if dictation.isRecording {
                    Text(elapsedText)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Button { dictation.stopAndSave() } label: {
                        Label("Save", systemImage: "square.and.arrow.down")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(SoftButtonStyle(tint: .green))
                    .help("Stop and save the dictation as a .md file")
                    .accessibilityLabel("Stop and save dictation")

                    Button { dictation.stop() } label: {
                        Image(systemName: "stop.circle.fill").font(.system(size: 16))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.red)
                    .help("Stop dictation and keep the text in the note (no file is written)")
                } else if dictation.isTranscribing {
                    Text("Transcribing…").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .fixedSize()
    }

    private var helpText: String {
        dictation.isRecording ? "Stop dictation" : "Start dictation (\(settings.dictationEngine.shortTitle))"
    }

    private func toggle() {
        if dictation.isRecording {
            dictation.stop()
        } else {
            dictation.start(into: getText, set: setText)
        }
    }
}

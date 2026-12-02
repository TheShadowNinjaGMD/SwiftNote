import AppKit
import Foundation
import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

//
//  SwiftNote — on-device writing help.
//
//  • Smart "Add to Calendar": reads a note such as "dentist next Tue 3pm at Clinic" and fills in the event.
//  • Assist menu: improve, shorten, expand, friendlier, professional, summarise, bullets.
//  • Fix spelling & grammar: Apple Intelligence when it is available, otherwise the macOS spell checker.
//
//  Everything runs on the Mac. Apple Intelligence needs macOS 26 on a supported Mac with the feature turned on;
//  without it, SwiftNote falls back to the system spell checker and date detector, so nothing here is required.
//

// MARK: - Availability

enum AppleIntelligence {
    /// True when the on-device language model can answer right now.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    /// A short, human reason the model can't be used, for tooltips and menus.
    static var unavailableReason: String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return ""
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible: return "This Mac doesn't support Apple Intelligence."
                case .appleIntelligenceNotEnabled: return "Turn on Apple Intelligence in System Settings."
                case .modelNotReady: return "Apple Intelligence is still getting ready. Try again soon."
                @unknown default: return "Apple Intelligence isn't available right now."
                }
            }
        }
        #endif
        return "Needs macOS 26 with Apple Intelligence turned on."
    }

    /// Runs a prompt through the on-device model and returns plain text.
    static func respond(instructions: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt)
            return response.content
        }
        #endif
        throw AIError.unavailable
    }
}

enum AIError: LocalizedError {
    case unavailable
    case empty
    case changed

    var errorDescription: String? {
        switch self {
        case .unavailable: return AppleIntelligence.unavailableReason
        case .empty: return "There's no text to work on."
        case .changed: return "The note changed while working. Try again."
        }
    }
}

// MARK: - Smart calendar

struct EventDraft {
    var title: String
    var start: Date?
    var end: Date?
    var location: String
    var usedAppleIntelligence: Bool
}

enum SmartCalendar {
    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    @Generable
    struct GeneratedEvent {
        @Guide(description: "A short event title without any date or time words, for example 'Dentist appointment'.")
        var title: String
        @Guide(description: "Start in local time as yyyy-MM-dd'T'HH:mm, for example 2026-12-03T15:00. Empty if the text names no date or time.")
        var start: String
        @Guide(description: "Length in minutes if stated, otherwise 0.")
        var durationMinutes: Int
        @Guide(description: "The place if one is named, otherwise empty.")
        var location: String
    }
    #endif

    private static let isoFormats = ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"]

    static func parseISO(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        for format in isoFormats {
            f.dateFormat = format
            if let d = f.date(from: trimmed) { return d }
        }
        return nil
    }

    /// Builds an event from free text. Never throws: it falls back to the system date detector.
    static func draft(from text: String, defaultMinutes: Int, now: Date = Date()) async -> EventDraft {
        let clipped = String(text.prefix(2500))
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), AppleIntelligence.isAvailable {
            if let ai = try? await aiDraft(from: clipped, defaultMinutes: defaultMinutes, now: now) { return ai }
        }
        #endif
        return detectorDraft(from: clipped, defaultMinutes: defaultMinutes, now: now)
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    private static func aiDraft(from text: String, defaultMinutes: Int, now: Date) async throws -> EventDraft? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "EEEE yyyy-MM-dd HH:mm"
        let instructions = """
        You turn a short personal note into a calendar event. \
        The current local date and time is \(f.string(from: now)) in time zone \(TimeZone.current.identifier). \
        Resolve words like 'tomorrow', 'next Tuesday' or 'at 3' relative to that. \
        Use only what the note says. Leave start empty when no date or time is mentioned.
        """
        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(to: text, generating: GeneratedEvent.self)
        let g = response.content
        let title = g.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let start = parseISO(g.start)
        var end: Date?
        if let start {
            let minutes = g.durationMinutes > 0 ? g.durationMinutes : max(5, defaultMinutes)
            end = start.addingTimeInterval(Double(minutes) * 60)
        }
        return EventDraft(title: title, start: start, end: end,
                          location: g.location.trimmingCharacters(in: .whitespacesAndNewlines),
                          usedAppleIntelligence: true)
    }
    #endif

    /// Offline fallback: NSDataDetector finds the first date, and the rest of the first line becomes the title.
    static func detectorDraft(from text: String, defaultMinutes: Int, now: Date = Date()) -> EventDraft {
        let firstLine = text.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? text
        var title = firstLine
        var start: Date?
        var end: Date?
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
            let whole = NSRange(text.startIndex..., in: text)
            if let match = detector.matches(in: text, options: [], range: whole).first(where: { ($0.date ?? .distantPast) >= now.addingTimeInterval(-60) })
                ?? detector.matches(in: text, options: [], range: whole).first,
               let date = match.date {
                start = date
                let length = match.duration > 0 ? match.duration : Double(max(5, defaultMinutes)) * 60
                end = date.addingTimeInterval(length)
                let ns = firstLine as NSString
                let lineRange = NSRange(location: 0, length: ns.length)
                if let lineMatch = detector.matches(in: firstLine, options: [], range: lineRange).first {
                    title = ns.replacingCharacters(in: lineMatch.range, with: "")
                }
            }
        }
        title = title
            .replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:-–—@").union(.whitespacesAndNewlines))
        if title.isEmpty { title = String(firstLine.prefix(60)) }
        return EventDraft(title: String(title.prefix(80)), start: start, end: end, location: "", usedAppleIntelligence: false)
    }
}

// MARK: - Text assist

enum AssistAction: String, CaseIterable, Identifiable {
    case fixGrammar, improve, shorten, expand, friendlier, professional, summarise, bullets

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fixGrammar: return "Fix spelling & grammar"
        case .improve: return "Improve writing"
        case .shorten: return "Make shorter"
        case .expand: return "Add detail"
        case .friendlier: return "Friendlier tone"
        case .professional: return "More professional"
        case .summarise: return "Summarise"
        case .bullets: return "Turn into bullets"
        }
    }

    var symbol: String {
        switch self {
        case .fixGrammar: return "textformat.abc.dottedunderline"
        case .improve: return "wand.and.stars"
        case .shorten: return "arrow.down.right.and.arrow.up.left"
        case .expand: return "arrow.up.left.and.arrow.down.right"
        case .friendlier: return "face.smiling"
        case .professional: return "briefcase"
        case .summarise: return "text.alignleft"
        case .bullets: return "list.bullet"
        }
    }

    /// Only spelling and grammar has an offline fallback.
    var needsAppleIntelligence: Bool { self != .fixGrammar }

    var instruction: String {
        switch self {
        case .fixGrammar:
            return "Correct spelling, grammar and punctuation. Keep the author's wording, tone and meaning. Do not add or remove ideas."
        case .improve:
            return "Improve clarity and flow. Keep the meaning, the author's voice and roughly the same length."
        case .shorten:
            return "Make the text noticeably shorter while keeping every important point."
        case .expand:
            return "Add a little helpful detail and smoother sentences without inventing facts."
        case .friendlier:
            return "Rewrite in a warm, friendly tone. Keep the meaning."
        case .professional:
            return "Rewrite in a clear, polite, professional tone. Keep the meaning."
        case .summarise:
            return "Summarise in a few short sentences."
        case .bullets:
            return "Turn the text into a concise Markdown bullet list, one idea per line, each starting with '- '."
        }
    }
}

@MainActor
enum TextAssist {
    struct Outcome {
        var text: String
        var usedAppleIntelligence: Bool
        var changes: Int
    }

    private static let systemRules = """
    You are a careful editor inside a notes app. The text may contain Markdown, links, code and names. \
    Keep all Markdown syntax, links, code, numbers, names and line breaks exactly as they are unless the task needs a change. \
    Reply with only the revised text: no quotes, no preface and no explanation.
    """

    static func run(_ action: AssistAction, on text: String) async throws -> Outcome {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AIError.empty }

        if AppleIntelligence.isAvailable {
            let parts = chunks(of: text, limit: 3000)
            var output = ""
            for part in parts {
                if part.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { output += part; continue }
                let reply = try await AppleIntelligence.respond(
                    instructions: systemRules + " Task: " + action.instruction,
                    prompt: part)
                output += restoreEdges(of: part, in: clean(reply))
            }
            return Outcome(text: output, usedAppleIntelligence: true, changes: output == text ? 0 : 1)
        }

        guard action == .fixGrammar else { throw AIError.unavailable }
        let fixed = SpellFix.fix(text)
        return Outcome(text: fixed.text, usedAppleIntelligence: false, changes: fixed.count)
    }

    /// Models sometimes wrap the answer in quotes or code fences.
    private static func clean(_ reply: String) -> String {
        var s = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```"), s.hasSuffix("```"), s.count > 6 {
            s = String(s.dropFirst(3).dropLast(3))
            if let nl = s.firstIndex(of: "\n"), !s[s.startIndex..<nl].contains(" ") { s = String(s[s.index(after: nl)...]) }
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return s
    }

    /// Keeps the leading and trailing whitespace of the original chunk so line breaks between paragraphs survive.
    private static func restoreEdges(of original: String, in revised: String) -> String {
        let lead = original.prefix(while: { $0.isWhitespace || $0.isNewline })
        let tail = String(original.reversed().prefix(while: { $0.isWhitespace || $0.isNewline }).reversed())
        return String(lead) + revised + tail
    }

    /// Splits long text on paragraph breaks so each piece fits the model's context.
    static func chunks(of text: String, limit: Int) -> [String] {
        guard text.count > limit else { return [text] }
        var result: [String] = []
        var current = ""
        for paragraph in text.components(separatedBy: "\n\n") {
            let piece = current.isEmpty ? paragraph : "\n\n" + paragraph
            if current.count + piece.count > limit, !current.isEmpty {
                result.append(current)
                current = paragraph
            } else {
                current += piece
            }
            while current.count > limit {
                let cut = current.index(current.startIndex, offsetBy: limit)
                result.append(String(current[..<cut]))
                current = String(current[cut...])
            }
        }
        if !current.isEmpty { result.append(current) }
        // Re-join with the separators the split removed.
        return result.enumerated().map { index, part in index == result.count - 1 ? part : part + "\n\n" }
    }
}

// MARK: - Spell checker fallback

@MainActor
enum SpellFix {
    /// Fixes misspelled words with the system spell checker. Skips code, links, names, acronyms and the user's custom words.
    static func fix(_ text: String) -> (text: String, count: Int) {
        let checker = NSSpellChecker.shared
        let tag = NSSpellChecker.uniqueSpellDocumentTag()
        defer { checker.closeSpellDocument(withTag: tag) }

        let ns = text as NSString
        let protected = protectedRanges(in: text)
        let custom = Set(TranscriptCleaner.customWords().map { $0.lowercased() })
        let language = checker.language()

        var edits: [(NSRange, String)] = []
        var location = 0
        while location < ns.length {
            let range = checker.checkSpelling(of: text, startingAt: location, language: nil, wrap: false,
                                              inSpellDocumentWithTag: tag, wordCount: nil)
            if range.location == NSNotFound || range.length == 0 { break }
            location = range.location + range.length
            let word = ns.substring(with: range)
            if shouldSkip(word, range: range, protected: protected, custom: custom) { continue }
            if let fix = checker.correction(forWordRange: range, in: text, language: language, inSpellDocumentWithTag: tag),
               !fix.isEmpty, fix != word {
                edits.append((range, fix))
            }
        }

        guard !edits.isEmpty else { return (text, 0) }
        let result = NSMutableString(string: text)
        for (range, fix) in edits.reversed() { result.replaceCharacters(in: range, with: fix) }
        return (result as String, edits.count)
    }

    private static func protectedRanges(in text: String) -> [NSRange] {
        let patterns = ["`[^`]*`", #"https?://\S+"#, #"\]\([^)]*\)"#, #"[\w.+-]+@[\w-]+\.[\w.]+"#]
        let whole = NSRange(text.startIndex..., in: text)
        var ranges: [NSRange] = []
        for pattern in patterns {
            guard let re = try? NSRegularExpression(pattern: pattern) else { continue }
            ranges += re.matches(in: text, options: [], range: whole).map { $0.range }
        }
        return ranges
    }

    private static func shouldSkip(_ word: String, range: NSRange, protected: [NSRange], custom: Set<String>) -> Bool {
        if custom.contains(word.lowercased()) { return true }
        if word.rangeOfCharacter(from: .decimalDigits) != nil { return true }
        if word.rangeOfCharacter(from: CharacterSet(charactersIn: "_/\\@#.")) != nil { return true }
        // Acronyms (API, SQL) and camelCase identifiers (SwiftNote, macOS) are almost always intentional.
        let letters = word.filter { $0.isLetter }
        if letters.count >= 2, letters.allSatisfy({ $0.isUppercase }) { return true }
        if word.dropFirst().contains(where: { $0.isUppercase }) { return true }
        return protected.contains { NSIntersectionRange($0, range).length > 0 }
    }
}

// MARK: - Editor integration

extension EditorController {
    /// The selection, or the whole note when nothing is selected.
    func assistTarget() -> (range: NSRange, text: String, isSelection: Bool)? {
        guard let tv = textView else { return nil }
        let ns = tv.string as NSString
        let selected = tv.selectedRange()
        if selected.location != NSNotFound, selected.length > 0 {
            return (selected, ns.substring(with: selected), true)
        }
        return (NSRange(location: 0, length: ns.length), tv.string, false)
    }

    /// Replaces `range` with `replacement` only if the text there is still `expected`. The change is undoable.
    func replaceIfUnchanged(range: NSRange, expected: String, with replacement: String) -> Bool {
        guard let tv = textView else { return false }
        let ns = tv.string as NSString
        guard NSMaxRange(range) <= ns.length, ns.substring(with: range) == expected else { return false }
        guard tv.shouldChangeText(in: range, replacementString: replacement) else { return false }
        tv.replaceCharacters(in: range, with: replacement)
        tv.didChangeText()
        tv.setSelectedRange(NSRange(location: range.location, length: (replacement as NSString).length))
        return true
    }
}

/// The ✨ Assist button that sits next to "Add to Calendar / Reminder".
struct AssistMenu: View {
    @ObservedObject var editor: EditorController
    @State private var busy = false
    @State private var available = AppleIntelligence.isAvailable

    var body: some View {
        Menu {
            Button { run(.fixGrammar) } label: { Label(AssistAction.fixGrammar.title, systemImage: AssistAction.fixGrammar.symbol) }
            Divider()
            ForEach(AssistAction.allCases.filter { $0 != .fixGrammar }) { action in
                Button { run(action) } label: { Label(action.title, systemImage: action.symbol) }
                    .disabled(!available)
            }
            if !available {
                Divider()
                Text(AppleIntelligence.unavailableReason)
            }
        } label: {
            Label(busy ? "Working…" : "Assist", systemImage: "sparkles")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(SoftButtonStyle(tint: .purple))
        .fixedSize()
        .disabled(busy)
        .help("Fix spelling and grammar, or rewrite the selection (or the whole note) on this Mac")
        .onAppear { available = AppleIntelligence.isAvailable }
    }

    private func run(_ action: AssistAction) {
        guard !busy, let target = editor.assistTarget() else { return }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                let outcome = try await TextAssist.run(action, on: target.text)
                guard editor.replaceIfUnchanged(range: target.range, expected: target.text, with: outcome.text) else {
                    ToastCenter.shared.show("❌ The note changed while working. Try again.")
                    return
                }
                let scope = target.isSelection ? "selection" : "note"
                if action == .fixGrammar {
                    if outcome.usedAppleIntelligence {
                        ToastCenter.shared.show(outcome.changes == 0 ? "✅ Looks good already" : "✅ Fixed your \(scope)")
                    } else {
                        ToastCenter.shared.show(outcome.changes == 0 ? "✅ No spelling mistakes found"
                                                : "✅ Fixed \(outcome.changes) spelling mistake\(outcome.changes == 1 ? "" : "s")")
                    }
                } else {
                    ToastCenter.shared.show("✅ \(action.title) done. Press ⌘Z to undo")
                }
            } catch {
                ToastCenter.shared.show("❌ \(error.localizedDescription)")
            }
        }
    }
}

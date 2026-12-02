//
//  TranscriptFormatter.swift
//  SwiftNote — formatting applied once a dictation has finished: numbers and units, days and months,
//  acronyms, spoken lists and paragraph breaks. An optional Apple Intelligence pass then smooths
//  punctuation and paragraphs on this Mac, and is only kept if it didn't change what was said.
//

import Foundation

enum TranscriptFormatter {
    // MARK: Rules that always work
    static func format(_ input: String) -> String {
        var text = input
        text = replace("(\\S)\\s*\\bat sign\\b\\s*(\\S)", in: text, with: "$1@$2")
        text = replace("(?<=[A-Za-z0-9]) dot (com|org|net|io|dev|app|edu|gov)\\b", in: text, with: ".$1")
        text = replace("(\\d+(?:\\.\\d+)?)\\s*(?:percent|per cent)\\b", in: text, with: "$1%")
        text = replace("(\\d+(?:\\.\\d+)?)\\s+dollars?\\b", in: text, with: "\\$$1")
        text = formatClockTimes(text)
        text = fixCase(text)
        text = numberedLists(text)
        text = paragraphs(text)
        return text
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return text }
        return re.stringByReplacingMatches(in: text, options: [], range: NSRange(text.startIndex..., in: text), withTemplate: template)
    }

    /// "3 pm", "3:30 p.m." become "3 PM", "3:30 PM".
    static func formatClockTimes(_ input: String) -> String {
        guard let re = try? NSRegularExpression(pattern: "\\b(\\d{1,2})(?::(\\d{2}))?\\s*([ap])\\.?\\s?m\\b", options: .caseInsensitive) else { return input }
        var result = input
        let ns = input as NSString
        for m in re.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length)).reversed() {
            let hour = ns.substring(with: m.range(at: 1))
            let minutes = m.range(at: 2).location == NSNotFound ? "" : ":" + ns.substring(with: m.range(at: 2))
            let half = ns.substring(with: m.range(at: 3)).uppercased() + "M"
            guard let whole = Range(m.range, in: result) else { continue }
            result.replaceSubrange(whole, with: "\(hour)\(minutes) \(half)")
        }
        return result
    }

    private static let properCase: [String: String] = [
        "monday": "Monday", "tuesday": "Tuesday", "wednesday": "Wednesday", "thursday": "Thursday",
        "friday": "Friday", "saturday": "Saturday", "sunday": "Sunday",
        "january": "January", "february": "February", "april": "April", "june": "June", "july": "July",
        "august": "August", "september": "September", "october": "October", "november": "November", "december": "December",
        "ai": "AI", "api": "API", "url": "URL", "usb": "USB", "pdf": "PDF", "gps": "GPS", "ceo": "CEO",
        "ui": "UI", "ux": "UX", "html": "HTML", "css": "CSS", "json": "JSON", "sql": "SQL",
        "ios": "iOS", "macos": "macOS", "iphone": "iPhone", "ipad": "iPad", "github": "GitHub"
    ]

    /// Days, months and well-known acronyms and product names.
    static func fixCase(_ input: String) -> String {
        let words = properCase.keys.joined(separator: "|")
        guard let re = try? NSRegularExpression(pattern: "\\b(\(words))\\b", options: .caseInsensitive) else { return input }
        var result = input
        let ns = input as NSString
        for m in re.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length)).reversed() {
            guard let fixed = properCase[ns.substring(with: m.range).lowercased()], let r = Range(m.range, in: result) else { continue }
            result.replaceSubrange(r, with: fixed)
        }
        return result
    }

    private static let numberWords: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10
    ]

    /// "Number one milk. Number two eggs." becomes a numbered list. Needs two or more markers, so
    /// "that's number one on my list" is left alone.
    static func numberedLists(_ input: String) -> String {
        let pattern = "(^|[.!?:]\\s+|\\n)(?:number|item)\\s+(one|two|three|four|five|six|seven|eight|nine|ten|\\d{1,2})\\b[,.:]?\\s*"
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return input }
        let ns = input as NSString
        let matches = re.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length))
        guard matches.count >= 2 else { return input }
        var result = input
        for m in matches.reversed() {
            let lead = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
            let token = ns.substring(with: m.range(at: 2)).lowercased()
            guard let n = numberWords[token] ?? Int(token), let r = Range(m.range, in: result) else { continue }
            let newline = (lead.isEmpty && m.range.location == 0) ? "" : (lead.hasSuffix("\n") ? "" : "\n")
            result.replaceSubrange(r, with: lead + newline + "\(n). ")
        }
        return capitaliseListItems(result)
    }

    private static func capitaliseListItems(_ input: String) -> String {
        guard let re = try? NSRegularExpression(pattern: "(^|\\n)(\\d{1,2}\\. )(\\p{Ll})") else { return input }
        var result = input
        let ns = input as NSString
        for m in re.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length)).reversed() {
            guard let r = Range(m.range(at: 3), in: result) else { continue }
            result.replaceSubrange(r, with: ns.substring(with: m.range(at: 3)).uppercased())
        }
        return result
    }

    /// A long run of speech with no breaks gets a paragraph every few sentences.
    static func paragraphs(_ input: String, sentencesPerParagraph: Int = 4, minimumSentences: Int = 7) -> String {
        guard !input.contains("\n"),
              let re = try? NSRegularExpression(pattern: "(?<=[.!?])\\s+(?=\\p{Lu})") else { return input }
        let ns = input as NSString
        let gaps = re.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length))
        guard gaps.count + 1 >= minimumSentences else { return input }
        var result = input
        for (index, gap) in gaps.enumerated().reversed() where (index + 1) % sentencesPerParagraph == 0 {
            guard let r = Range(gap.range, in: result) else { continue }
            result.replaceSubrange(r, with: "\n\n")
        }
        return result
    }

    // MARK: Apple Intelligence pass
    /// Punctuation, capitals and paragraph breaks from the on-device model. Returns nil unless the result keeps
    /// the same words, so the model can't add, drop or answer anything.
    static func aiPolish(_ text: String) async -> String? {
        let core = text.trimmed()
        guard wordList(core).count >= 12, AppleIntelligence.isAvailable else { return nil }
        let instructions = """
        You tidy up dictated text. Add punctuation, capital letters and paragraph breaks where they belong. \
        Keep every word the speaker said, in order. Do not add, remove, reword or answer anything. \
        Keep any Markdown, lists and line breaks that are already there. Reply with only the text.
        """
        guard let reply = try? await AppleIntelligence.respond(instructions: instructions, prompt: core) else { return nil }
        let polished = reply.trimmed()
        guard keepsWords(original: core, polished: polished) else { return nil }
        let leading = String(text.prefix(while: { $0.isWhitespace }))
        let trailing = String(text.reversed().prefix(while: { $0.isWhitespace }).reversed())
        return leading + polished + trailing
    }

    /// Lower-cased words with punctuation and Markdown marks removed.
    static func wordList(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'’")).inverted)
            .filter { !$0.isEmpty }
    }

    /// True when `polished` is the same words as `original`. Small differences (a split number, a list digit) are allowed.
    static func keepsWords(original: String, polished: String) -> Bool {
        let a = wordList(original), b = wordList(polished)
        guard !a.isEmpty, !b.isEmpty else { return false }
        let ratio = Double(b.count) / Double(a.count)
        guard ratio >= 0.9, ratio <= 1.1 else { return false }
        var remaining: [String: Int] = [:]
        for word in a { remaining[word, default: 0] += 1 }
        var shared = 0
        for word in b where (remaining[word] ?? 0) > 0 {
            remaining[word]! -= 1
            shared += 1
        }
        return Double(shared) / Double(a.count) >= 0.92
    }
}

//
//  NoteInsights.swift
//  SwiftNote — tasks and tag ideas pulled out of a note. These are the fallbacks used when
//  Apple Intelligence isn't available, and they are good enough to stand on their own.
//  Pure logic (Foundation only).
//

import Foundation

enum TaskExtractor {
    private static let checkbox = try! NSRegularExpression(pattern: "^\\s*(?:[-*+]\\s+)?\\[ \\]\\s+(.+)$")
    private static let labelled = try! NSRegularExpression(pattern: "^\\s*(?:[-*+]\\s+)?(?:todo|to do|to-do|action|task)\\s*[:\\-]\\s*(.+)$", options: [.caseInsensitive])
    private static let phrased = try! NSRegularExpression(pattern: "^\\s*(?:[-*+]\\s+)?(?:remember to|don't forget to|dont forget to|need to|have to|must|i should|we should)\\s+(.+)$", options: [.caseInsensitive])

    /// Open tasks written in a note, in order, without duplicates.
    static func extract(from text: String) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for line in text.components(separatedBy: .newlines) {
            let ns = line as NSString
            let all = NSRange(location: 0, length: ns.length)
            for rx in [checkbox, labelled, phrased] {
                guard let m = rx.firstMatch(in: line, range: all) else { continue }
                var task = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
                task = task.trimmingCharacters(in: CharacterSet(charactersIn: ".;,"))
                guard task.count >= 2 else { break }
                if rx === phrased { task = task.prefix(1).uppercased() + task.dropFirst() }
                if seen.insert(task.lowercased()).inserted { out.append(task) }
                break
            }
        }
        return out
    }
}

enum TagSuggester {
    private static let stop: Set<String> = [
        "about", "above", "after", "again", "also", "among", "because", "been", "before", "being", "between", "both",
        "cannot", "could", "didn", "does", "doesn", "doing", "done", "down", "during", "each", "even", "every", "from",
        "have", "having", "here", "into", "just", "like", "make", "many", "more", "most", "much", "must", "need", "never",
        "only", "other", "over", "same", "should", "since", "some", "still", "such", "than", "that", "their", "them",
        "then", "there", "these", "they", "thing", "things", "this", "those", "through", "under", "until", "very",
        "want", "were", "what", "when", "where", "which", "while", "will", "with", "within", "without", "would", "your",
        "http", "https", "www", "todo"
    ]

    private static let url = try! NSRegularExpression(pattern: "https?://\\S+")
    private static let code = try! NSRegularExpression(pattern: "`[^`]*`")

    /// Up to `limit` lowercase tags: tags the user already has that the text mentions, then words that repeat.
    static func suggest(from text: String, existing: [String], limit: Int = 5) -> [String] {
        var clean = text
        for rx in [url, code] {
            clean = rx.stringByReplacingMatches(in: clean, range: NSRange(location: 0, length: (clean as NSString).length), withTemplate: " ")
        }
        let words = clean.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { $0.count >= 4 }
        var counts: [String: Int] = [:]
        for w in words where !stop.contains(w) { counts[w, default: 0] += 1 }

        var out: [String] = []
        for tag in existing {
            let t = tag.lowercased()
            if counts[t] != nil, !out.contains(t) { out.append(t) }
        }
        let ranked = counts.filter { $0.value >= 2 }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        for (word, _) in ranked where !out.contains(word) { out.append(word) }
        return Array(out.prefix(limit))
    }
}

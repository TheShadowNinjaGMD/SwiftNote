//
//  DateSniffer.swift
//  SwiftNote — spots an upcoming date or time in a note ("lunch with Sam on Friday at 1pm")
//  so the editor can offer to add it to Calendar or Reminders. Runs entirely on this Mac.
//

import Foundation

struct FoundDate: Equatable {
    let date: Date
    /// The words that were read as a date, exactly as written in the note.
    let matchedText: String
    /// False when the note gave a day but no time, so `date` carries the default hour.
    let hasTime: Bool
    /// Seconds, when the note gave a span such as "2-3pm". Nil otherwise.
    let duration: TimeInterval?
}

enum DateSniffer {
    /// Hour used when a note names a day but no time.
    static let defaultHour = 9
    private static let maxCharacters = 4000

    /// The first date in `text` that is today or later. Past dates are ignored because nobody wants a reminder for them.
    /// `skipping` lets the caller drop dates that are already dealt with (added to Calendar or Reminders), so the next one is offered.
    static func find(in text: String, now: Date = Date(), calendar: Calendar = .current,
                     skipping: (FoundDate) -> Bool = { _ in false }) -> FoundDate? {
        let sample = String(text.prefix(maxCharacters))
        guard sample.contains(where: { $0.isNumber || $0.isLetter }),
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }

        let today = calendar.startOfDay(for: now)
        let range = NSRange(sample.startIndex..., in: sample)
        for match in detector.matches(in: sample, options: [], range: range) {
            guard let date = match.date, let span = Range(match.range, in: sample) else { continue }
            let words = String(sample[span])
            guard isWorthOffering(words) else { continue }
            let timed = mentionsTime(words)
            var when = date
            if !timed { when = settingHour(defaultHour, on: date, calendar: calendar) }
            // A bare time like "3pm" is read as today. If that has already passed, the note means the next one.
            if when < now, timed, calendar.isDate(when, inSameDayAs: now) {
                when = calendar.date(byAdding: .day, value: 1, to: when) ?? when
            }
            guard when >= today else { continue }
            let found = FoundDate(date: when, matchedText: words, hasTime: timed,
                                  duration: match.duration > 0 ? match.duration : nil)
            if skipping(found) { continue }
            return found
        }
        return nil
    }

    /// True when the matched words include a clock time ("3pm", "15:30", "noon", "at 9").
    static func mentionsTime(_ words: String) -> Bool {
        let lower = words.lowercased()
        if lower.range(of: "\\d{1,2}:\\d{2}", options: .regularExpression) != nil { return true }
        if lower.range(of: "\\b\\d{1,2}\\s?(?:a|p)\\.?m\\b", options: .regularExpression) != nil { return true }
        if lower.range(of: "\\b(?:noon|midnight|o'clock|oclock|morning|afternoon|evening|tonight)\\b", options: .regularExpression) != nil { return true }
        if lower.range(of: "\\bat\\s+\\d{1,2}\\b", options: .regularExpression) != nil { return true }
        return false
    }

    /// Filters out matches that are numbers or single words the detector over-reads ("2024", "now", "may").
    static func isWorthOffering(_ words: String) -> Bool {
        let trimmed = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return false }
        if trimmed.allSatisfy({ $0.isNumber }) { return false }
        let vague: Set<String> = ["now", "today", "may", "mar", "sat", "sun", "mon", "wed", "march"]
        if vague.contains(trimmed.lowercased()) { return false }
        return true
    }

    /// A short label for a chip: "Fri 5 Dec, 3 PM" or just "Fri 5 Dec" when no time was given.
    static func label(for found: FoundDate) -> String {
        let day = found.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        guard found.hasTime else { return day }
        return day + ", " + found.date.formatted(date: .omitted, time: .shortened)
    }

    private static func settingHour(_ hour: Int, on date: Date, calendar: Calendar) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: date)
        parts.hour = hour
        parts.minute = 0
        return calendar.date(from: parts) ?? date
    }
}

// MARK: - Dates that were already added
/// Remembers which dates in which notes went to Calendar or Reminders, so the chip never offers them twice.
enum HandledDates {
    static let limit = 400

    /// The note's first non-empty line, lowercased and cut short: enough to tell notes apart without storing their text.
    static func snippet(_ noteText: String) -> String {
        let line = noteText.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return String(line.trimmingCharacters(in: .whitespaces).lowercased().prefix(60))
    }

    /// One key per minute and note.
    static func key(date: Date, noteText: String) -> String {
        "\(Int(date.timeIntervalSince1970 / 60))|\(snippet(noteText))"
    }

    static func adding(_ key: String, to keys: [String]) -> [String] {
        var out = keys.filter { $0 != key }
        out.append(key)
        return out.count > limit ? Array(out.suffix(limit)) : out
    }

    static func decode(_ stored: String) -> [String] { stored.isEmpty ? [] : stored.components(separatedBy: "\n") }
    static func encode(_ keys: [String]) -> String { keys.joined(separator: "\n") }
}

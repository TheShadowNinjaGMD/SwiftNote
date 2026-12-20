import Foundation

/// What the daily brief is allowed to know. Built by the app from unlocked notes, Calendar and Reminders.
struct BriefFacts: Equatable {
    var name: String
    var now: Date
    var editedYesterday: [String] = []
    var openTasks: [String] = []
    var events: [String] = []
    var reminders: [String] = []
    var hasDailyNote: Bool = false
    var noteCount: Int = 0
}

struct BriefText: Codable, Equatable {
    var greeting: String
    var summary: String
    var madeByAI: Bool
}

enum DayPart: String {
    case morning, afternoon, evening, night
}

/// Pure writing logic for the greeting and the short, fun daily summary. No AppKit, so it is unit-tested.
enum BriefWriter {
    static let maxSummary = 240

    static func partOfDay(hour: Int) -> DayPart {
        switch hour {
        case 5..<12: return .morning
        case 12..<17: return .afternoon
        case 17..<22: return .evening
        default: return .night
        }
    }

    static func part(of date: Date, calendar: Calendar = .current) -> DayPart {
        partOfDay(hour: calendar.component(.hour, from: date))
    }

    /// First name only, from a full name like "Anay Patro". Empty when there's nothing usable.
    static func firstName(_ full: String) -> String {
        full.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
    }

    static func greeting(name: String, part: DayPart) -> String {
        let hello: String
        switch part {
        case .morning: hello = "Good morning"
        case .afternoon: hello = "Good afternoon"
        case .evening: hello = "Good evening"
        case .night: hello = "Burning the midnight oil"
        }
        let n = firstName(name)
        return n.isEmpty ? hello : "\(hello), \(n)"
    }

    /// One brief per day and part of day, so it stays put while the person works and refreshes when the day moves on.
    static func cacheKey(now: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: now)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)-\(part(of: now, calendar: calendar).rawValue)"
    }

    static let instructions = """
    You write a tiny daily briefing for a notes app. Reply with one to two short sentences, at most 40 words in total. \
    Be warm, playful and a little witty, with at most one emoji. Use only the facts you are given and never invent any. \
    Do not greet the person (the app already does), do not use lists or quotes, and do not mention that you are an AI.
    """

    static func prompt(_ f: BriefFacts, calendar: Calendar = .current) -> String {
        var lines = ["Time of day: \(part(of: f.now, calendar: calendar).rawValue)"]
        lines.append("Notes in the app: \(f.noteCount)")
        lines.append("Today's daily note exists: \(f.hasDailyNote ? "yes" : "no")")
        if !f.editedYesterday.isEmpty { lines.append("Notes edited yesterday: " + f.editedYesterday.prefix(3).joined(separator: "; ")) }
        if !f.openTasks.isEmpty { lines.append("Open tasks (\(f.openTasks.count)): " + f.openTasks.prefix(3).joined(separator: "; ")) }
        if !f.events.isEmpty { lines.append("Calendar today (\(f.events.count)): " + f.events.prefix(3).joined(separator: "; ")) }
        if !f.reminders.isEmpty { lines.append("Reminders due today (\(f.reminders.count)): " + f.reminders.prefix(3).joined(separator: "; ")) }
        return lines.joined(separator: "\n") + "\nWrite the summary."
    }

    /// Cleans a model reply: trims, strips wrapping quotes, takes the first paragraph and caps the length.
    static func clean(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = s.components(separatedBy: "\n\n").first { s = first }
        s = s.replacingOccurrences(of: "\n", with: " ")
        while let c = s.first, "\"“”'`*".contains(c) { s.removeFirst() }
        while let c = s.last, "\"“”'`*".contains(c) { s.removeLast() }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if s.count > maxSummary {
            let cut = s.prefix(maxSummary)
            if let end = cut.lastIndex(where: { ".!?".contains($0) }) { s = String(cut[...end]) }
            else { s = String(cut).trimmingCharacters(in: .whitespaces) + "…" }
        }
        return s
    }

    private static func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? one : many }

    /// The brief without Apple Intelligence: real facts, a light touch of humour, and a line that varies by day.
    static func fallback(_ f: BriefFacts, calendar: Calendar = .current) -> BriefText {
        let part = part(of: f.now, calendar: calendar)
        let day = calendar.ordinality(of: .day, in: .year, for: f.now) ?? 0
        var bits: [String] = []

        if !f.events.isEmpty {
            let n = f.events.count
            let first = f.events[0]
            bits.append(n == 1 ? "One thing on the calendar: \(first)." : "\(n) things on the calendar, starting with \(first).")
        }
        if !f.reminders.isEmpty {
            let n = f.reminders.count
            bits.append("\(n) \(plural(n, "reminder is", "reminders are")) due today.")
        }
        if !f.openTasks.isEmpty {
            let n = f.openTasks.count
            bits.append("\(n) open \(plural(n, "task is", "tasks are")) waiting in your notes.")
        }
        if bits.isEmpty, let last = f.editedYesterday.first {
            bits.append("Yesterday you were working on “\(last)”. Pick it back up?")
        }

        let empty: [String] = [
            "A clear day. Suspiciously clear. Write something down before it changes its mind. ✨",
            "Nothing is due, so every note you write today is a bonus. 📝",
            "Your to-do list is taking a day off. Let's give your ideas the spotlight. 💡",
            "No plans on record. Perfect: a blank page has never said no. 🌱",
        ]
        let tails: [DayPart: [String]] = [
            .morning: ["Coffee first, then conquer. ☕️", "Small steps count. Start with the easy one. 🚶", "Today is a fresh page. 📄"],
            .afternoon: ["Halfway there. Keep the momentum. 🚀", "A quick note now saves a long search later. 🔎", "You've got this. 💪"],
            .evening: ["Wrap up the loose ends, then rest. 🌙", "Jot tomorrow's first step before you sign off. ✍️", "Nearly done. Finish strong. 🏁"],
            .night: ["Park your thoughts in a note and let them sleep. 😴", "Late ideas deserve a home. Write them down. 🌌", "Past midnight? The notes will wait. 🦉"],
        ]
        var text: String
        if bits.isEmpty {
            text = empty[((day % empty.count) + empty.count) % empty.count]
        } else {
            let pool = tails[part] ?? []
            let tail = pool.isEmpty ? "" : " " + pool[((day % pool.count) + pool.count) % pool.count]
            text = bits.prefix(2).joined(separator: " ") + tail
        }
        if !f.hasDailyNote && part == .morning && !bits.isEmpty { text += " Today's note is one click away." }
        return BriefText(greeting: greeting(name: f.name, part: part), summary: clean(text) ?? text, madeByAI: false)
    }
}

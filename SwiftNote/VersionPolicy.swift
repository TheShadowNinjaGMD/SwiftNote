//
//  VersionPolicy.swift
//  SwiftNote — when to keep a snapshot of a note, and which old snapshots to drop.
//  Pure logic (Foundation only).
//

import Foundation

enum VersionPolicy {
    /// At most one automatic snapshot per note in this many seconds.
    static let minGap: TimeInterval = 300
    static let maxVersions = 60

    /// Whether the text a note had *before* an edit should be saved as a version.
    static func shouldSnapshot(lastSnapshot: Date?, previousText: String, newText: String, now: Date) -> Bool {
        guard previousText != newText else { return false }
        guard !previousText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard let last = lastSnapshot else { return true }
        return now.timeIntervalSince(last) >= minGap
    }

    /// Which snapshots to keep (by index in `dates`): everything from the last day, then the newest per day for a
    /// month, then the newest per month. Never more than `maxVersions`, newest first.
    static func keep(_ dates: [Date], now: Date, calendar: Calendar = .current) -> Set<Int> {
        let order = dates.indices.sorted { dates[$0] > dates[$1] }
        var kept: [Int] = []
        var seenDays = Set<DateComponents>()
        var seenMonths = Set<DateComponents>()
        for i in order {
            let age = now.timeIntervalSince(dates[i])
            if age <= 86_400 {
                kept.append(i)
            } else if age <= 30 * 86_400 {
                let day = calendar.dateComponents([.year, .month, .day], from: dates[i])
                if seenDays.insert(day).inserted { kept.append(i) }
            } else {
                let month = calendar.dateComponents([.year, .month], from: dates[i])
                if seenMonths.insert(month).inserted { kept.append(i) }
            }
        }
        return Set(kept.prefix(maxVersions))
    }

    /// A one-line summary for the list, such as "+12 words".
    static func change(from old: String, to new: String) -> String {
        let a = old.split(whereSeparator: { $0.isWhitespace }).count
        let b = new.split(whereSeparator: { $0.isWhitespace }).count
        let d = b - a
        if d == 0 { return old == new ? "same" : "edited" }
        return d > 0 ? "+\(d) words" : "\(d) words"
    }
}

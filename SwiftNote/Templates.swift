//
//  Templates.swift
//  SwiftNote — note templates and the daily note.
//  Tokens: {{title}} {{date}} {{time}} {{weekday}} {{date:yyyy-MM-dd}} {{cursor}}.
//  Pure logic (Foundation only).
//

import Foundation

struct NoteTemplate: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var symbol: String
    var body: String
}

enum TemplateEngine {
    struct Result: Equatable {
        var text: String
        /// Where the caret should start, in UTF-16 units (the end of the text when the template has no {{cursor}}).
        var cursor: Int
    }

    private static let token = try! NSRegularExpression(pattern: "\\{\\{([a-zA-Z]+)(?::([^{}]+))?\\}\\}")

    private static func formatter(_ calendar: Calendar, _ locale: Locale) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = locale
        f.timeZone = calendar.timeZone
        return f
    }

    static func expand(_ body: String, title: String, now: Date,
                       calendar: Calendar = .current, locale: Locale = .current) -> Result {
        let ns = body as NSString
        var out = ""
        var cursor: Int?
        var last = 0
        for m in token.matches(in: body, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            last = m.range.location + m.range.length
            let name = ns.substring(with: m.range(at: 1)).lowercased()
            let arg = m.range(at: 2).location == NSNotFound ? nil : ns.substring(with: m.range(at: 2))
            let f = formatter(calendar, locale)
            switch name {
            case "title":   out += title
            case "date":
                if let arg { f.dateFormat = arg } else { f.dateStyle = .medium; f.timeStyle = .none }
                out += f.string(from: now)
            case "time":
                if let arg { f.dateFormat = arg } else { f.dateStyle = .none; f.timeStyle = .short }
                out += f.string(from: now)
            case "weekday":
                f.dateFormat = "EEEE"
                out += f.string(from: now)
            case "cursor":
                if cursor == nil { cursor = (out as NSString).length }
            default:
                out += ns.substring(with: m.range)   // unknown token: leave it alone
            }
        }
        out += ns.substring(from: last)
        return Result(text: out, cursor: cursor ?? (out as NSString).length)
    }

    /// The title of the daily note for `now`, such as "2026-12-10".
    static func dailyTitle(now: Date, format: String = "yyyy-MM-dd",
                           calendar: Calendar = .current, locale: Locale = .current) -> String {
        let f = formatter(calendar, locale)
        f.dateFormat = format.trimmed().isEmpty ? "yyyy-MM-dd" : format
        return f.string(from: now)
    }

    static let dailyID = "daily"

    static let builtIns: [NoteTemplate] = [
        NoteTemplate(id: dailyID, name: "Daily note", symbol: "sun.max",
                     body: "# {{title}}\n{{weekday}}\n\n## Plan\n- [ ] {{cursor}}\n\n## Notes\n\n"),
        NoteTemplate(id: "meeting", name: "Meeting", symbol: "person.2",
                     body: "# {{title}}\n{{date}} {{time}}\n\n**Who:** \n\n## Agenda\n- \n\n## Notes\n{{cursor}}\n\n## Action items\n- [ ] \n"),
        NoteTemplate(id: "todo", name: "To-do list", symbol: "checklist",
                     body: "# {{title}}\n\n- [ ] {{cursor}}\n"),
        NoteTemplate(id: "journal", name: "Journal", symbol: "book",
                     body: "# {{weekday}}, {{date}}\n\n{{cursor}}\n"),
        NoteTemplate(id: "idea", name: "Idea", symbol: "lightbulb",
                     body: "# {{title}}\n\n**The idea:** {{cursor}}\n\n**Why it matters:** \n\n**Next step:** \n"),
    ]

    /// User templates stored as JSON in settings.
    static func decodeUser(_ json: String) -> [NoteTemplate] {
        guard let data = json.data(using: .utf8), let list = try? JSONDecoder().decode([NoteTemplate].self, from: data) else { return [] }
        return list
    }

    static func encodeUser(_ list: [NoteTemplate]) -> String {
        guard let data = try? JSONEncoder().encode(list), let s = String(data: data, encoding: .utf8) else { return "[]" }
        return s
    }

    /// Built-ins first, then the user's. A user template with a built-in's id replaces it.
    static func all(user: [NoteTemplate]) -> [NoteTemplate] {
        let overridden = Set(user.map { $0.id })
        return builtIns.filter { !overridden.contains($0.id) } + user
    }
}

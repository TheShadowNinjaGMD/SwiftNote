//
//  EmojiData.swift
//  SwiftNote — the emoji picker's list, and the :shortcode: names GitHub-style Markdown uses.
//  Foundation only.
//

import Foundation

enum EmojiData {
    struct Group: Identifiable {
        var id: String { name }
        var name: String
        var symbol: String
        var items: [(emoji: String, name: String)]
    }

    /// `:name:` to emoji.
    static let shortcodes: [String: String] = {
        var map: [String: String] = [:]
        for group in groups { for item in group.items { map[item.name] = item.emoji } }
        for (alias, name) in aliases { if let e = map[name] { map[alias] = e } }
        return map
    }()

    private static let aliases: [String: String] = [
        "+1": "thumbsup", "-1": "thumbsdown", "check": "white_check_mark", "tick": "white_check_mark", "x": "x",
        "smile": "grinning", "laugh": "joy", "party": "tada", "todo": "pushpin", "idea": "bulb", "warn": "warning"
    ]

    static func replaceShortcodes(in text: String) -> String {
        guard text.contains(":") else { return text }
        let rx = try! NSRegularExpression(pattern: ":([a-z0-9_+-]{2,}):")
        let ns = text as NSString
        var out = ""
        var last = 0
        for m in rx.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let name = ns.substring(with: m.range(at: 1))
            guard let emoji = shortcodes[name] else { continue }
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last)) + emoji
            last = NSMaxRange(m.range)
        }
        return out + ns.substring(from: last)
    }

    static func search(_ query: String) -> [(emoji: String, name: String)] {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return groups.flatMap(\.items).filter { $0.name.contains(q) }
    }

    static let groups: [Group] = [
        Group(name: "Smileys", symbol: "face.smiling", items: [
            ("😀", "grinning"), ("😃", "smiley"), ("😄", "smile_big"), ("😁", "beaming"), ("😂", "joy"), ("🤣", "rofl"),
            ("😊", "blush"), ("😇", "innocent"), ("🙂", "slight_smile"), ("😉", "wink"), ("😍", "heart_eyes"), ("🥰", "smiling_hearts"),
            ("😘", "kiss"), ("😎", "sunglasses"), ("🤔", "thinking"), ("😐", "neutral"), ("🙄", "eye_roll"), ("😴", "sleeping"),
            ("😢", "cry"), ("😭", "sob"), ("😡", "angry"), ("🤯", "mind_blown"), ("😱", "scream"), ("🥳", "partying"),
            ("🤝", "handshake"), ("🙏", "pray"), ("👏", "clap"), ("🙌", "raised_hands"), ("💪", "muscle"), ("👀", "eyes")]),
        Group(name: "Hands", symbol: "hand.raised", items: [
            ("👍", "thumbsup"), ("👎", "thumbsdown"), ("👌", "ok_hand"), ("✌️", "victory"), ("🤞", "crossed_fingers"), ("👋", "wave"),
            ("👉", "point_right"), ("👈", "point_left"), ("👆", "point_up"), ("👇", "point_down"), ("☝️", "index_up"), ("✍️", "writing")]),
        Group(name: "Symbols", symbol: "checkmark.seal", items: [
            ("✅", "white_check_mark"), ("❌", "x"), ("⭕", "o"), ("❓", "question"), ("❗", "exclamation"), ("⚠️", "warning"),
            ("🚫", "no_entry"), ("💯", "100"), ("🔥", "fire"), ("✨", "sparkles"), ("⭐", "star"), ("🌟", "star2"),
            ("💡", "bulb"), ("📌", "pushpin"), ("📍", "round_pushpin"), ("🔖", "bookmark"), ("🏷️", "label"), ("🔗", "link"),
            ("🔒", "lock"), ("🔑", "key"), ("🔔", "bell"), ("⏰", "alarm_clock"), ("⏳", "hourglass"), ("📅", "calendar"),
            ("🟢", "green_circle"), ("🟡", "yellow_circle"), ("🔴", "red_circle"), ("🔵", "blue_circle"), ("🟣", "purple_circle"), ("⚫", "black_circle")]),
        Group(name: "Hearts", symbol: "heart", items: [
            ("❤️", "heart"), ("🧡", "orange_heart"), ("💛", "yellow_heart"), ("💚", "green_heart"), ("💙", "blue_heart"), ("💜", "purple_heart"),
            ("🖤", "black_heart"), ("🤍", "white_heart"), ("💔", "broken_heart"), ("💕", "two_hearts")]),
        Group(name: "Work", symbol: "briefcase", items: [
            ("📝", "memo"), ("📋", "clipboard"), ("📎", "paperclip"), ("📁", "file_folder"), ("📂", "open_folder"), ("📄", "page"),
            ("📊", "bar_chart"), ("📈", "chart_up"), ("📉", "chart_down"), ("💻", "laptop"), ("🖥️", "desktop"), ("📱", "phone"),
            ("📧", "email"), ("📞", "telephone"), ("🎯", "dart"), ("🚀", "rocket"), ("🛠️", "tools"), ("⚙️", "gear"),
            ("🐛", "bug"), ("🔍", "mag"), ("🧪", "test_tube"), ("📦", "package"), ("💰", "money_bag"), ("🏆", "trophy")]),
        Group(name: "Nature", symbol: "leaf", items: [
            ("🌱", "seedling"), ("🌿", "herb"), ("🍀", "four_leaf_clover"), ("🌸", "cherry_blossom"), ("🌻", "sunflower"), ("🌳", "tree"),
            ("☀️", "sunny"), ("🌙", "crescent_moon"), ("⛅", "partly_sunny"), ("🌧️", "rain"), ("⚡", "zap"), ("❄️", "snowflake"),
            ("🌈", "rainbow"), ("🌊", "ocean"), ("🐶", "dog"), ("🐱", "cat"), ("🦊", "fox"), ("🐢", "turtle")]),
        Group(name: "Food", symbol: "fork.knife", items: [
            ("☕", "coffee"), ("🍵", "tea"), ("🍎", "apple"), ("🍌", "banana"), ("🍕", "pizza"), ("🍔", "burger"),
            ("🍜", "ramen"), ("🍣", "sushi"), ("🍰", "cake"), ("🍪", "cookie"), ("🍺", "beer"), ("🍷", "wine")]),
        Group(name: "Travel", symbol: "airplane", items: [
            ("✈️", "airplane"), ("🚗", "car"), ("🚲", "bike"), ("🚆", "train"), ("🏠", "house"), ("🏢", "office"),
            ("🏖️", "beach"), ("🏔️", "mountain"), ("🗺️", "map"), ("🧳", "luggage"), ("🎉", "tada"), ("🎁", "gift")])
    ]
}

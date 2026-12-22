import AppIntents
import SwiftUI
import WidgetKit

//
//  SwiftNote widgets — Quick Note, Tasks, Pinned Notes, Recent Notes, Daily Brief and Writing Stats widgets,
//  plus three Control Center controls (macOS 26).
//  Build them with ./add-widgets.sh (see BUILDING.md). Needs an Apple Developer team, because widgets
//  can only read the app's data through an App Group.
//

@main
struct SwiftNoteWidgetBundle: WidgetBundle {
    var body: some Widget {
        QuickNoteWidget()
        TasksWidget()
        PinnedNotesWidget()
        RecentNotesWidget()
        DailyBriefWidget()
        StatsWidget()
        CountdownWidget()
        if #available(macOS 26.0, *) {
            NewNoteControl()
            DictateControl()
            TodayNoteControl()
            NewStickyControl()
            SearchNotesControl()
            TasksControl()
            ManagerControl()
        }
    }
}

// MARK: - Quick Note widget

struct NoteEntry: TimelineEntry {
    let date: Date
    let snapshot: NoteSnapshot
    let configured: Bool
}

struct NoteProvider: TimelineProvider {
    func placeholder(in context: Context) -> NoteEntry {
        NoteEntry(date: Date(),
                  snapshot: NoteSnapshot(preview: "Call the dentist\nBuy oat milk\nDraft the update post",
                                         words: 12, stickies: 3, secondsInApp: 0, updated: Date()),
                  configured: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (NoteEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NoteEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .after(Date().addingTimeInterval(30 * 60))))
    }

    private func current() -> NoteEntry {
        NoteEntry(date: Date(), snapshot: SharedStore.load(), configured: SharedStore.isConfigured)
    }
}

struct QuickNoteWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry

    private var isEmpty: Bool { entry.snapshot.preview.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "square.and.pencil").foregroundStyle(.tint)
                Text("Quick Note").font(.headline)
                Spacer(minLength: 0)
                if family != .systemSmall {
                    Link(destination: URL(string: "swiftnote://dictate")!) {
                        Image(systemName: "mic.fill").font(.callout)
                    }
                }
            }
            if isEmpty {
                Text(entry.configured ? "Nothing here yet. Tap to start a note." : "Open SwiftNote to set up this widget.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text(entry.snapshot.preview)
                    .font(.callout)
                    .lineLimit(family == .systemSmall ? 4 : 6)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            if !isEmpty {
                Text("\(entry.snapshot.words) words · \(entry.snapshot.stickies) sticky notes")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://new"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct QuickNoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.quickNote", provider: NoteProvider()) { entry in
            QuickNoteWidgetView(entry: entry)
        }
        .configurationDisplayName("Quick Note")
        .description("Your quick note at a glance. Tap to keep writing.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Shared pieces for the list-style widgets

/// A widget header: an icon, a title, and a link that starts dictation.
private struct WidgetHeader: View {
    let title: String
    let symbol: String
    var showMic = false
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(.tint)
            Text(title).font(.headline)
            Spacer(minLength: 0)
            if showMic {
                Link(destination: URL(string: "swiftnote://dictate")!) { Image(systemName: "mic.fill").font(.callout) }
            }
        }
    }
}

private struct EmptyHint: View {
    let entry: NoteEntry
    let message: String
    var body: some View {
        Text(entry.configured ? message : "Open SwiftNote to set up this widget.")
            .font(.callout).foregroundStyle(.secondary)
    }
}

private func noteURL(_ title: String) -> URL {
    var parts = URLComponents()
    parts.scheme = "swiftnote"
    parts.host = "note"
    parts.queryItems = [URLQueryItem(name: "title", value: title)]
    return parts.url ?? URL(string: "swiftnote://manager")!
}

private func titleRows(_ titles: [String], symbol: String, limit: Int) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(titles.prefix(limit).enumerated()), id: \.offset) { _, title in
            Link(destination: noteURL(title)) {
                HStack(spacing: 6) {
                    Image(systemName: symbol).font(.caption).foregroundStyle(.tint)
                    Text(title).font(.callout).lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

// MARK: - Tasks

struct TasksWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry
    var body: some View {
        let limit = family == .systemSmall ? 3 : (family == .systemMedium ? 4 : 8)
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Tasks", symbol: "checklist")
            if entry.snapshot.tasks.isEmpty {
                EmptyHint(entry: entry, message: "No open tasks. Write \"- [ ] something\" in a note to see it here.")
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(entry.snapshot.tasks.prefix(limit).enumerated()), id: \.offset) { _, task in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            // Tapping the circle ticks the checkbox in the note.
                            Button(intent: CompleteTaskIntent(task: task)) {
                                Image(systemName: "circle").font(.callout).foregroundStyle(.tint)
                            }
                            .buttonStyle(.plain)
                            Text(task).font(.callout).lineLimit(family == .systemSmall ? 1 : 2)
                        }
                    }
                }
                Spacer(minLength: 0)
                if entry.snapshot.tasks.count > limit {
                    Text("+\(entry.snapshot.tasks.count - limit) more").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://manager"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct TasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.tasks", provider: NoteProvider()) { TasksWidgetView(entry: $0) }
            .configurationDisplayName("Tasks")
            .description("Open tasks from your notes. Tap the circle to tick a checkbox off in its note.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Pinned notes

struct PinnedNotesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Pinned", symbol: "pin.fill")
            if entry.snapshot.pinned.isEmpty {
                EmptyHint(entry: entry, message: "Pin a note in SwiftNote and it shows up here.")
            } else {
                titleRows(entry.snapshot.pinned, symbol: "note.text", limit: family == .systemSmall ? 3 : 6)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://manager"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct PinnedNotesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.pinned", provider: NoteProvider()) { PinnedNotesWidgetView(entry: $0) }
            .configurationDisplayName("Pinned Notes")
            .description("Jump straight into the notes you pinned.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Recent notes

struct RecentNotesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Recent", symbol: "clock", showMic: family != .systemSmall)
            if entry.snapshot.recent.isEmpty {
                EmptyHint(entry: entry, message: "Your latest notes show up here.")
            } else {
                titleRows(entry.snapshot.recent, symbol: "doc.text", limit: family == .systemSmall ? 3 : 6)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://manager"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct RecentNotesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.recent", provider: NoteProvider()) { RecentNotesWidgetView(entry: $0) }
            .configurationDisplayName("Recent Notes")
            .description("The notes you edited last, one click away.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Daily brief

struct DailyBriefWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sun.max.fill").foregroundStyle(.tint)
                Text(entry.snapshot.greeting.isEmpty ? "Today" : entry.snapshot.greeting).font(.headline).lineLimit(1)
            }
            if entry.snapshot.summary.isEmpty {
                EmptyHint(entry: entry, message: "Open SwiftNote to write today's summary.")
            } else {
                Text(entry.snapshot.summary).font(.callout).lineLimit(family == .systemSmall ? 5 : 6)
            }
            Spacer(minLength: 0)
            if family != .systemSmall {
                Link(destination: URL(string: "swiftnote://daily")!) {
                    Label("Open today's note", systemImage: "sun.max").font(.caption)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://daily"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct DailyBriefWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.dailyBrief", provider: NoteProvider()) { DailyBriefWidgetView(entry: $0) }
            .configurationDisplayName("Daily Brief")
            .description("Your greeting and the short, fun summary of the day.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Writing stats

struct StatsWidgetView: View {
    let entry: NoteEntry
    private var time: String {
        let s = entry.snapshot.secondsInApp
        let h = s / 3600, m = (s % 3600) / 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Your notes", symbol: "chart.bar.fill")
            HStack(alignment: .top, spacing: 16) {
                stat(time, "time in app")
                stat("\(entry.snapshot.words)", "words in quick note")
                stat("\(entry.snapshot.stickies)", "sticky notes")
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://manager"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.bold()).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
        }
    }
}

struct StatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.stats", provider: NoteProvider()) { StatsWidgetView(entry: $0) }
            .configurationDisplayName("Writing Stats")
            .description("Time in the app, words and sticky notes at a glance.")
            .supportedFamilies([.systemMedium])
    }
}

// MARK: - Control Center controls

@available(macOS 26.0, *)
struct NewNoteControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.newNote") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://new")!)) {
                Label("New Note", systemImage: "square.and.pencil")
            }
        }
        .displayName("New Note")
        .description("Open SwiftNote's quick note.")
    }
}

@available(macOS 26.0, *)
struct DictateControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.dictate") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://dictate")!)) {
                Label("Dictate", systemImage: "mic.fill")
            }
        }
        .displayName("Dictate a Note")
        .description("Start dictating into SwiftNote.")
    }
}

@available(macOS 26.0, *)
struct TodayNoteControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.today") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://daily")!)) {
                Label("Today's Note", systemImage: "sun.max")
            }
        }
        .displayName("Today's Note")
        .description("Open or start today's daily note.")
    }
}


// MARK: - Tick a task from the widget

struct CompleteTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Complete Task"
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Task") var task: String

    init() {}
    init(task: String) { self.task = task }

    func perform() async throws -> some IntentResult {
        // The app checks the box in the note. The widget hides the task right away.
        SharedStore.queueCompletion(task)
        var snapshot = SharedStore.load()
        snapshot.tasks.removeAll { $0 == task }
        SharedStore.save(snapshot)
        return .result()
    }
}

// MARK: - Countdown

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NoteEntry

    var body: some View {
        let items = entry.snapshot.countdowns.filter { $0.date > entry.date }
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(title: "Countdown", symbol: "hourglass")
            if let next = items.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text(next.title).font(.headline).lineLimit(2)
                    Text(next.date, style: .relative).font(.title3.monospacedDigit()).foregroundStyle(.tint)
                    Text(next.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                        .font(.caption).foregroundStyle(.secondary)
                }
                if family != .systemSmall {
                    ForEach(Array(items.dropFirst().enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text(item.title).font(.callout).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(item.date, style: .relative).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            } else {
                EmptyHint(entry: entry, message: "No upcoming dates. Write one in a note, like \"lunch with Sam on Friday at 1pm\".")
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "swiftnote://manager"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.anaypatro.SwiftNote.countdown", provider: NoteProvider()) { CountdownWidgetView(entry: $0) }
            .configurationDisplayName("Countdown")
            .description("Time left until the next date written in your notes.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - More Control Center controls

@available(macOS 26.0, *)
struct NewStickyControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.sticky") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://sticky")!)) {
                Label("New Sticky Note", systemImage: "note.text.badge.plus")
            }
        }
        .displayName("New Sticky Note")
        .description("Start a new sticky note.")
    }
}

@available(macOS 26.0, *)
struct SearchNotesControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.search") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://search")!)) {
                Label("Search Notes", systemImage: "magnifyingglass")
            }
        }
        .displayName("Search Notes")
        .description("Open the note manager to search.")
    }
}

@available(macOS 26.0, *)
struct TasksControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.tasks") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://tasks")!)) {
                Label("Tasks", systemImage: "checklist")
            }
        }
        .displayName("Tasks")
        .description("Open SwiftNote to see your tasks.")
    }
}

@available(macOS 26.0, *)
struct ManagerControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.anaypatro.SwiftNote.control.manager") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "swiftnote://manager")!)) {
                Label("All Notes", systemImage: "rectangle.stack")
            }
        }
        .displayName("All Notes")
        .description("Open the SwiftNote manager.")
    }
}

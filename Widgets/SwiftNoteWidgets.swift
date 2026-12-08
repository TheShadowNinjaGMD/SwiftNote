import AppIntents
import SwiftUI
import WidgetKit

//
//  SwiftNote widgets — a Quick Note widget plus two Control Center controls (macOS 26).
//  Build them with ./add-widgets.sh (see BUILDING.md). Needs an Apple Developer team, because widgets
//  can only read the app's data through an App Group.
//

@main
struct SwiftNoteWidgetBundle: WidgetBundle {
    var body: some Widget {
        QuickNoteWidget()
        if #available(macOS 26.0, *) {
            NewNoteControl()
            DictateControl()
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
        .supportedFamilies([.systemSmall, .systemMedium])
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

import SwiftUI
import AppKit

/// Gathers a few facts, asks Apple Intelligence for a short, playful summary (or writes one itself), and keeps it for the rest of the part of day.
@MainActor
final class DailyBrief: ObservableObject {
    static let shared = DailyBrief()
    @Published private(set) var brief: BriefText?
    @Published private(set) var loading = false
    private var task: Task<Void, Never>?

    private init() {}

    /// Shows the saved brief when it is still current, otherwise writes a new one.
    func load(force: Bool = false) {
        let settings = AppSettings.shared
        guard settings.dailyBriefEnabled else { brief = nil; return }
        let key = BriefWriter.cacheKey(now: Date())
        if !force, settings.briefCacheKey == key,
           let data = settings.briefCacheJSON.data(using: .utf8),
           let saved = try? JSONDecoder().decode(BriefText.self, from: data) {
            brief = saved
            return
        }
        guard !loading else { return }
        loading = true
        task?.cancel()
        task = Task { [weak self] in
            guard let self else { return }
            let facts = await self.gatherFacts()
            var result = BriefWriter.fallback(facts)
            if AppleIntelligence.isAvailable,
               let raw = try? await AppleIntelligence.respond(instructions: BriefWriter.instructions, prompt: BriefWriter.prompt(facts)),
               let text = BriefWriter.clean(raw) {
                result.summary = text
                result.madeByAI = true
            }
            if Task.isCancelled { self.loading = false; return }
            self.brief = result
            self.loading = false
            if let data = try? JSONEncoder().encode(result), let json = String(data: data, encoding: .utf8) {
                settings.briefCacheKey = key
                settings.briefCacheJSON = json
            }
            Integrations.publish(force: true)   // widgets show the brief too
        }
    }

    /// Only unlocked notes are read, so a locked note's text never reaches the model.
    private func gatherFacts() async -> BriefFacts {
        let settings = AppSettings.shared
        let now = Date()
        let calendar = Calendar.current
        let notes = NoteManager.shared.shareableNotes
        let startToday = calendar.startOfDay(for: now)
        let startYesterday = calendar.date(byAdding: .day, value: -1, to: startToday) ?? startToday

        let yesterday = notes
            .filter { $0.modifiedDate >= startYesterday && $0.modifiedDate < startToday }
            .sorted { $0.modifiedDate > $1.modifiedDate }
            .map { $0.title.trimmed().isEmpty ? "Untitled" : $0.title.trimmed() }

        var tasks: [String] = []
        for n in notes.sorted(by: { $0.modifiedDate > $1.modifiedDate }).prefix(40) {
            tasks += TaskExtractor.extract(from: n.text)
            if tasks.count >= 30 { break }
        }

        let dailyTitle = TemplateEngine.dailyTitle(now: now, format: settings.dailyNoteFormat)
        let hasDaily = notes.contains { NoteLinks.key($0.title) == NoteLinks.key(dailyTitle) }

        var events: [String] = []
        var reminders: [String] = []
        if settings.briefUsesCalendar {
            let agenda = await EventKitManager.shared.todayAgenda(now: now)
            events = agenda.events
            reminders = agenda.reminders
        }
        return BriefFacts(name: NSFullUserName(), now: now, editedYesterday: yesterday, openTasks: tasks,
                          events: events, reminders: reminders, hasDailyNote: hasDaily, noteCount: notes.count)
    }
}

/// The card at the top of the Manager window: a greeting and one or two playful lines about today.
struct BriefCard: View {
    @ObservedObject private var brief = DailyBrief.shared
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        if settings.dailyBriefEnabled {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2).foregroundStyle(settings.accentColor)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(brief.brief?.greeting ?? BriefWriter.greeting(name: NSFullUserName(), part: BriefWriter.part(of: Date())))
                        .font(.headline)
                    if let text = brief.brief?.summary {
                        Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Getting your day ready…").foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if brief.loading { ProgressView().controlSize(.small) }
                Button { brief.load(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(IconButtonStyle(size: 24))
                    .help("Write a new summary")
                    .accessibilityLabel("Refresh the daily summary")
                    .disabled(brief.loading)
                Button { settings.dailyBriefEnabled = false } label: { Image(systemName: "xmark") }
                    .buttonStyle(IconButtonStyle(size: 24))
                    .help("Hide this card. You can turn it back on in Settings › Notes.")
                    .accessibilityLabel("Hide the daily summary")
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(settings.accentColor.opacity(0.10)))
            .padding(.horizontal, 20).padding(.top, 14)
            .accessibilityElement(children: .combine)
            .onAppear { brief.load() }
        }
    }

    private var symbol: String {
        switch BriefWriter.part(of: Date()) {
        case .morning: return "sun.max.fill"
        case .afternoon: return "sun.haze.fill"
        case .evening: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }
}

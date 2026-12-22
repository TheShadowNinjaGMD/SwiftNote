//
//  OnboardingCore.swift
//  SwiftNote — the questions the welcome tour asks, and what the answers switch on.
//  Pure Foundation, so it is compiled by Package.swift for `swift test`.
//

import Foundation

/// A part of SwiftNote the tour can switch on or off.
enum OnboardingFeature: String, CaseIterable, Codable, Identifiable, Sendable {
    case dictation, capture, smart, widgets, backups

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dictation: return "Dictation"
        case .capture: return "Capture from other apps"
        case .smart: return "Writing help and dates"
        case .widgets: return "Widgets and Atoll"
        case .backups: return "Automatic backups"
        }
    }

    var detail: String {
        switch self {
        case .dictation: return "Talk and it types, tidied when you stop"
        case .capture: return "Send selected text or a web page to a note"
        case .smart: return "Grammar help and date chips, on your Mac"
        case .widgets: return "Desktop widgets and the notch live activity"
        case .backups: return "Saved every few minutes, mirrored to the Desktop"
        }
    }

    var symbol: String {
        switch self {
        case .dictation: return "mic"
        case .capture: return "text.viewfinder"
        case .smart: return "text.badge.checkmark"
        case .widgets: return "rectangle.3.group"
        case .backups: return "externaldrive"
        }
    }
}

/// What the person mostly wants SwiftNote for. One answer.
enum OnboardingGoal: String, CaseIterable, Codable, Identifiable, Sendable {
    case quickCapture, clipping, dictation, tasks, writing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quickCapture: return "Catch quick thoughts"
        case .clipping: return "Save things I read"
        case .dictation: return "Talk instead of typing"
        case .tasks: return "Keep tasks and dates in order"
        case .writing: return "Write longer notes"
        }
    }

    var detail: String {
        switch self {
        case .quickCapture: return "Ideas and reminders, the second they show up"
        case .clipping: return "Text and web pages from any app"
        case .dictation: return "Speak, and tidy text appears"
        case .tasks: return "Pull to-dos and deadlines out of what I write"
        case .writing: return "Drafts, journals and meeting notes"
        }
    }

    var symbol: String {
        switch self {
        case .quickCapture: return "bolt"
        case .clipping: return "text.viewfinder"
        case .dictation: return "mic"
        case .tasks: return "checklist"
        case .writing: return "square.and.pencil"
        }
    }

    /// Features this goal usually needs.
    var features: Set<OnboardingFeature> {
        switch self {
        case .quickCapture: return [.widgets]
        case .clipping: return [.capture]
        case .dictation: return [.dictation]
        case .tasks: return [.smart]
        case .writing: return [.smart]
        }
    }
}

/// Something that gets in the way today, in the words people use. Several can be picked.
enum OnboardingPain: String, CaseIterable, Codable, Identifiable, Sendable {
    case slowToOpen, scattered, typing, buriedTasks, missedDates, fearOfLoss

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slowToOpen: return "I forget the thought while my notes app opens"
        case .scattered: return "Good ideas stay stuck in other apps and tabs"
        case .typing: return "Typing a note on the go takes too long"
        case .buriedTasks: return "My to-dos hide inside long notes"
        case .missedDates: return "I write down dates, then miss them"
        case .fearOfLoss: return "I worry about losing a note"
        }
    }

    var symbol: String {
        switch self {
        case .slowToOpen: return "hourglass"
        case .scattered: return "square.on.square"
        case .typing: return "keyboard"
        case .buriedTasks: return "list.bullet.indent"
        case .missedDates: return "calendar.badge.exclamationmark"
        case .fearOfLoss: return "externaldrive.badge.xmark"
        }
    }

    /// How SwiftNote deals with it. Every line describes something the app really does.
    var solution: String {
        switch self {
        case .slowToOpen: return "Opens in one click from the menu bar, or with a global shortcut"
        case .scattered: return "One shortcut sends selected text or the page you're reading to a note"
        case .typing: return "Dictate with Apple speech or whisper.cpp, and it tidies up when you stop"
        case .buriedTasks: return "Open tasks are pulled out of your notes and listed for you"
        case .missedDates: return "A date in a note becomes a chip that adds a calendar event or reminder"
        case .fearOfLoss: return "Saved automatically, backed up on a schedule, with version history per note"
        }
    }

    var solutionSymbol: String {
        switch self {
        case .slowToOpen: return "bolt"
        case .scattered: return "text.viewfinder"
        case .typing: return "mic"
        case .buriedTasks: return "checklist"
        case .missedDates: return "calendar"
        case .fearOfLoss: return "clock.arrow.circlepath"
        }
    }

    var features: Set<OnboardingFeature> {
        switch self {
        case .slowToOpen: return [.widgets]
        case .scattered: return [.capture]
        case .typing: return [.dictation]
        case .buriedTasks: return [.smart]
        case .missedDates: return [.smart]
        case .fearOfLoss: return [.backups]
        }
    }
}

/// A first-person statement shown on a swipe card.
enum OnboardingStatement: String, CaseIterable, Codable, Identifiable, Sendable {
    case lostThought, fivePlaces, forgottenFriday, talkNotType

    var id: String { rawValue }

    var text: String {
        switch self {
        case .lostThought: return "I've lost a thought while waiting for an app to open."
        case .fivePlaces: return "My notes are in five places and I can't find any of them."
        case .forgottenFriday: return "I write \u{201C}call Sam on Friday\u{201D} and then forget Friday."
        case .talkNotType: return "I'd rather say it out loud than type it."
        }
    }

    var features: Set<OnboardingFeature> {
        switch self {
        case .lostThought: return [.widgets]
        case .fivePlaces: return [.capture]
        case .forgottenFriday: return [.smart]
        case .talkNotType: return [.dictation]
        }
    }
}

/// Everything the tour has learned about the person.
struct OnboardingAnswers: Codable, Equatable, Sendable {
    var goal: OnboardingGoal?
    var pains: Set<OnboardingPain> = []
    /// Statements the person has swiped on, either way.
    var reviewed: Set<OnboardingStatement> = []
    /// The ones they agreed with.
    var agreed: Set<OnboardingStatement> = []
    var features: Set<OnboardingFeature> = []
    /// Once the person has changed a switch themselves, new answers stop overriding it.
    var featuresEdited = false

    /// Backups are on for everyone unless they turn them off; everything else follows the answers.
    var suggestedFeatures: Set<OnboardingFeature> {
        var out: Set<OnboardingFeature> = [.backups]
        if let goal { out.formUnion(goal.features) }
        for pain in pains { out.formUnion(pain.features) }
        for statement in agreed { out.formUnion(statement.features) }
        return out
    }

    mutating func applySuggestions() {
        guard !featuresEdited else { return }
        features = suggestedFeatures
    }

    mutating func toggle(_ feature: OnboardingFeature) {
        if features.contains(feature) { features.remove(feature) } else { features.insert(feature) }
        featuresEdited = true
    }

    mutating func toggle(_ pain: OnboardingPain) {
        if pains.contains(pain) { pains.remove(pain) } else { pains.insert(pain) }
    }

    mutating func decide(_ statement: OnboardingStatement, agree: Bool) {
        reviewed.insert(statement)
        if agree { agreed.insert(statement) } else { agreed.remove(statement) }
    }

    mutating func restartStatements() {
        reviewed = []
        agreed = []
    }

    /// The pains to answer on the solution page, in a fixed order. With none picked it shows the three most common.
    var solutionPains: [OnboardingPain] {
        let picked = OnboardingPain.allCases.filter { pains.contains($0) }
        if picked.isEmpty { return [.slowToOpen, .scattered, .fearOfLoss] }
        return Array(picked.prefix(4))
    }

    // MARK: Storage
    private static let key = "onboardingAnswers"

    static func load(from defaults: UserDefaults = .standard) -> OnboardingAnswers {
        guard let data = defaults.data(forKey: key),
              let answers = try? JSONDecoder().decode(OnboardingAnswers.self, from: data) else { return OnboardingAnswers() }
        return answers
    }

    func save(to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

/// The first-capture demo: three lines in, one note out.
enum OnboardingDemo {
    static let linesNeeded = 3

    /// Lines to tap, chosen by goal. Each is written so the task finder recognises the to-dos.
    static func suggestions(for goal: OnboardingGoal?) -> [String] {
        switch goal {
        case .tasks:
            return ["To do: send the invoice on Friday", "Remember to book the dentist", "To do: renew the passport", "Idea: a weekly review shortcut"]
        case .clipping:
            return ["Idea: the part about habit stacking", "To do: read the rest of this article", "Remember to share the link with Sam", "Quote: keep it small and sharp"]
        case .dictation:
            return ["Idea: record the intro in one take", "To do: email the notes to the team", "Remember to call Sam back", "Thought: talking is faster than typing"]
        case .writing:
            return ["Idea: open the chapter with a question", "To do: tighten the second paragraph", "Remember to send the draft on Friday", "Thought: cut the first page"]
        case .quickCapture, .none:
            return ["Idea: a shortcut for the weekly review", "To do: send the invoice on Friday", "Remember to call Sam", "Thought: capture first, sort later"]
        }
    }

    /// Turns the captured lines into a Markdown note. Lines starting with a to-do word become checkboxes.
    static func note(from lines: [String]) -> (title: String, body: String) {
        let cleaned = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let body = cleaned.map { line -> String in
            let lower = line.lowercased()
            if lower.hasPrefix("to do:") || lower.hasPrefix("todo:") || lower.hasPrefix("remember to") {
                let item = lower.hasPrefix("remember to") ? line : line.drop(while: { $0 != ":" }).dropFirst().trimmingCharacters(in: .whitespaces)
                return "- [ ] \(item)"
            }
            return "- \(line)"
        }.joined(separator: "\n")
        return ("My first note", body)
    }
}

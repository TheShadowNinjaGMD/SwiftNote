import AppKit
import Combine
import Foundation
#if canImport(AtollExtensionKit)
import AtollExtensionKit
#endif

//
//  SwiftNote — shows a "Dictating" live activity in Atoll (the notch / Dynamic Island app for Mac).
//
//  Apple's ActivityKit doesn't run natively on the Mac, so SwiftNote talks to Atoll through its AtollExtensionKit.
//  The AtollExtensionKit package (https://github.com/ebullioscopic/AtollExtensionKit) is part of the Xcode project.
//  In Atoll ▸ Settings ▸ Extensions, allow SwiftNote. If Atoll isn't installed, nothing happens.
//  The #if canImport guards keep this file compiling if the package is ever removed.
//

@MainActor
final class AtollBridge: ObservableObject {
    static let shared = AtollBridge()

    /// "off", "not installed", "needs approval" or "connected": shown in Settings.
    @Published private(set) var status: String = AtollBridge.isCompiledIn ? "waiting" : "package not added"

    static var isCompiledIn: Bool {
        #if canImport(AtollExtensionKit)
        return true
        #else
        return false
        #endif
    }

    /// True once Atoll has approved SwiftNote.
    @Published private(set) var approved = false
    /// True when the Atoll app is installed on this Mac.
    @Published private(set) var installed = false

    private var bag = Set<AnyCancellable>()
    private let activityID = "swiftnote.dictation"

    /// Where dictation is, as the live activity shows it.
    private enum Phase { case idle, listening, transcribing }
    private var phase: Phase = .idle
    private var wordsAtStart = 0
    private var finishTask: Task<Void, Never>?
    private var lastAccessRequest = Date.distantPast
    /// True while the activity is known to be on screen, so updates don't need a fresh present.
    private var presented = false

    /// Call once at launch. Follows the dictation state and mirrors it to Atoll: a live spectrum and timer while you
    /// speak, "Transcribing" while the text is made, then a short "Added to your note" before it goes away.
    func start() {
        guard Self.isCompiledIn else { return }
        #if canImport(AtollExtensionKit)
        AtollClient.shared.onAuthorizationChange { [weak self] allowed in
            Task { @MainActor in self?.approved = allowed }
        }
        #endif
        refresh()
<<<<<<< HEAD
        // Ask Atoll for permission up front, so SwiftNote already shows in Atoll ▸ Settings ▸ Extensions.
        if AppSettings.shared.atollEnabled { Task { _ = await requestAccess() } }
        DictationManager.shared.$isRecording
            .removeDuplicates()
            .sink { [weak self] recording in
=======
        // Atoll opened (or restarted) after SwiftNote: pick up its state again and forget what was on screen.
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)
            .sink { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard let self, app?.bundleIdentifier?.lowercased().contains("atoll") == true else { return }
                self.presented = false
                self.lastAccessRequest = .distantPast
                self.refresh()
                if AppSettings.shared.atollEnabled { Task { _ = await self.requestAccess() } }
            }
            .store(in: &bag)
        // Ask Atoll for permission up front, so SwiftNote already shows in Atoll ▸ Settings ▸ Extensions.
        if AppSettings.shared.atollEnabled { Task { _ = await requestAccess() } }
        let dictation = DictationManager.shared
        Publishers.CombineLatest(dictation.$isRecording, dictation.$isTranscribing)
            .removeDuplicates { $0 == $1 }
            .sink { [weak self] recording, transcribing in
>>>>>>> origin/main
                guard let self, AppSettings.shared.atollEnabled else { return }
                self.move(recording: recording, transcribing: transcribing)
            }
            .store(in: &bag)
        // The timer in the activity moves once a second.
        dictation.$elapsed
            .map { Int($0) }
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self, self.phase == .listening, AppSettings.shared.atollEnabled else { return }
                self.push(.listening)
            }
            .store(in: &bag)
    }

<<<<<<< HEAD
=======
    private func move(recording: Bool, transcribing: Bool) {
        finishTask?.cancel()
        if recording {
            if phase == .idle { wordsAtStart = NoteManager.shared.noteText.wordCountValue }
            phase = .listening
            push(.listening, first: true)
        } else if transcribing {
            phase = .transcribing
            push(.transcribing)
        } else if phase != .idle {
            let added = max(0, NoteManager.shared.noteText.wordCountValue - wordsAtStart)
            phase = .idle
            finish(words: added)
        }
    }

>>>>>>> origin/main
    /// Reads Atoll's install and approval state without showing any prompt.
    func refresh() {
        #if canImport(AtollExtensionKit)
        installed = AtollClient.shared.isAtollInstalled
        guard installed else { approved = false; return }
        Task { @MainActor in approved = (try? await AtollClient.shared.checkAuthorization()) ?? false }
        #endif
    }

    /// Asks Atoll to let SwiftNote show live activities. Safe to call again; returns false when Atoll isn't running or hasn't approved yet.
    @discardableResult
<<<<<<< HEAD
    func requestAccess() async -> Bool {
        #if canImport(AtollExtensionKit)
=======
    func requestAccess(force: Bool = false) async -> Bool {
        #if canImport(AtollExtensionKit)
        // Already approved: no need to ask again every second while the timer ticks.
        if approved, !force { return true }
        // Not approved yet: ask at most every 5 seconds instead of on every update.
        if !force, Date().timeIntervalSince(lastAccessRequest) < 5 { return false }
        lastAccessRequest = Date()
>>>>>>> origin/main
        do {
            let ok = try await AtollClient.shared.requestAuthorization()
            approved = ok
            status = ok ? "connected" : "needs approval in Atoll ▸ Settings ▸ Extensions"
            return ok
        } catch {
            approved = false
<<<<<<< HEAD
            status = "couldn't reach Atoll (is it running?)"
=======
            presented = false
            status = AtollClient.shared.isAtollInstalled ? "couldn't reach Atoll (is it running?)" : "Atoll isn't installed"
>>>>>>> origin/main
            return false
        }
        #else
        return false
        #endif
    }

    #if canImport(AtollExtensionKit)
    private enum Look { case listening, transcribing, done(words: Int) }

    private func descriptor(_ look: Look) -> AtollLiveActivityDescriptor {
        let dictation = DictationManager.shared
        let engine = AppSettings.shared.dictationEngine.shortTitle
        let seconds = Int(dictation.elapsed)
        let clock = String(format: "%d:%02d", seconds / 60, seconds % 60)
        let bundle = Bundle.main.bundleIdentifier ?? "com.anaypatro.SwiftNote"
        switch look {
        case .listening:
            return AtollLiveActivityDescriptor(
                id: activityID, bundleIdentifier: bundle, priority: .normal,
                title: "Dictating",
                subtitle: "\(clock) · \(engine)",
                leadingIcon: .symbol(name: "mic.fill", size: 16, weight: .semibold),
                trailingContent: .spectrum(color: .red),
                accentColor: .red,
                allowsMusicCoexistence: true,
                centerTextStyle: .inheritUser,
                sneakPeekConfig: .standard(duration: 2.0),
                sneakPeekTitle: "Listening",
                sneakPeekSubtitle: "Speak to add to your note")
        case .transcribing:
            return AtollLiveActivityDescriptor(
                id: activityID, bundleIdentifier: bundle, priority: .normal,
                title: "Transcribing",
                subtitle: "Turning speech into text",
                leadingIcon: .symbol(name: "waveform", size: 16, weight: .semibold),
                trailingContent: .icon(.symbol(name: "ellipsis", size: 14, weight: .bold)),
                accentColor: .orange,
                allowsMusicCoexistence: true,
                centerTextStyle: .inheritUser,
                sneakPeekConfig: .disabled)
        case .done(let words):
            let text = words == 1 ? "1 word" : "\(words) words"
            return AtollLiveActivityDescriptor(
                id: activityID, bundleIdentifier: bundle, priority: .normal,
                title: "Added to your note",
                subtitle: words > 0 ? text : nil,
                leadingIcon: .symbol(name: "checkmark.circle.fill", size: 16, weight: .semibold),
                trailingContent: .none,
                accentColor: .green,
                allowsMusicCoexistence: true,
                centerTextStyle: .inheritUser,
                sneakPeekConfig: .standard(duration: 2.0),
                sneakPeekTitle: "Added to your note",
                sneakPeekSubtitle: words > 0 ? text : nil)
        }
    }

    /// Shows the activity, or updates it when it is already on screen.
    private func push(_ phase: PushPhase, first: Bool = false) {
        let look: Look = (phase == .listening) ? .listening : .transcribing
        Task { @MainActor in
            do {
                guard await requestAccess() else { return }
<<<<<<< HEAD
                let engine = AppSettings.shared.dictationEngine.shortTitle
                let activity = AtollLiveActivityDescriptor(
                    id: activityID,
                    bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.anaypatro.SwiftNote",
                    priority: .normal,
                    title: "Dictating",
                    subtitle: "SwiftNote · \(engine)",
                    leadingIcon: .symbol(name: "mic.fill", size: 16, weight: .semibold),
                    trailingContent: .none,
                    accentColor: .red,
                    allowsMusicCoexistence: true,
                    centerTextStyle: .inheritUser,
                    sneakPeekConfig: .standard(duration: 2.0),
                    sneakPeekTitle: "Listening",
                    sneakPeekSubtitle: "Speak to add to your note"
                )
                try await AtollClient.shared.presentLiveActivity(activity)
=======
                if first || !presented {
                    try await AtollClient.shared.presentLiveActivity(descriptor(look))
                    presented = true
                } else {
                    try await AtollClient.shared.updateLiveActivity(descriptor(look))
                }
>>>>>>> origin/main
                status = "connected"
            } catch {
                // An update before the first present (or after Atoll restarted) fails: present it instead.
                do {
                    try await AtollClient.shared.presentLiveActivity(descriptor(look))
                    presented = true
                } catch {
                    presented = false
                    status = "couldn't reach Atoll (is it running?)"
                }
            }
        }
    }

    private func finish(words: Int) {
        finishTask = Task { @MainActor in
            do {
                try await AtollClient.shared.updateLiveActivity(descriptor(.done(words: words)))
                try? await Task.sleep(for: .milliseconds(2500))
            } catch {}
            if Task.isCancelled { return }
            try? await AtollClient.shared.dismissLiveActivity(activityID: activityID)
            presented = false
        }
    }
    #else
    private func push(_ phase: PushPhase, first: Bool = false) {}
    private func finish(words: Int) {}
    #endif

    private enum PushPhase { case listening, transcribing }
}

//
//  Onboarding.swift
//  SwiftNote — first-run tour.
//

import SwiftUI
import AppKit
import EventKit
import AVFoundation
import Speech
import WidgetKit

// MARK: - Steps
private enum OnboardingStep: Int, CaseIterable, Identifiable {
<<<<<<< HEAD
    case welcome, permissions, accessibility, dictation, smart, widgets, shortcuts, look, backups, ready
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .welcome: return "Welcome"
=======
    case welcome, goal, pains, relate, solution, features
    case permissions, accessibility, dictation, smart, widgets, shortcuts, look, backups
    case processing, demo, ready
    var id: Int { rawValue }

    /// The pages that set things up show the sidebar; the questions and the finale use the full width.
    var isSetup: Bool {
        switch self {
        case .permissions, .accessibility, .dictation, .smart, .widgets, .shortcuts, .look, .backups: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .goal: return "Your goal"
        case .pains: return "What gets in the way"
        case .relate: return "Sound familiar"
        case .solution: return "How it helps"
        case .features: return "What to switch on"
        case .processing: return "Setting up"
        case .demo: return "First capture"
>>>>>>> origin/main
        case .permissions: return "Permissions"
        case .accessibility: return PrivacyPane.current().shortName
        case .dictation: return "Dictation"
        case .smart: return "Smart features"
        case .widgets: return "Widgets & Atoll"
        case .shortcuts: return "Shortcuts"
        case .look: return "Look & feel"
        case .backups: return "Backups"
        case .ready: return "All set"
        }
    }

    var symbol: String {
        switch self {
        case .welcome: return "bolt.fill"
<<<<<<< HEAD
=======
        case .goal: return "target"
        case .pains: return "exclamationmark.bubble.fill"
        case .relate: return "hand.draw.fill"
        case .solution: return "checkmark.circle.fill"
        case .features: return "switch.2"
        case .processing: return "gearshape.2.fill"
        case .demo: return "square.and.pencil"
>>>>>>> origin/main
        case .permissions: return "hand.raised.fill"
        case .accessibility: return "accessibility"
        case .dictation: return "mic.fill"
        case .smart: return "sparkles"
        case .widgets: return "rectangle.3.group.fill"
        case .shortcuts: return "keyboard"
        case .look: return "paintbrush.fill"
        case .backups: return "externaldrive.fill"
        case .ready: return "checkmark.seal.fill"
        }
    }

    var tint: Color {
        switch self {
        case .welcome: return .blue
<<<<<<< HEAD
=======
        case .goal: return .blue
        case .pains: return .orange
        case .relate: return .pink
        case .solution: return .green
        case .features: return .teal
        case .processing: return .gray
        case .demo: return .blue
>>>>>>> origin/main
        case .permissions: return .indigo
        case .accessibility: return .purple
        case .dictation: return .red
        case .smart: return .pink
        case .widgets: return .orange
        case .shortcuts: return .gray
        case .look: return .teal
        case .backups: return .green
        case .ready: return .mint
        }
    }
}

/// Reads whether the SwiftNote widget has been added to the desktop.
@MainActor
private final class WidgetProbe: ObservableObject {
    @Published private(set) var added = false
    func refresh() {
        WidgetCenter.shared.getCurrentConfigurations { result in
            let found = ((try? result.get()) ?? []).contains { $0.kind == "com.anaypatro.SwiftNote.quickNote" }
            Task { @MainActor in self.added = found }
        }
    }
}

struct OnboardingView: View {
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var backup = BackupManager.shared
    @ObservedObject private var ek = EventKitManager.shared
    @ObservedObject private var atoll = AtollBridge.shared
    @ObservedObject private var access = AccessibilityWatcher.shared
    @StateObject private var widgetProbe = WidgetProbe()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: OnboardingStep = .welcome
<<<<<<< HEAD
=======
    @State private var answers = OnboardingAnswers.load()
>>>>>>> origin/main
    @State private var visited: Set<OnboardingStep> = []
    @State private var forward = true
    @State private var micOK = Permissions.microphoneGranted
    @State private var speechOK = Permissions.speechGranted
    @State private var desktopOK = false
    @State private var asking = false
    /// Bumped after a permission prompt so the rows re-read the system status.
    @State private var tick = 0

    private let accents: [String] = ["#4A90E2", "#7C5CFF", "#FF5C8A", "#FF9F1C", "#2EC4B6", "#34C759"]
<<<<<<< HEAD
    private var steps: [OnboardingStep] { OnboardingStep.allCases }
=======
    /// Every page this person will see: pages for a feature they didn't pick are left out.
    private var steps: [OnboardingStep] {
        OnboardingStep.allCases.filter { item in
            switch item {
            case .accessibility: return answers.features.contains(.capture)
            case .dictation: return answers.features.contains(.dictation)
            case .smart: return answers.features.contains(.smart)
            case .widgets: return answers.features.contains(.widgets)
            default: return true
            }
        }
    }
    private var progress: Double {
        let all = steps
        guard let index = all.firstIndex(of: step), all.count > 1 else { return 0 }
        return Double(index) / Double(all.count - 1)
    }
>>>>>>> origin/main
    private var pane: PrivacyPane { PrivacyPane.current() }
    private var isLast: Bool { step == .ready }

    var body: some View {
        HStack(spacing: 0) {
<<<<<<< HEAD
            sidebar
            Divider().opacity(0.4)
            VStack(spacing: 0) {
                ZStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) { pageHeader; page }
                            .padding(.horizontal, 36).padding(.top, 44).padding(.bottom, 24)
=======
            if step.isSetup {
                sidebar
                Divider().opacity(0.4)
            }
            VStack(spacing: 0) {
                OnboardingProgressBar(value: progress)
                    .padding(.horizontal, 36).padding(.top, 40)
                ZStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) { pageHeader; page }
                            .padding(.horizontal, 36).padding(.top, 28).padding(.bottom, 24)
>>>>>>> origin/main
                            .frame(maxWidth: 640, alignment: .leading)
                            .frame(maxWidth: .infinity)
                    }
                    .id(step)
                    .transition(pageTransition)
                }
                .clipped()
                Divider().opacity(0.4)
                footer
            }
        }
        .background(OnboardingBackdrop().ignoresSafeArea())
        .toastOverlay()
        .onAppear { access.start(); atoll.refresh() }
        .onDisappear { access.stop(); DragInHelper.shared.hide() }
        .onChange(of: step) { _, new in if new != .accessibility { DragInHelper.shared.hide() } }
        .task(id: step) {
            guard step == .widgets else { return }
            while !Task.isCancelled {
                widgetProbe.refresh()
                atoll.refresh()
<<<<<<< HEAD
                try? await Task.sleep(nanoseconds: 2_000_000_000)
=======
                try? await Task.sleep(for: .seconds(2))
>>>>>>> origin/main
            }
        }
    }

    // MARK: Sidebar
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("SwiftNote").font(.headline)
                    Text("Setup").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 14)
<<<<<<< HEAD
            ForEach(steps) { item in sidebarRow(item) }
=======
            ForEach(steps.filter(\.isSetup)) { item in sidebarRow(item) }
>>>>>>> origin/main
            Spacer(minLength: 8)
            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14).padding(.top, 42).padding(.bottom, 16)
        .frame(width: 220)
        .background(.black.opacity(0.06))
    }

    private func isDone(_ item: OnboardingStep) -> Bool {
        _ = tick
        switch item {
        case .accessibility where access.isOn: return true
        case .permissions where grantedCount >= 4: return true
        default: return visited.contains(item) && item != step
        }
    }

    private func sidebarRow(_ item: OnboardingStep) -> some View {
        let current = item == step
        return Button { go(to: item) } label: {
            HStack(spacing: 10) {
                Image(systemName: item.symbol)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(item.tint.gradient))
                Text(item.title).font(.system(size: 13, weight: current ? .semibold : .regular))
                Spacer(minLength: 0)
                if isDone(item) { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 13)) }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(current ? settings.accentColor.opacity(0.18) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title)\(isDone(item) ? ", done" : "")")
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    // MARK: Footer and navigation
    private var nextLabel: String {
        switch step {
        case .ready: return "Start using SwiftNote"
<<<<<<< HEAD
=======
        case .welcome: return "Get started"
        case .features: return "Set it up for me"
        case .processing: return "Setting up\u{2026}"
>>>>>>> origin/main
        case .accessibility: return access.isOn ? "Continue" : "Skip for now"
        case .permissions: return grantedCount == 0 ? "Skip for now" : "Continue"
        default: return "Continue"
        }
    }

    private var footer: some View {
        HStack {
            if !isLast { Button("Skip setup") { finish() }.buttonStyle(.plain).foregroundStyle(.secondary)
                .help("Skip the tour. You can reopen it from Help.") }
            Spacer()
            if step != .welcome {
                Button("Back") { go(to: previous) }.keyboardShortcut("[", modifiers: .command)
            }
<<<<<<< HEAD
            Button { isLast ? finish() : go(to: next) } label: {
                HStack(spacing: 6) { Text(nextLabel); Text("↩").font(.caption).opacity(0.7) }
            }
            .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
            .keyboardShortcut(.defaultAction)
=======
            nextButton
>>>>>>> origin/main
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
    }

<<<<<<< HEAD
    private var previous: OnboardingStep { OnboardingStep(rawValue: step.rawValue - 1) ?? step }
    private var next: OnboardingStep { OnboardingStep(rawValue: step.rawValue + 1) ?? step }
=======
    /// The goal has to be picked before moving on, and the setup pause moves on by itself.
    private var nextDisabled: Bool {
        (step == .goal && answers.goal == nil) || step == .processing
    }

    @ViewBuilder private var nextButton: some View {
        let button = Button { isLast ? finish() : go(to: next) } label: {
            HStack(spacing: 6) { Text(nextLabel); Text("↩").font(.caption).opacity(0.7) }
        }
        .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
        .disabled(nextDisabled)
        // The demo has a text field where Return adds a line, so it must not also move on.
        if step == .demo { button } else { button.keyboardShortcut(.defaultAction) }
    }

    private var previous: OnboardingStep {
        let all = steps
        guard let index = all.firstIndex(of: step), index > 0 else { return step }
        // The setup pause isn't somewhere to come back to.
        return all[index - 1] == .processing ? all[max(index - 2, 0)] : all[index - 1]
    }

    private var next: OnboardingStep {
        let all = steps
        guard let index = all.firstIndex(of: step), index + 1 < all.count else { return step }
        return all[index + 1]
    }
>>>>>>> origin/main

    private var movesWithAnimation: Bool { settings.animationsEnabled && !reduceMotion }

    private var pageTransition: AnyTransition {
        guard movesWithAnimation else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private func go(to target: OnboardingStep) {
        guard target != step else { return }
<<<<<<< HEAD
        forward = target.rawValue > step.rawValue
=======
        let all = steps
        let from = all.firstIndex(of: step) ?? 0
        let to = all.firstIndex(of: target) ?? from
        forward = to > from
        if forward, step == .features { applyAnswers() }
        if target == .features { answers.applySuggestions() }
>>>>>>> origin/main
        visited.insert(step)
        if movesWithAnimation {
            withAnimation(.spring(duration: 0.38, bounce: 0)) { step = target }
        } else {
            step = target
        }
    }

    // MARK: Page chrome
    private var pageHeader: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
<<<<<<< HEAD
                Circle().fill(step.tint.opacity(0.45)).frame(width: 96, height: 96).blur(radius: 22)
=======
>>>>>>> origin/main
                Image(systemName: step.symbol)
                    .font(.system(size: 32, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(step.tint.gradient))
<<<<<<< HEAD
                    .shadow(color: step.tint.opacity(0.5), radius: 12, y: 6)
=======
>>>>>>> origin/main
            }
            .frame(width: 96, height: 80)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(headline).font(.system(size: 28, weight: .bold, design: .rounded))
                Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var headline: String {
        switch step {
<<<<<<< HEAD
        case .welcome: return "Welcome to SwiftNote"
=======
        case .welcome: return "Catch every thought before it's gone"
        case .goal: return "What will you use SwiftNote for most?"
        case .pains: return "What gets in your way today?"
        case .relate: return "Which of these sound like you?"
        case .solution: return "Here's how SwiftNote handles that"
        case .features: return "Choose what to switch on"
        case .processing: return "Setting things up"
        case .demo: return "Try your first capture"
>>>>>>> origin/main
        case .permissions: return "Allow what you'll use"
        case .accessibility: return "Capture text from any app"
        case .dictation: return "Talk, it types"
        case .smart: return "Smart, and private"
        case .widgets: return "Notes on your desktop and notch"
        case .shortcuts: return "Shortcuts for everything"
        case .look: return "Make it yours"
        case .backups: return "Never lose a note"
        case .ready: return "You're all set"
        }
    }

    private var subtitle: String {
        switch step {
<<<<<<< HEAD
        case .welcome: return "A quick note app that lives in your menu bar. This takes about a minute, and everything can be changed later."
=======
        case .welcome: return "SwiftNote lives in your menu bar. Answer a few questions and it sets itself up around you. It takes about two minutes, and you can change everything later."
        case .goal: return "Pick one. It decides what we turn on first."
        case .pains: return "Pick any that sound like you, or none."
        case .relate: return "Drag the card, or use the buttons."
        case .solution: return "Based on what you told us."
        case .features: return "We picked these from your answers. Change anything."
        case .processing: return "One moment."
        case .demo: return "Add three quick lines. SwiftNote turns them into a note."
>>>>>>> origin/main
        case .permissions: return "All optional. Nothing leaves your Mac."
        case .accessibility: return "Select text anywhere, press a shortcut, and it lands in your quick note. macOS needs your say-so first."
        case .dictation: return "Pick how SwiftNote turns your voice into text."
        case .smart: return "These run on your Mac. Turn off anything you don't want."
        case .widgets: return "Add the Quick Note widget, Control Center buttons and the Atoll live activity."
        case .shortcuts: return "These work from any app. Click one to change it."
        case .look: return "Liquid Glass on macOS 26, frosted glass everywhere else."
        case .backups: return "Your notes are saved automatically."
        case .ready: return "Click the SwiftNote icon in your menu bar to start writing."
        }
    }

    @ViewBuilder private var page: some View {
        switch step {
<<<<<<< HEAD
        case .welcome: welcome
=======
        case .welcome: OnboardingPreviewCard()
        case .goal: OnboardingGoalPage(answers: $answers)
        case .pains: OnboardingPainsPage(answers: $answers)
        case .relate: OnboardingRelatePage(answers: $answers)
        case .solution: OnboardingSolutionPage(answers: answers)
        case .features: OnboardingFeaturesPage(answers: $answers)
        case .processing: OnboardingProcessingPage(lines: processingLines) { go(to: .demo) }
        case .demo: OnboardingDemoPage(goal: answers.goal)
>>>>>>> origin/main
        case .permissions: permissions
        case .accessibility: accessibilityPage
        case .dictation: dictation
        case .smart: smart
        case .widgets: widgetsPage
        case .shortcuts: shortcuts
        case .look: look
        case .backups: backups
        case .ready: ready
        }
    }

<<<<<<< HEAD
    // MARK: Welcome
    private var welcome: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                bullet("menubar.rectangle", "Click the menu bar icon to open your notes instantly")
                bullet("mic.fill", "Dictate with Apple speech or whisper.cpp, tidied up when you stop")
                bullet("sparkles", "Fix grammar and spot dates with Apple Intelligence, all on your Mac")
                bullet("text.viewfinder", "Capture selected text from any app with one shortcut")
                bullet("keyboard", "Global shortcuts work from any app")
                bullet("rectangle.3.group", "A desktop widget, Control Center buttons and an Atoll live activity")
                bullet("icloud", "Automatic backups, mirrored to a Desktop folder")
=======
    // MARK: Questions, setup pause and demo
    // MARK: Permissions
    private enum PermState { case granted, ask, denied(String) }

    private var micState: PermState {
        _ = tick
        if micOK { return .granted }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .denied, .restricted: return .denied("Privacy_Microphone")
        default: return .ask
        }
    }

    private var speechState: PermState {
        _ = tick
        if speechOK { return .granted }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .denied, .restricted: return .denied("Privacy_SpeechRecognition")
        default: return .ask
        }
    }

    private func eventKitState(_ status: EKAuthorizationStatus, anchor: String) -> PermState {
        _ = tick
        switch status {
        case .fullAccess: return .granted
        case .denied, .restricted: return .denied(anchor)
        default: return .ask
        }
    }

    private var grantedCount: Int {
        var count = 0
        for state in [micState, speechState,
                      eventKitState(ek.calendarAuthStatus, anchor: "Privacy_Calendars"),
                      eventKitState(ek.reminderAuthStatus, anchor: "Privacy_Reminders")] {
            if case .granted = state { count += 1 }
        }
        return count
    }

    private var permissions: some View {
        VStack(spacing: 12) {
            Button {
                Task { await allowAll() }
            } label: {
                Label(asking ? "Asking…" : "Allow everything below", systemImage: "checkmark.shield")
            }
            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
            .disabled(asking)
            permRow("mic.fill", "Microphone", "For dictation", micState) {
                Task { micOK = await Permissions.requestMicrophone(); tick += 1 }
            }
            permRow("waveform", "Speech recognition", "For Apple dictation", speechState) {
                Task { speechOK = await Permissions.requestSpeech(); tick += 1 }
            }
            permRow("calendar", "Calendar", "Add notes and dates as events",
                    eventKitState(ek.calendarAuthStatus, anchor: "Privacy_Calendars")) {
                Task { await EventKitManager.shared.requestCalendarAccess(); tick += 1 }
            }
            permRow("checklist", "Reminders", "Turn notes into reminders",
                    eventKitState(ek.reminderAuthStatus, anchor: "Privacy_Reminders")) {
                Task { await EventKitManager.shared.requestReminderAccess(); tick += 1 }
            }
            permRow("folder", "Desktop folder", "Creates ~/Desktop/\(settings.desktopFolderName)", desktopOK ? .granted : .ask) {
                desktopOK = backup.createDesktopFolder()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func permRow(_ symbol: String, _ title: String, _ detail: String, _ state: PermState, action: @escaping () -> Void) -> some View {
        Card {
            HStack {
                Image(systemName: symbol).frame(width: 24).foregroundStyle(settings.accentColor).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline); Text(detail).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                switch state {
                case .granted:
                    Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .ask:
                    Button("Allow", action: action).buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                case .denied(let anchor):
                    Button("Open Settings") { Permissions.openPrivacyPane(anchor) }
                        .buttonStyle(SoftButtonStyle(tint: .orange))
                        .help("You turned this off earlier. Turn it back on in System Settings ▸ Privacy & Security.")
                }
>>>>>>> origin/main
            }
        }
    }

<<<<<<< HEAD
    private func bullet(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 22).foregroundStyle(settings.accentColor).accessibilityHidden(true)
            Text(text)
        }
    }

    // MARK: Permissions
    private enum PermState { case granted, ask, denied(String) }

    private var micState: PermState {
        _ = tick
        if micOK { return .granted }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .denied, .restricted: return .denied("Privacy_Microphone")
        default: return .ask
        }
    }

    private var speechState: PermState {
        _ = tick
        if speechOK { return .granted }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .denied, .restricted: return .denied("Privacy_SpeechRecognition")
        default: return .ask
        }
    }

    private func eventKitState(_ status: EKAuthorizationStatus, anchor: String) -> PermState {
        _ = tick
        switch status {
        case .fullAccess: return .granted
        case .denied, .restricted: return .denied(anchor)
        default: return .ask
        }
    }

    private var grantedCount: Int {
        var count = 0
        for state in [micState, speechState,
                      eventKitState(ek.calendarAuthStatus, anchor: "Privacy_Calendars"),
                      eventKitState(ek.reminderAuthStatus, anchor: "Privacy_Reminders")] {
            if case .granted = state { count += 1 }
        }
        return count
    }

    private var permissions: some View {
        VStack(spacing: 12) {
            Button {
                Task { await allowAll() }
            } label: {
                Label(asking ? "Asking…" : "Allow everything below", systemImage: "checkmark.shield")
            }
            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
            .disabled(asking)
            permRow("mic.fill", "Microphone", "For dictation", micState) {
                Task { micOK = await Permissions.requestMicrophone(); tick += 1 }
            }
            permRow("waveform", "Speech recognition", "For Apple dictation", speechState) {
                Task { speechOK = await Permissions.requestSpeech(); tick += 1 }
            }
            permRow("calendar", "Calendar", "Add notes and dates as events",
                    eventKitState(ek.calendarAuthStatus, anchor: "Privacy_Calendars")) {
                Task { await EventKitManager.shared.requestCalendarAccess(); tick += 1 }
            }
            permRow("checklist", "Reminders", "Turn notes into reminders",
                    eventKitState(ek.reminderAuthStatus, anchor: "Privacy_Reminders")) {
                Task { await EventKitManager.shared.requestReminderAccess(); tick += 1 }
            }
            permRow("folder", "Desktop folder", "Creates ~/Desktop/\(settings.desktopFolderName)", desktopOK ? .granted : .ask) {
                desktopOK = backup.createDesktopFolder()
=======
    /// Runs the system prompts one after another, so only one dialog is on screen at a time.
    private func allowAll() async {
        asking = true
        defer { asking = false; tick += 1 }
        micOK = await Permissions.requestMicrophone()
        speechOK = await Permissions.requestSpeech()
        await EventKitManager.shared.requestCalendarAccess()
        await EventKitManager.shared.requestReminderAccess()
    }

    // MARK: Accessibility
    private var accessibilityPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                HStack {
                    Image(systemName: access.isOn ? "checkmark.circle.fill" : "circle.dashed")
                        .font(.system(size: 22)).foregroundStyle(access.isOn ? .green : .secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(access.isOn ? "\(pane.name) is on" : "\(pane.name) is off").font(.headline)
                        Text(access.isOn ? "Press \(HotkeyAction.captureSelection.defaultShortcut.readableString) anywhere to capture the selected text."
                                            : "SwiftNote only presses ⌘C in the app you're using, when you ask. It never reads your screen or keystrokes.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
            }
            if !access.isOn {
                DragDemo()
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(pane.steps.enumerated()), id: \.offset) { index, text in
                        instruction("\(index + 1)", text)
                    }
                }
                HStack {
                    Button { AccessibilityAccess.guideUser() } label: {
                        Label("Open \(pane.name) settings", systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                    if pane.needsManualConfirm {
                        Button("I've turned it on") { access.confirmByHand(true) }
                            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                            .help("macOS 27.3 may not report this permission to apps. Use this if you added SwiftNote and the page hasn't noticed.")
                    }
                }
                Text("Optional. You can turn this on later from the Capture selected text shortcut.")
                    .font(.caption).foregroundStyle(.secondary)
>>>>>>> origin/main
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

<<<<<<< HEAD
    private func permRow(_ symbol: String, _ title: String, _ detail: String, _ state: PermState, action: @escaping () -> Void) -> some View {
        Card {
            HStack {
                Image(systemName: symbol).frame(width: 24).foregroundStyle(settings.accentColor).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline); Text(detail).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                switch state {
                case .granted:
                    Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .ask:
                    Button("Allow", action: action).buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                case .denied(let anchor):
                    Button("Open Settings") { Permissions.openPrivacyPane(anchor) }
                        .buttonStyle(SoftButtonStyle(tint: .orange))
                        .help("You turned this off earlier. Turn it back on in System Settings ▸ Privacy & Security.")
                }
            }
        }
    }

    /// Runs the system prompts one after another, so only one dialog is on screen at a time.
    private func allowAll() async {
        asking = true
        defer { asking = false; tick += 1 }
        micOK = await Permissions.requestMicrophone()
        speechOK = await Permissions.requestSpeech()
        await EventKitManager.shared.requestCalendarAccess()
        await EventKitManager.shared.requestReminderAccess()
    }

    // MARK: Accessibility
    private var accessibilityPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                HStack {
                    Image(systemName: access.isOn ? "checkmark.circle.fill" : "circle.dashed")
                        .font(.system(size: 22)).foregroundStyle(access.isOn ? .green : .secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(access.isOn ? "\(pane.name) is on" : "\(pane.name) is off").font(.headline)
                        Text(access.isOn ? "Press \(HotkeyAction.captureSelection.defaultShortcut.readableString) anywhere to capture the selected text."
                                            : "SwiftNote only presses ⌘C in the app you're using, when you ask. It never reads your screen or keystrokes.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
            }
            if !access.isOn {
                DragDemo()
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(pane.steps.enumerated()), id: \.offset) { index, text in
                        instruction("\(index + 1)", text)
                    }
                }
                HStack {
                    Button { AccessibilityAccess.guideUser() } label: {
                        Label("Open \(pane.name) settings", systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                    if pane.needsManualConfirm {
                        Button("I've turned it on") { access.confirmByHand(true) }
                            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                            .help("macOS 27.3 may not report this permission to apps. Use this if you added SwiftNote and the page hasn't noticed.")
                    }
                }
                Text("Optional. You can turn this on later from the Capture selected text shortcut.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func instruction(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(.caption.bold()).foregroundStyle(.white)
                .frame(width: 20, height: 20).background(Circle().fill(settings.accentColor))
                .accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }

=======
    private func instruction(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(.caption.bold()).foregroundStyle(.white)
                .frame(width: 20, height: 20).background(Circle().fill(settings.accentColor))
                .accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }

>>>>>>> origin/main
    // MARK: Dictation
    private var dictation: some View {
        VStack(spacing: 12) {
            ForEach(DictationEngine.allCases) { engine in
                Button { settings.dictationEngine = engine } label: {
                    Card {
                        HStack {
                            Image(systemName: engine.symbol).frame(width: 24)
                            VStack(alignment: .leading) { Text(engine.title).font(.headline); Text(engine.summary).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            if settings.dictationEngine == engine { Image(systemName: "checkmark.circle.fill").foregroundStyle(settings.accentColor) }
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(settings.dictationEngine == engine ? .isSelected : [])
            }
            if settings.dictationEngine != .apple {
                Button("Set up Whisper models…") { AdvancedNav.shared.open(.whisper) }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
            }
        }
    }

    // MARK: Smart features
    private var smart: some View {
        VStack(spacing: 12) {
            if !AppleIntelligence.isAvailable {
                Text("Apple Intelligence isn't available here: \(AppleIntelligence.unavailableReason) Spelling, dates and formatting still work with built-in tools.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    ToggleRow(title: "Writing help", detail: "A ✨ Assist menu fixes grammar, improves, shortens and summarises.",
                              isOn: settings.binding(\.assistEnabled))
                    ToggleRow(title: "Suggest adding dates to Calendar", detail: "Write “lunch Friday at 1pm” and a chip offers to add it.",
                              isOn: settings.binding(\.suggestDates))
                    ToggleRow(title: "Format dictation when it finishes", detail: "Times, percentages, lists and paragraph breaks.",
                              isOn: settings.binding(\.formatDictation))
                    ToggleRow(title: "Find notes in Spotlight", detail: "Sticky notes show up in Spotlight searches.",
                              isOn: settings.binding(\.spotlightIndexing))
                }
            }
        }
    }

    // MARK: Widgets and Atoll
    private var widgetsPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Desktop widget and Control Center", systemImage: "rectangle.3.group.fill").font(.headline)
                        Spacer()
                        if SharedStore.isConfigured {
                            statusPill(widgetProbe.added ? "On your desktop" : "Not added yet", good: widgetProbe.added)
                        }
                    }
                    if SharedStore.isConfigured {
                        instruction("1", "Right-click the desktop and choose Edit Widgets.")
                        instruction("2", "Search for SwiftNote and add Quick Note.")
                        if #available(macOS 26, *) {
                            instruction("3", "Open Control Center settings and add New Note and Dictate.")
                            Button("Open Control Center settings") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension") { NSWorkspace.shared.open(url) }
                            }
                            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                        }
                        Text("This page checks for the widget every couple of seconds.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("This build doesn't include the widgets. They need a copy of SwiftNote signed with your Apple ID: run ./add-widgets.sh, open SwiftNoteWidgets.xcodeproj and press ⌘R.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Button("Open the build guide") { NSWorkspace.shared.open(AppLinks.repoURL.appendingPathComponent("blob/main/BUILDING.md")) }
                            .buttonStyle(SoftButtonStyle(tint: .orange))
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Atoll live activity", systemImage: "rectangle.topthird.inset.filled").font(.headline)
                        Spacer()
                        if !atoll.installed { statusPill("Atoll not found", good: false) }
                        else { statusPill(atoll.approved ? "Allowed" : "Needs approval", good: atoll.approved) }
                    }
                    Text("Shows a Dictating live activity in the notch while you speak.").font(.callout).foregroundStyle(.secondary)
                    if !atoll.installed {
                        Text("Install Atoll, the notch app for Mac, then come back. SwiftNote is added to Atoll ▸ Settings ▸ Extensions when you allow it.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Button("About Atoll extensions") { NSWorkspace.shared.open(URL(string: "https://github.com/ebullioscopic/AtollExtensionKit")!) }
                            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                    } else if !atoll.approved {
                        Button("Ask Atoll to allow SwiftNote") {
                            Task {
                                if await AtollBridge.shared.requestAccess() == false {
                                    ToastCenter.shared.show("Open Atoll ▸ Settings ▸ Extensions and allow SwiftNote")
                                }
                            }
                        }
                        .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                    }
                    ToggleRow(title: "Show Dictating in the notch", isOn: settings.binding(\.atollEnabled))
                }
            }
        }
    }

    private func statusPill(_ text: String, good: Bool) -> some View {
        Text(text).font(.caption.weight(.medium))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill((good ? Color.green : Color.orange).opacity(0.2)))
            .foregroundStyle(good ? Color.green : Color.orange)
    }

    // MARK: Shortcuts, look, backups
    private var shortcuts: some View {
        Card { VStack(spacing: 10) { ForEach(HotkeyAction.allCases) { ShortcutRecorderRow(action: $0) } } }
    }

    private var look: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Sync with system (light / dark)", isOn: settings.binding(\.appearanceSync))
                if !settings.appearanceSync {
                    Picker("Mode", selection: settings.binding(\.isDarkMode)) { Text("Light").tag(false); Text("Dark").tag(true) }
                        .pickerStyle(.segmented)
                }
                Picker("Background", selection: settings.binding(\.backgroundStyle)) {
                    ForEach(BackgroundStyle.allCases) { Text($0.title).tag($0) }
                }.pickerStyle(.segmented)
                HStack {
                    Text("Accent")
                    ForEach(accents, id: \.self) { hex in
                        Button { settings.accentHex = hex } label: {
                            Circle().fill((Color(hex: hex) ?? .blue)).frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.white.opacity(settings.accentHex == hex ? 0.9 : 0), lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Accent \(hex)")
                        .accessibilityAddTraits(settings.accentHex == hex ? .isSelected : [])
                    }
                    CustomAccentButton(size: 22)
                }
                Text("Menu bar icon").font(.headline)
                MenuIconPicker()
            }
        }
    }

    private var backups: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Auto-backup to Application Support/SwiftNote", isOn: settings.binding(\.autoBackupEnabled))
                Toggle("Mirror to ~/Desktop/\(settings.desktopFolderName) (iCloud Desktop)", isOn: settings.binding(\.desktopMirrorEnabled))
                Toggle("Show in Dock (opens the Manager window)", isOn: settings.binding(\.showInDock))
                Toggle("Launch at login", isOn: Binding(get: { LaunchAtLogin.isEnabled }, set: { try? LaunchAtLogin.set($0) }))
<<<<<<< HEAD
            }
        }
    }

    // MARK: All set
    private var ready: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    summaryRow("mic.fill", "Dictation", settings.dictationEngine.title)
                    summaryRow("hand.raised.fill", "Permissions", "\(grantedCount) of 4 allowed")
                    summaryRow("accessibility", pane.shortName, access.isOn ? "On" : "Off")
                    summaryRow("sparkles", "Writing help", settings.assistEnabled ? (AppleIntelligence.isAvailable ? "On, with Apple Intelligence" : "On, with built-in tools") : "Off")
                    summaryRow("rectangle.3.group.fill", "Widget", SharedStore.isConfigured ? (widgetProbe.added ? "On your desktop" : "Not added") : "Not in this build")
                    summaryRow("rectangle.topthird.inset.filled", "Atoll", atoll.approved ? "Allowed" : (atoll.installed ? "Needs approval" : "Not installed"))
                    summaryRow("externaldrive.fill", "Backups", settings.autoBackupEnabled ? "On" : "Off")
                }
            }
            Text("Reopen this tour any time from Help or Advanced Settings.").font(.caption).foregroundStyle(.secondary)
        }
    }

=======
            }
        }
    }

    // MARK: All set
    private var ready: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    summaryRow("mic.fill", "Dictation", settings.dictationEngine.title)
                    summaryRow("hand.raised.fill", "Permissions", "\(grantedCount) of 4 allowed")
                    summaryRow("accessibility", pane.shortName, access.isOn ? "On" : "Off")
                    summaryRow("sparkles", "Writing help", settings.assistEnabled ? (AppleIntelligence.isAvailable ? "On, with Apple Intelligence" : "On, with built-in tools") : "Off")
                    summaryRow("rectangle.3.group.fill", "Widget", SharedStore.isConfigured ? (widgetProbe.added ? "On your desktop" : "Not added") : "Not in this build")
                    summaryRow("rectangle.topthird.inset.filled", "Atoll", atoll.approved ? "Allowed" : (atoll.installed ? "Needs approval" : "Not installed"))
                    summaryRow("externaldrive.fill", "Backups", settings.autoBackupEnabled ? "On" : "Off")
                }
            }
            Text("Reopen this tour any time from Help or Advanced Settings.").font(.caption).foregroundStyle(.secondary)
        }
    }

>>>>>>> origin/main
    private func summaryRow(_ symbol: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 22).foregroundStyle(settings.accentColor).accessibilityHidden(true)
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

<<<<<<< HEAD
=======
    /// Switches on what the person chose. Runs once, as they leave the "what to switch on" page.
    private func applyAnswers() {
        let chosen = answers.features
        settings.dictationEnabled = chosen.contains(.dictation)
        settings.assistEnabled = chosen.contains(.smart)
        settings.smartCalendar = chosen.contains(.smart)
        settings.atollEnabled = chosen.contains(.widgets)
        settings.autoBackupEnabled = chosen.contains(.backups)
        answers.save()
    }

    /// What the setup pause lists: only things that really were switched on.
    private var processingLines: [String] {
        var out: [String] = []
        if answers.features.contains(.dictation) { out.append("Dictation is switched on") }
        if answers.features.contains(.capture) { out.append("Capture from other apps is switched on") }
        if answers.features.contains(.smart) { out.append("Writing help and date chips are switched on") }
        if answers.features.contains(.widgets) { out.append("Widgets and Atoll are switched on") }
        if answers.features.contains(.backups) { out.append("Automatic backups are switched on") }
        out.append("Your first note is ready to write")
        return out
    }

>>>>>>> origin/main
    private func finish() {
        answers.save()
        settings.onboardingCompleted = true
        BackupManager.shared.configure()
        _ = BackupManager.shared.runBackup(manual: false)
        // Make sure Atoll has been asked, so SwiftNote is listed under Atoll ▸ Settings ▸ Extensions.
        if settings.atollEnabled, AtollBridge.isCompiledIn { Task { await AtollBridge.shared.requestAccess() } }
        DragInHelper.shared.hide()
        Windows.onboarding.close()
        if settings.showInDock { Windows.manager.show() } else { PanelController.shared.show() }
    }
}

// MARK: - Drag demo
/// A looping picture of what to do: the SwiftNote icon travels up into the Accessibility list.
private struct DragDemo: View {
<<<<<<< HEAD
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropped = false

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                row(PrivacyPane.current().shortName, on: false, dim: true)
                Divider().opacity(0.4)
                row("SwiftNote", on: dropped, dim: !dropped, icon: dropped)
                Divider().opacity(0.4)
                row("Other apps", on: false, dim: true)
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
            .frame(height: 108)
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 34, height: 34)
                .shadow(radius: 3, y: 2)
                .offset(x: dropped ? -150 : 150, y: dropped ? 38 : 118)
                .opacity(dropped ? 0 : 1)
        }
        .frame(height: 160, alignment: .top)
        .clipped()
        .accessibilityHidden(true)
        .onAppear { loop() }
    }

    private func row(_ title: String, on: Bool, dim: Bool, icon: Bool = false) -> some View {
        HStack(spacing: 8) {
            if icon { Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20) }
            Text(title).font(.system(size: 12)).foregroundStyle(dim ? .secondary : .primary)
            Spacer()
            Capsule().fill(on ? settings.accentColor : Color.primary.opacity(0.18)).frame(width: 30, height: 18)
                .overlay(Circle().fill(.white).frame(width: 14, height: 14).offset(x: on ? 6 : -6))
        }
        .padding(.horizontal, 12).frame(height: 36)
    }

    private func loop() {
        guard settings.animationsEnabled && !reduceMotion else { dropped = true; return }
        Task { @MainActor in
            while !Task.isCancelled {
                withAnimation(.easeInOut(duration: 1.1)) { dropped = true }
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                dropped = false
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }
    }
}

// MARK: - Onboarding backdrop: opaque frosted glass with an aurora around the edges
struct OnboardingBackdrop: View {
=======
>>>>>>> origin/main
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropped = false

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                row(PrivacyPane.current().shortName, on: false, dim: true)
                Divider().opacity(0.4)
                row("SwiftNote", on: dropped, dim: !dropped, icon: dropped)
                Divider().opacity(0.4)
                row("Other apps", on: false, dim: true)
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
            .frame(height: 108)
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 34, height: 34)
                .shadow(radius: 3, y: 2)
                .offset(x: dropped ? -150 : 150, y: dropped ? 38 : 118)
                .opacity(dropped ? 0 : 1)
        }
        .frame(height: 160, alignment: .top)
        .clipped()
        .accessibilityHidden(true)
        .onAppear { loop() }
    }

    private func row(_ title: String, on: Bool, dim: Bool, icon: Bool = false) -> some View {
        HStack(spacing: 8) {
            if icon { Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20) }
            Text(title).font(.system(size: 12)).foregroundStyle(dim ? .secondary : .primary)
            Spacer()
            Capsule().fill(on ? settings.accentColor : Color.primary.opacity(0.18)).frame(width: 30, height: 18)
                .overlay(Circle().fill(.white).frame(width: 14, height: 14).offset(x: on ? 6 : -6))
        }
        .padding(.horizontal, 12).frame(height: 36)
    }

    private func loop() {
        guard settings.animationsEnabled && !reduceMotion else { dropped = true; return }
        Task { @MainActor in
            while !Task.isCancelled {
                withAnimation(.easeInOut(duration: 1.1)) { dropped = true }
                try? await Task.sleep(for: .milliseconds(2200))
                dropped = false
                try? await Task.sleep(for: .milliseconds(700))
            }
        }
    }
}

// MARK: - Onboarding backdrop: calm frosted glass, no glow
struct OnboardingBackdrop: View {
    var body: some View {
        ZStack {
            VisualEffectView(material: .underWindowBackground)
            Color(nsColor: .windowBackgroundColor).opacity(0.72)
        }
        .clipped()
    }
}

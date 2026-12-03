//
//  Onboarding.swift
//  SwiftNote — first-run tour.
//

import SwiftUI
import AppKit
import EventKit
import AVFoundation
import Speech

struct OnboardingView: View {
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var backup = BackupManager.shared
    @ObservedObject private var ek = EventKitManager.shared
    @ObservedObject private var atoll = AtollBridge.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var forward = true
    @State private var micOK = Permissions.microphoneGranted
    @State private var speechOK = Permissions.speechGranted
    @State private var desktopOK = false
    @State private var asking = false
    /// Bumped after a permission prompt so the rows re-read the system status.
    @State private var tick = 0

    private let titles = ["Welcome", "Permissions", "Dictation", "Smart features", "Shortcuts", "Look & feel", "Backups", "All set"]
    private let accents: [String] = ["#4A90E2", "#7C5CFF", "#FF5C8A", "#FF9F1C", "#2EC4B6", "#34C759"]
    private var isLast: Bool { step == titles.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            progress
            ZStack {
                ScrollView {
                    VStack(spacing: 16) { page }
                        .padding(28)
                        .frame(maxWidth: .infinity)
                }
                .id(step)
                .transition(pageTransition)
            }
            .clipped()
            Divider().opacity(0.4)
            HStack {
                if step > 0 { Button("Back") { go(to: step - 1) } }
                Spacer()
                if !isLast {
                    Button("Next") { go(to: step + 1) }
                        .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Start using SwiftNote") { finish() }
                        .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(16)
        }
        .background(OnboardingBackdrop().ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            if !isLast {
                Button { finish() } label: {
                    Label("Skip onboarding", systemImage: "forward.end")
                }
                .buttonStyle(SoftButtonStyle(tint: .secondary))
                .padding(.top, 10).padding(.trailing, 14)
                .help("Skip the tour. You can reopen it from Help.")
            }
        }
        .toastOverlay()
    }

    // MARK: Navigation
    private var movesWithAnimation: Bool { settings.animationsEnabled && !reduceMotion }

    private var pageTransition: AnyTransition {
        guard movesWithAnimation else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private func go(to target: Int) {
        guard target >= 0, target < titles.count, target != step else { return }
        forward = target > step
        if movesWithAnimation {
            withAnimation(.spring(duration: 0.38, bounce: 0)) { step = target }
        } else {
            step = target
        }
    }

    private var progress: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(0..<titles.count, id: \.self) { i in
                    Button { go(to: i) } label: {
                        Capsule()
                            .fill(i <= step ? settings.accentColor : Color.primary.opacity(0.15))
                            .frame(height: 4)
                            .frame(maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(height: 16)
                    .help(titles[i])
                    .accessibilityLabel("Step \(i + 1) of \(titles.count): \(titles[i])")
                    .accessibilityAddTraits(i == step ? .isSelected : [])
                }
            }
            Text("Step \(step + 1) of \(titles.count) · \(titles[step])")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 28).padding(.top, 40)
    }

    @ViewBuilder private var page: some View {
        switch step {
        case 0: welcome
        case 1: permissions
        case 2: dictation
        case 3: smart
        case 4: shortcuts
        case 5: look
        case 6: backups
        default: ready
        }
    }

    private func header(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(settings.accentColor)
                .accessibilityHidden(true)
            Text(title).font(.title.bold())
            Text(subtitle).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    // MARK: Pages
    private var welcome: some View {
        VStack(spacing: 18) {
            header("bolt.fill", "Welcome to SwiftNote", "A quick note-taking app that lives in your menu bar. Write, dictate, pin sticky notes and never lose a thought.")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    bullet("menubar.rectangle", "Click the menu bar icon to open your notes instantly")
                    bullet("mic.fill", "Dictate with Apple speech or whisper.cpp, tidied up when you stop")
                    bullet("sparkles", "Fix grammar and spot dates with Apple Intelligence, all on your Mac")
                    bullet("keyboard", "Global shortcuts work from any app")
                    bullet("icloud", "Automatic backups, mirrored to a Desktop folder")
                    bullet("macwindow", "Optional Dock mode with a full Manager window")
                }
            }
            Text("This takes about a minute. Everything can be changed later in Advanced Settings.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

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
        if atoll.approved { count += 1 }
        return count
    }

    private var permissions: some View {
        VStack(spacing: 14) {
            header("hand.raised.fill", "Permissions", "Everything is optional. Allow only what you want to use. Nothing leaves your Mac.")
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
            atollRow
        }
    }

    private var atollRow: some View {
        Card {
            HStack {
                Image(systemName: "rectangle.topthird.inset.filled").frame(width: 24).foregroundStyle(settings.accentColor)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Atoll notch app").font(.headline)
                    Text(atollDetail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !AtollBridge.isCompiledIn {
                    Text("Not in this build").font(.caption).foregroundStyle(.secondary)
                } else if atoll.approved {
                    Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button("Allow") {
                        Task {
                            if await AtollBridge.shared.requestAccess() == false {
                                ToastCenter.shared.show("Open Atoll ▸ Settings ▸ Extensions and allow SwiftNote")
                            }
                        }
                    }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                }
            }
        }
    }

    private var atollDetail: String {
        AtollBridge.isCompiledIn
            ? "Shows a Dictating live activity in the notch. Approve it in Atoll ▸ Settings ▸ Extensions."
            : "Optional. Add the AtollExtensionKit package in Xcode to turn this on."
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
        if AtollBridge.isCompiledIn { await AtollBridge.shared.requestAccess() }
    }

    // MARK: Dictation
    private var dictation: some View {
        VStack(spacing: 16) {
            header("mic.fill", "Dictation", "Pick how SwiftNote turns your voice into text.")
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
        VStack(spacing: 16) {
            header("sparkles", "Smart features", "These run on your Mac. Turn off anything you don't want.")
            if !AppleIntelligence.isAvailable {
                Text("Apple Intelligence isn't available here: \(AppleIntelligence.unavailableReason) Spelling, dates and formatting still work with built-in tools.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
                    if AtollBridge.isCompiledIn {
                        ToggleRow(title: "Atoll live activity", detail: "Show Dictating in the notch.",
                                  isOn: settings.binding(\.atollEnabled))
                    }
                }
            }
        }
    }

    // MARK: Shortcuts, look, backups
    private var shortcuts: some View {
        VStack(spacing: 16) {
            header("keyboard", "Global shortcuts", "These work from any app. Click one to change it.")
            Card { VStack(spacing: 10) { ForEach(HotkeyAction.allCases) { ShortcutRecorderRow(action: $0) } } }
        }
    }

    private var look: some View {
        VStack(spacing: 16) {
            header("paintbrush.fill", "Look & feel", "Liquid Glass on macOS 26, frosted glass everywhere else.")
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
    }

    private var backups: some View {
        VStack(spacing: 16) {
            header("externaldrive.fill", "Backups & Dock", "Your notes are saved automatically.")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Auto-backup to Application Support/SwiftNote", isOn: settings.binding(\.autoBackupEnabled))
                    Toggle("Mirror to ~/Desktop/\(settings.desktopFolderName) (iCloud Desktop)", isOn: settings.binding(\.desktopMirrorEnabled))
                    Toggle("Show in Dock (opens the Manager window)", isOn: settings.binding(\.showInDock))
                    Toggle("Launch at login", isOn: Binding(get: { LaunchAtLogin.isEnabled }, set: { try? LaunchAtLogin.set($0) }))
                }
            }
            Text("You can change all of this later in Advanced Settings.").font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: All set
    private var ready: some View {
        VStack(spacing: 16) {
            header("checkmark.seal.fill", "You're all set", "Click the SwiftNote icon in your menu bar to start writing.")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    summaryRow("mic.fill", "Dictation", settings.dictationEngine.title)
                    summaryRow("hand.raised.fill", "Permissions", "\(grantedCount) allowed")
                    summaryRow("sparkles", "Writing help", settings.assistEnabled ? (AppleIntelligence.isAvailable ? "On, with Apple Intelligence" : "On, with built-in tools") : "Off")
                    summaryRow("externaldrive.fill", "Backups", settings.autoBackupEnabled ? "On" : "Off")
                }
            }
            Text("Reopen this tour any time from Help or Advanced Settings.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func summaryRow(_ symbol: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 22).foregroundStyle(settings.accentColor).accessibilityHidden(true)
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func finish() {
        settings.onboardingCompleted = true
        BackupManager.shared.configure()
        _ = BackupManager.shared.runBackup(manual: false)
        // Make sure Atoll has been asked, so SwiftNote is listed under Atoll ▸ Settings ▸ Extensions.
        if settings.atollEnabled, AtollBridge.isCompiledIn { Task { await AtollBridge.shared.requestAccess() } }
        Windows.onboarding.close()
        if settings.showInDock { Windows.manager.show() } else { PanelController.shared.show() }
    }
}


// MARK: - Onboarding backdrop: opaque frosted glass with an aurora around the edges
struct OnboardingBackdrop: View {
    @ObservedObject private var settings = AppSettings.shared

    private struct Blob {
        let color: Color
        let anchor: UnitPoint
        let size: CGFloat
        let speed: Double
        let phase: Double
    }

    private var blobs: [Blob] {
        [
            Blob(color: settings.accentColor, anchor: .topLeading, size: 0.80, speed: 0.30, phase: 0.0),
            Blob(color: Color(red: 0.20, green: 0.85, blue: 0.70), anchor: .topTrailing, size: 0.75, speed: 0.22, phase: 1.7),
            Blob(color: Color(red: 0.62, green: 0.35, blue: 1.00), anchor: .bottomTrailing, size: 0.80, speed: 0.27, phase: 3.1),
            Blob(color: Color(red: 1.00, green: 0.40, blue: 0.70), anchor: .bottomLeading, size: 0.70, speed: 0.20, phase: 4.6),
            Blob(color: Color(red: 0.30, green: 0.65, blue: 1.00), anchor: .top, size: 0.55, speed: 0.35, phase: 2.4),
            Blob(color: Color(red: 0.40, green: 1.00, blue: 0.55), anchor: .bottom, size: 0.55, speed: 0.25, phase: 5.2)
        ]
    }

    var body: some View {
        ZStack {
            // Frosted base, deliberately fairly opaque.
            VisualEffectView(material: .underWindowBackground)
            Color(nsColor: .windowBackgroundColor).opacity(0.72)

            if !GlassSupport.reduceTransparency {
                TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !settings.animationsEnabled)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    GeometryReader { geo in
                        ZStack {
                            ForEach(0..<blobs.count, id: \.self) { i in
                                let b = blobs[i]
                                let d = min(geo.size.width, geo.size.height) * b.size
                                let dx = CGFloat(sin(t * b.speed + b.phase)) * geo.size.width * 0.06
                                let dy = CGFloat(cos(t * b.speed * 0.8 + b.phase)) * geo.size.height * 0.06
                                Ellipse()
                                    .fill(b.color.opacity(0.55))
                                    .frame(width: d * 1.25, height: d)
                                    .blur(radius: 70)
                                    .position(point(for: b.anchor, in: geo.size, dx: dx, dy: dy))
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .opacity(0.55)
                // Keep the middle calm so text stays readable; the glow lives around the edges.
                .mask(
                    RadialGradient(colors: [.black.opacity(0.15), .black], center: .center,
                                   startRadius: 120, endRadius: 520)
                )
            }
        }
        .clipped()
    }

    private func point(for anchor: UnitPoint, in size: CGSize, dx: CGFloat, dy: CGFloat) -> CGPoint {
        CGPoint(x: size.width * anchor.x + dx, y: size.height * anchor.y + dy)
    }
}

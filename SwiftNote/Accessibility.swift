//
//  Accessibility.swift
//  SwiftNote — the Accessibility permission, the helper that lets people drag SwiftNote into the System Settings
//  list, and the one feature that needs it: copying the selected text from any app into the quick note.
//

import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - What macOS calls this permission
/// Apple renamed the permission twice. macOS 14 to 26 call it Accessibility. macOS 27 calls it "Device Control and Data Access".
/// macOS 27.3 splits that into "System & App Protection Override" (controlling other apps) and a separate Accessibility.
enum PrivacyPane: Equatable {
    case accessibility, deviceControl, protectionOverride

    static func current(_ v: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> PrivacyPane {
        if v.majorVersion < 27 { return .accessibility }
        if v.majorVersion > 27 || v.minorVersion >= 3 { return .protectionOverride }
        return .deviceControl
    }

    /// The name on the row in System Settings ▸ Privacy & Security.
    var name: String {
        switch self {
        case .accessibility: return "Accessibility"
        case .deviceControl: return "Device Control and Data Access"
        case .protectionOverride: return "System & App Protection Override"
        }
    }

    /// A short name for the sidebar and summary.
    var shortName: String {
        switch self {
        case .accessibility: return "Accessibility"
        case .deviceControl: return "Device control"
        case .protectionOverride: return "App control"
        }
    }

    /// What to do, in order, for this version of macOS.
    var steps: [String] {
        switch self {
        case .accessibility:
            return ["Click the button below. System Settings opens on Privacy & Security ▸ Accessibility.",
                    "Drag the SwiftNote icon from the helper under that window into the list, or find SwiftNote in the list.",
                    "Switch SwiftNote on. This page notices and checks itself off."]
        case .deviceControl:
            return ["Click the button below. System Settings opens on Privacy & Security ▸ Device Control and Data Access. macOS 27 renamed Accessibility to this.",
                    "Drag the SwiftNote icon from the helper under that window into the list, or find SwiftNote in the list.",
                    "Switch SwiftNote on and click Allow if macOS asks. This page notices and checks itself off."]
        case .protectionOverride:
            return ["Click the button below. In Privacy & Security, open System & App Protection Override. If System Settings doesn't jump there, scroll to it.",
<<<<<<< HEAD
                    "Click Choose Apps. Don't pick Override System Protections: that gives control of the whole Mac, and SwiftNote only needs itself.",
                    "Drag the SwiftNote icon from the helper into the list, or add it with +. Click Allow, then confirm with Touch ID or your password.",
                    "If capture still doesn't work afterwards, also add SwiftNote under Accessibility, which macOS 27.3 now keeps as a separate pane.",
                    "macOS shows a blue indicator in the menu bar while SwiftNote controls another app. That is normal."]
=======
                    "Click + below the list of apps and authenticate if asked.",
                    "Drag the SwiftNote icon from the helper beside the window into the dialog that opens, then click Add.",
                    "When macOS asks what SwiftNote is allowed to control, choose Override System Protections and confirm.",
                    "macOS shows a blue indicator in the menu bar while an app uses this. That is normal."]
>>>>>>> origin/main
        }
    }

    var needsManualConfirm: Bool { self == .protectionOverride }
}

// MARK: - Permission
enum AccessibilityAccess {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt, which also adds SwiftNote to the Accessibility list.
    @discardableResult
    static func prompt() -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    /// The Privacy & Security page itself, which opens even when a pane link doesn't (macOS 27.3 beta ignored the Accessibility link).
    static let privacyRootURL = URL(string: "x-apple.systempreferences:com.apple.preference.security")!

    static func openSettings() {
        NSWorkspace.shared.open(settingsURL, configuration: NSWorkspace.OpenConfiguration()) { app, error in
            guard app == nil || error != nil else { return }
            NSWorkspace.shared.open(privacyRootURL)
        }
    }

    /// Prompt, open the right System Settings pane and show the drag-in helper under it.
    @MainActor static func guideUser() {
        prompt()
        openSettings()
        DragInHelper.shared.show()
    }
}

/// Watches the permission, because macOS gives no callback when it changes.
@MainActor
final class AccessibilityWatcher: ObservableObject {
    static let shared = AccessibilityWatcher()
    @Published private(set) var trusted = AXIsProcessTrusted()
    /// On macOS 27.3 the system's yes/no answer may not follow the new pane, so the person can confirm by hand.
    @Published private(set) var userConfirmed = UserDefaults.standard.bool(forKey: "accessUserConfirmed")
    private var timer: Timer?

    /// True when macOS says so, or the person said they turned it on.
    var isOn: Bool { trusted || userConfirmed }

    func confirmByHand(_ value: Bool) {
        userConfirmed = value
        UserDefaults.standard.set(value, forKey: "accessUserConfirmed")
    }

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        let now = AXIsProcessTrusted()
        if now != trusted { trusted = now }
        if now && userConfirmed { confirmByHand(false) }   // the system agrees now, so drop the manual flag
    }
}

// MARK: - Drag-in helper
/// A small floating panel that sits under the System Settings window with SwiftNote's icon on it.
/// Dragging the icon into the Accessibility list adds the app, the same as the + button does.
@MainActor
final class DragInHelper {
    static let shared = DragInHelper()
    private var panel: NSPanel?
    private var follow: Timer?
<<<<<<< HEAD
    private let size = NSSize(width: 400, height: 92)
=======
    /// A slim bar under Settings for macOS 14-27.2. On 27.3 the steps and the icon to drag sit in a card beside Settings,
    /// because the "+" dialog that opens would cover a bar underneath.
    private var size = NSSize(width: 400, height: 92)
    private var isCard: Bool { PrivacyPane.current() == .protectionOverride }
>>>>>>> origin/main

    private var lastBounds: CGRect?
    private var stableTicks = 0
    private var missingTicks = 0
    private var waitedTicks = 0
    private var shown = false

    /// Starts following System Settings. The panel appears once the Settings window is on screen and has stopped moving,
    /// so it never flashes in the wrong place while the window is still opening.
    func show() {
        AccessibilityWatcher.shared.start()
<<<<<<< HEAD
=======
        panel?.orderOut(nil)
        panel = nil
        size = isCard ? NSSize(width: 330, height: 520) : NSSize(width: 400, height: 92)
>>>>>>> origin/main
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
<<<<<<< HEAD
            p.contentView = NSHostingView(rootView: DragInView(
                onClose: { [weak self] in self?.hide(returnToApp: true) },
                onOpenSettings: { AccessibilityAccess.openSettings() }))
=======
            let close: () -> Void = { [weak self] in self?.hide(returnToApp: true) }
            let open: () -> Void = { AccessibilityAccess.openSettings() }
            p.contentView = isCard
                ? NSHostingView(rootView: GuideCardView(onClose: close, onOpenSettings: open))
                : NSHostingView(rootView: DragInView(onClose: close, onOpenSettings: open))
>>>>>>> origin/main
            panel = p
        }
        shown = false
        lastBounds = nil
        stableTicks = 0; missingTicks = 0; waitedTicks = 0
        panel?.orderOut(nil)
        follow?.invalidate()
        follow = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func hide(returnToApp: Bool = false) {
        follow?.invalidate()
        follow = nil
        shown = false
        panel?.orderOut(nil)
        if returnToApp { NSApp.activate(ignoringOtherApps: true) }
    }

    private func tick() {
        let bounds = Self.systemSettingsBounds()
        if !shown {
            waitedTicks += 1
            if let bounds, bounds == lastBounds { stableTicks += 1 } else { stableTicks = 0 }
            lastBounds = bounds
            // Settings is open and still for half a second, or we've waited six seconds and use the screen's bottom edge.
            if stableTicks >= 2 || waitedTicks >= 24 { reveal() }
        } else {
            if bounds == nil { missingTicks += 1 } else { missingTicks = 0 }
            if missingTicks >= 8 { hide(); return }   // Settings was closed
            place()
        }
    }

    private func reveal() {
        shown = true
        place()
        guard let panel else { return }
        if AppSettings.shared.animationsEnabled, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.2; panel.animator().alphaValue = 1 }
        } else {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        }
    }

    /// Sits just below the System Settings window, or inside its bottom edge when the screen has no room below it.
    /// With no Settings window it rests at the bottom of the screen.
    private func place() {
        guard let panel, let primary = NSScreen.screens.first else { return }
        var origin = NSPoint(x: primary.frame.midX - size.width / 2, y: primary.visibleFrame.minY + 40)
        if let bounds = Self.systemSettingsBounds() {
            // Window bounds use a top-left origin; AppKit uses bottom-left.
            let bottom = primary.frame.height - (bounds.origin.y + bounds.height)
            let probe = NSPoint(x: bounds.midX, y: bottom)
            let screen = NSScreen.screens.first(where: { $0.frame.contains(probe) }) ?? primary
<<<<<<< HEAD
            let below = bottom - size.height - 10
            let y = below >= screen.visibleFrame.minY ? below : bottom + 14
            origin = NSPoint(x: bounds.midX - size.width / 2, y: y)
=======
            if isCard {
                // Beside the Settings window: on its right, else on its left, else tucked over its right edge.
                let top = primary.frame.height - bounds.origin.y
                let y = min(max(top - size.height, screen.visibleFrame.minY + 10), screen.visibleFrame.maxY - size.height - 10)
                let right = bounds.maxX + 12
                let left = bounds.minX - size.width - 12
                let x: CGFloat
                if right + size.width <= screen.visibleFrame.maxX { x = right }
                else if left >= screen.visibleFrame.minX { x = left }
                else { x = screen.visibleFrame.maxX - size.width - 8 }
                origin = NSPoint(x: x, y: y)
            } else {
                let below = bottom - size.height - 10
                let y = below >= screen.visibleFrame.minY ? below : bottom + 14
                origin = NSPoint(x: bounds.midX - size.width / 2, y: y)
            }
        } else if isCard {
            origin = NSPoint(x: primary.visibleFrame.maxX - size.width - 24, y: primary.visibleFrame.midY - size.height / 2)
>>>>>>> origin/main
        }
        panel.setFrameOrigin(origin)
    }

    private static func systemSettingsBounds() -> CGRect? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        for window in list {
            guard (window[kCGWindowOwnerName as String] as? String) == "System Settings",
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let dict = window[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict) else { continue }
            if rect.width > 300 { return rect }
        }
        return nil
    }
}

private struct DragInView: View {
    var onClose: () -> Void
    var onOpenSettings: () -> Void
    @ObservedObject private var watcher = AccessibilityWatcher.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        HStack(spacing: 14) {
            if watcher.isOn {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 40)).foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(PrivacyPane.current().shortName) is on").font(.headline)
                    Text("You're all set. This closes by itself.").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 56, height: 56)
                    .shadow(radius: 4, y: 2)
                    .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
                    .help("Drag me into the \(PrivacyPane.current().name) list")
                    .accessibilityLabel("SwiftNote app icon. Drag it into the \(PrivacyPane.current().name) list in System Settings.")
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up").offset(y: bounce ? -4 : 2)
<<<<<<< HEAD
                        Text(PrivacyPane.current() == .protectionOverride ? "Drag SwiftNote into Choose Apps" : "Drag SwiftNote up into the list").font(.headline)
=======
                        Text("Drag SwiftNote up into the list").font(.headline)
>>>>>>> origin/main
                    }
                    Text("Then switch it on. If SwiftNote is already listed, just switch it on.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if !watcher.isOn {
                Button(action: onOpenSettings) { Image(systemName: "gearshape.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                    .help("Bring System Settings back")
                    .accessibilityLabel("Open \(PrivacyPane.current().name) settings again")
            }
            Button(action: onClose) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.plain)
                .help("Close")
                .accessibilityLabel("Close")
        }
        .padding(14)
        .frame(width: 400, height: 92)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(settings.accentColor.opacity(0.5), lineWidth: 1))
        .onAppear {
            guard settings.animationsEnabled && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { bounce = true }
        }
        .onChange(of: watcher.isOn) { _, on in
            guard on else { return }
            Task {
<<<<<<< HEAD
                try? await Task.sleep(nanoseconds: 1_800_000_000)
=======
                try? await Task.sleep(for: .milliseconds(1800))
>>>>>>> origin/main
                onClose()   // also brings SwiftNote forward, so the setup page shows its tick
            }
        }
    }
}

<<<<<<< HEAD
=======
/// The macOS 27.3 version of the helper: the steps and the icon to drag, in a card that stays beside System Settings.
private struct GuideCardView: View {
    var onClose: () -> Void
    var onOpenSettings: () -> Void
    @ObservedObject private var watcher = AccessibilityWatcher.shared
    @ObservedObject private var settings = AppSettings.shared

    private let steps = [
        "In System Settings, click + below the list of apps and authenticate if asked.",
        "Drag the icon below into the dialog that opens, then click Add.",
        "When asked what it's allowed to control, choose Override System Protections and confirm.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text("Allow SwiftNote").font(.title2.bold())
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain).help("Close").accessibilityLabel("Close")
            }
            Text("macOS needs you to allow it in Privacy & Security › System & App Protection Override yourself.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, text in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1)").font(.headline).foregroundStyle(settings.accentColor).frame(width: 14)
                        Text(text).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            dropBox
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if watcher.isOn {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("All set").font(.headline)
                } else {
                    ProgressView().controlSize(.small)
                    Text("Waiting for permission…").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button("Open System Settings…", action: onOpenSettings).controlSize(.regular)
            }
            if !watcher.isOn {
                // macOS 27.3 doesn't tell apps when this is granted, so SwiftNote can't always notice by itself.
                Button("I've turned it on") { watcher.confirmByHand(true) }
                    .buttonStyle(.link)
                    .help("Use this if the card keeps waiting after you finished the steps")
            }
        }
        .padding(18)
        .frame(width: 330, height: 520)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
        .onChange(of: watcher.isOn) { _, on in
            guard on else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(1800))
                onClose()
            }
        }
    }

    private var dropBox: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 64, height: 64)
                .shadow(radius: 4, y: 2)
                .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
                .help("Drag me into the dialog")
                .accessibilityLabel("SwiftNote app icon. Drag it into the dialog that System Settings opens.")
            Text("SwiftNote").font(.headline)
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
                .buttonStyle(.link)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
    }
}

>>>>>>> origin/main
// MARK: - Capture selected text from any app
extension NoteManager {
    /// Adds a line to the end of the quick note.
    func appendLine(_ text: String) {
        let line = text.trimmed()
        guard !line.isEmpty else { return }
        noteText = noteText.trimmed().isEmpty ? line : noteText + "\n" + line
        writeNow()
    }
}

/// Presses ⌘C in the app you're using, then moves what was copied into the quick note and puts your clipboard back.
/// Posting key presses to other apps is what needs the Accessibility permission.
@MainActor
enum SelectionCapture {
    static func run() {
        guard AccessibilityWatcher.shared.isOn || AccessibilityAccess.isTrusted else {
            ToastCenter.shared.show("Turn on \(PrivacyPane.current().name) for SwiftNote to capture selected text")
            AccessibilityAccess.guideUser()
            return
        }
        let board = NSPasteboard.general
        let saved = snapshot(of: board)
        let before = board.changeCount
        sendCopy()
        Task { @MainActor in
            // Apps take a moment to answer ⌘C. Wait up to about 0.6 s for the clipboard to change.
            for _ in 0..<10 {
<<<<<<< HEAD
                try? await Task.sleep(nanoseconds: 60_000_000)
=======
                try? await Task.sleep(for: .milliseconds(60))
>>>>>>> origin/main
                if board.changeCount != before { break }
            }
            let copied = board.changeCount != before ? board.string(forType: .string) : nil
            restore(saved, to: board)
            guard let text = copied?.trimmed(), !text.isEmpty else {
                ToastCenter.shared.show("Nothing selected to capture")
                return
            }
            NoteManager.shared.appendLine(text)
            ToastCenter.shared.show("Added to your quick note")
        }
    }

    private static func sendCopy() {
        let source = CGEventSource(stateID: .hidSystemState)
        let key = CGKeyCode(kVK_ANSI_C)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private static func snapshot(of board: NSPasteboard) -> [NSPasteboardItem] {
        (board.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
    }

    private static func restore(_ items: [NSPasteboardItem], to board: NSPasteboard) {
        board.clearContents()
        if !items.isEmpty { board.writeObjects(items) }
    }
}

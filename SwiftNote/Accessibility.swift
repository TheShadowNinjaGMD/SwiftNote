//
//  Accessibility.swift
//  SwiftNote — the Accessibility permission, the helper that lets people drag SwiftNote into the System Settings
//  list, and the one feature that needs it: copying the selected text from any app into the quick note.
//

import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Permission
enum AccessibilityAccess {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt, which also adds SwiftNote to the Accessibility list.
    @discardableResult
    static func prompt() -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    static func openSettings() { NSWorkspace.shared.open(settingsURL) }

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
    private var timer: Timer?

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
    private let size = NSSize(width: 400, height: 92)

    func show() {
        AccessibilityWatcher.shared.start()
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = NSHostingView(rootView: DragInView(onClose: { [weak self] in self?.hide() }))
            panel = p
        }
        place()
        panel?.orderFrontRegardless()
        follow?.invalidate()
        follow = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.place() }
        }
    }

    func hide() {
        follow?.invalidate()
        follow = nil
        panel?.orderOut(nil)
    }

    /// Centres the panel just below the System Settings window, or at the bottom of the screen if that isn't open.
    private func place() {
        guard let panel, let screen = NSScreen.screens.first else { return }
        let primaryHeight = screen.frame.height
        var origin = NSPoint(x: screen.frame.midX - size.width / 2, y: screen.visibleFrame.minY + 40)
        if let bounds = Self.systemSettingsBounds() {
            // Window bounds use a top-left origin; AppKit uses bottom-left.
            let bottom = primaryHeight - (bounds.origin.y + bounds.height)
            let x = bounds.midX - size.width / 2
            let y = bottom - size.height - 10
            origin = NSPoint(x: x, y: max(y, 20))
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
    @ObservedObject private var watcher = AccessibilityWatcher.shared
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        HStack(spacing: 14) {
            if watcher.trusted {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 40)).foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accessibility is on").font(.headline)
                    Text("You're all set. This closes by itself.").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 56, height: 56)
                    .shadow(radius: 4, y: 2)
                    .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
                    .help("Drag me into the Accessibility list")
                    .accessibilityLabel("SwiftNote app icon. Drag it into the Accessibility list in System Settings.")
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up").offset(y: bounce ? -4 : 2)
                        Text("Drag SwiftNote up into the list").font(.headline)
                    }
                    Text("Then switch it on. If SwiftNote is already listed, just switch it on.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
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
        .onChange(of: watcher.trusted) { _, trusted in
            guard trusted else { return }
            Task {
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                onClose()
            }
        }
    }
}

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
        guard AccessibilityAccess.isTrusted else {
            ToastCenter.shared.show("Turn on Accessibility for SwiftNote to capture selected text")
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
                try? await Task.sleep(nanoseconds: 60_000_000)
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

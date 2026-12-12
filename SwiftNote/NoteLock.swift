//
//  NoteLock.swift
//  SwiftNote — hide a note until you use Touch ID or your Mac password.
//  This is a gate in the app, not encryption: the note is still stored as plain text on your Mac.
//  Locked notes are left out of Spotlight, folder sync, Markdown export, links and Shortcuts.
//

import Foundation
import AppKit
import LocalAuthentication
import SwiftUI

@MainActor
final class NoteLock: ObservableObject {
    static let shared = NoteLock()

    /// One unlock covers every locked note until this time, so you don't authenticate for each one.
    @Published private(set) var unlockedUntil: Date?
    private var timer: Timer?

    private init() {
        // Lock again when the screen locks.
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.relock() }
        }
    }

    var isUnlocked: Bool { (unlockedUntil ?? .distantPast) > Date() }

    /// True when the note's text must stay hidden right now.
    func isHidden(_ note: StickyNote) -> Bool { note.locked && !isUnlocked }

    @discardableResult
    func unlock(reason: String = "Show your locked notes") async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            ToastCenter.shared.show("Set a password or Touch ID in System Settings to use locked notes")
            return false
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            if ok { startWindow() }
            return ok
        } catch {
            return false   // cancelled or failed: the note stays locked
        }
    }

    func relock() {
        timer?.invalidate(); timer = nil
        unlockedUntil = nil
    }

    private func startWindow() {
        let seconds = Double(max(1, AppSettings.shared.lockMinutes)) * 60
        unlockedUntil = Date().addingTimeInterval(seconds)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.relock() }
        }
    }
}

@MainActor
extension NoteManager {
    /// Locks a note, or (after authenticating) removes its lock.
    func toggleLock(_ id: UUID) async {
        guard let current = note(id) else { return }
        if current.locked {
            guard await NoteLock.shared.unlock(reason: "Remove the lock from this note") else { return }
            if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].isLocked = nil }
        } else {
            if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].isLocked = true }
            NoteLock.shared.relock()
            ToastCenter.shared.show("Locked. It stays hidden until you use Touch ID or your password")
        }
        writeNow()
    }

    /// The notes that may leave the app as plain files or search results.
    var shareableNotes: [StickyNote] { notes.filter { !$0.locked } }
}

/// What a locked note shows instead of its text.
struct LockedNoteView: View {
    var compact = false
    @ObservedObject private var lock = NoteLock.shared

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill").foregroundStyle(.secondary)
            Text("Locked").foregroundStyle(.secondary)
            Spacer()
            Button("Unlock") { Task { await lock.unlock() } }
                .controlSize(compact ? .small : .regular)
                .accessibilityLabel("Unlock this note with Touch ID or your password")
        }
        .padding(compact ? 6 : 12)
        .frame(maxWidth: .infinity, minHeight: compact ? 0 : 80)
        .accessibilityElement(children: .contain)
    }
}

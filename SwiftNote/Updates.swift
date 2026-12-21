//
//  Updates.swift
//  SwiftNote — Sparkle auto-updates, project links and the GitHub mark.
//

import SwiftUI
import AppKit
@preconcurrency import UserNotifications
#if canImport(Sparkle)
import Sparkle
#endif

// MARK: - Links
enum AppLinks {
    static let repoURL = URL(string: "https://github.com/TheShadowNinjaGMD/SwiftNote")!
    static let releasesURL = URL(string: "https://github.com/TheShadowNinjaGMD/SwiftNote/releases/latest")!
    static let issuesURL = URL(string: "https://github.com/TheShadowNinjaGMD/SwiftNote/issues")!
    static let siteURL = URL(string: "https://swiftnote.base44.app")!

    static func openRepo() { NSWorkspace.shared.open(repoURL) }
}

// MARK: - Update manager (Sparkle when available, GitHub releases page otherwise)
@MainActor
final class UpdateManager: ObservableObject {
    static let shared = UpdateManager()

    @Published private(set) var canCheck = true
    @Published private(set) var isConfigured = false
    /// Set when a scheduled check found a newer version. Shown in the menu, in Settings and as a notification.
    @Published private(set) var availableVersion: String?

    private let notifier = UpdateNotifier()
    private nonisolated static let noticeID = "swiftnote.update"

    /// A scheduled check found an update. Sparkle won't pop a window over whatever you're doing, so remind gently instead.
    func noteUpdateFound(_ version: String, windowShown: Bool) {
        availableVersion = version
        NSApp.dockTile.badgeLabel = "1"
        guard !windowShown else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = notifier
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "SwiftNote \(version) is available"
            content.body = "Click to see what's new and install it."
            center.add(UNNotificationRequest(identifier: Self.noticeID, content: content, trigger: nil))
        }
    }

    func clearUpdateNotice() {
        availableVersion = nil
        NSApp.dockTile.badgeLabel = nil
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.noticeID])
    }

    var versionString: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    #if canImport(Sparkle)
    private let controller: SPUStandardUpdaterController
    private let reminders = UpdateReminders()

    private init() {
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: reminders)
        let key = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        isConfigured = !key.isEmpty && !key.hasPrefix("REPLACE")
        if isConfigured {
            controller.startUpdater()
            controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        }
    }

    var automaticChecks: Bool {
        get { isConfigured ? controller.updater.automaticallyChecksForUpdates : false }
        set { objectWillChange.send(); if isConfigured { controller.updater.automaticallyChecksForUpdates = newValue } }
    }

    func checkForUpdates() {
        if isConfigured {
            NSApp.activate(ignoringOtherApps: true)
            controller.checkForUpdates(nil)
        } else {
            NSWorkspace.shared.open(AppLinks.releasesURL)
        }
    }
    #else
    private init() {}
    var automaticChecks: Bool { get { false } set { objectWillChange.send() } }
    func checkForUpdates() { NSWorkspace.shared.open(AppLinks.releasesURL) }
    #endif

    /// Called once at launch so Sparkle starts its schedule.
    func start() { _ = canCheck }
}

// MARK: - Gentle reminders
/// Clicking the notification opens the normal update window.
final class UpdateNotifier: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run { UpdateManager.shared.checkForUpdates() }
    }
}

#if canImport(Sparkle)
/// SwiftNote lives in the menu bar, so Sparkle's own window could appear unseen. This follows Sparkle's
/// "gentle reminders" guidance: show the window at once only when you're already using the app,
/// otherwise add a notification, a Dock badge and a menu item until you look at it.
@MainActor
final class UpdateReminders: NSObject, @preconcurrency SPUStandardUserDriverDelegate {
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if handleShowingUpdate { NSApp.activate(ignoringOtherApps: true) }
        if !state.userInitiated {
            UpdateManager.shared.noteUpdateFound(update.displayVersionString, windowShown: handleShowingUpdate)
        }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        UpdateManager.shared.clearUpdateNotice()
    }

    func standardUserDriverWillFinishUpdateSession() {
        UpdateManager.shared.clearUpdateNotice()
    }
}
#endif

// MARK: - GitHub mark
struct GitHubMark: View {
    var size: CGFloat = 16
    var body: some View {
        Image("GitHubMark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct GitHubButton: View {
    var title = "View on GitHub"
    var body: some View {
        Button { AppLinks.openRepo() } label: {
            HStack(spacing: 6) { GitHubMark(size: 14); Text(title) }
        }
        .help("Open the SwiftNote repository on GitHub")
    }
}

// MARK: - About & updates card (used in quick settings and Advanced Settings)
struct AboutUpdatesCard: View {
    @ObservedObject private var updates = UpdateManager.shared
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text("SwiftNote").font(.headline)
                    Text(updates.versionString).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            if let version = updates.availableVersion {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(.green)
                    Text("SwiftNote \(version) is available").font(.callout.weight(.medium))
                    Spacer()
                    Button("View update") { updates.checkForUpdates() }
                        .buttonStyle(SoftButtonStyle(tint: .green))
                }
            }
            if updates.isConfigured {
                Toggle("Check for updates automatically", isOn: Binding(
                    get: { updates.automaticChecks }, set: { updates.automaticChecks = $0 }))
            } else {
                Text("Automatic updates need a Sparkle key. Run setup-sparkle.sh once (see the README). Until then, the button below opens the releases page.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button { updates.checkForUpdates() } label: { Label("Check for Updates…", systemImage: "arrow.triangle.2.circlepath") }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                    .disabled(!updates.canCheck)
                Button { AppLinks.openRepo() } label: {
                    HStack(spacing: 6) { GitHubMark(size: 13); Text("View on GitHub") }
                }
                .buttonStyle(SoftButtonStyle(tint: .primary))
                Button { NSWorkspace.shared.open(AppLinks.siteURL) } label: { Label("Website", systemImage: "globe") }
                    .buttonStyle(SoftButtonStyle(tint: .primary))
            }
        }
    }
}

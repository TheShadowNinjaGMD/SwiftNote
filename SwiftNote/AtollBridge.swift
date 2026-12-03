import Combine
import Foundation
#if canImport(AtollExtensionKit)
import AtollExtensionKit
#endif

//
//  SwiftNote — shows a "Dictating" live activity in Atoll (the notch / Dynamic Island app for Mac).
//
//  Apple's ActivityKit doesn't run natively on the Mac, so SwiftNote talks to Atoll through its AtollExtensionKit.
//  To switch it on: in Xcode choose File ▸ Add Package Dependencies…, paste
//      https://github.com/ebullioscopic/AtollExtensionKit
//  and add the AtollExtensionKit library to the SwiftNote target. Then, in Atoll ▸ Settings ▸ Extensions, allow SwiftNote.
//  Until the package is added this file compiles to a harmless no-op.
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

    private var bag = Set<AnyCancellable>()
    private let activityID = "swiftnote.dictation"

    /// Call once at launch. Follows the dictation state and mirrors it to Atoll.
    func start() {
        guard Self.isCompiledIn else { return }
        DictationManager.shared.$isRecording
            .removeDuplicates()
            .sink { [weak self] recording in
                guard let self, AppSettings.shared.atollEnabled else { return }
                recording ? self.present() : self.dismiss()
            }
            .store(in: &bag)
    }

    #if canImport(AtollExtensionKit)
    private func present() {
        Task { @MainActor in
            do {
                guard try await AtollClient.shared.requestAuthorization() else {
                    status = "needs approval in Atoll ▸ Settings ▸ Extensions"
                    return
                }
                let engine = AppSettings.shared.dictationEngine.shortTitle
                let activity = AtollLiveActivityDescriptor(
                    id: activityID,
                    bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.anaypatro.SwiftNote",
                    priority: .normal,
                    title: "Dictating",
                    subtitle: "SwiftNote · \(engine)",
                    leadingIcon: .symbol(name: "mic.fill", color: .red),
                    trailingContent: .none,
                    centerTextStyle: .inheritUser,
                    accentColor: .red,
                    allowsMusicCoexistence: true,
                    sneakPeekConfig: .standard(duration: 2.0),
                    sneakPeekTitle: "Listening",
                    sneakPeekSubtitle: "Speak to add to your note"
                )
                try await AtollClient.shared.presentLiveActivity(activity)
                status = "connected"
            } catch {
                status = "couldn't reach Atoll (is it running?)"
            }
        }
    }

    private func dismiss() {
        Task { @MainActor in
            try? await AtollClient.shared.dismissLiveActivity(activityID: activityID)
        }
    }
    #else
    private func present() {}
    private func dismiss() {}
    #endif
}

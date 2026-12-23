// swift-tools-version: 5.9
//
// This package is only here to run the logic tests (`swift test`, or ⌘U after opening Package.swift in Xcode).
// It compiles the pure-logic files of the app, the ones that need nothing but Foundation. The app itself is
// built from SwiftNote.xcodeproj.
//
import PackageDescription

let package = Package(
    name: "SwiftNoteCore",
    platforms: [.macOS("14.0")],
    targets: [
        .target(
            name: "SwiftNoteCore",
            path: "SwiftNote",
            exclude: ["Assets.xcassets", "Info.plist", "SwiftNote.entitlements", "Web"],
            sources: [
                "StringExtras.swift",
                "NoteLinks.swift",
                "Templates.swift",
                "VersionPolicy.swift",
                "NoteInsights.swift",
                "MarkdownCore.swift",
                "MarkdownBlocks.swift",
                "MarkdownHTML.swift",
                "EmojiData.swift",
                "FolderSyncPlanner.swift",
                "DailyBriefCore.swift",
                "SharedSnapshot.swift",
                "OnboardingCore.swift",
                "DateSniffer.swift",
            ]
        ),
        .testTarget(
            name: "SwiftNoteCoreTests",
            dependencies: ["SwiftNoteCore"],
            path: "Tests/SwiftNoteCoreTests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)

//
//  BrowserClip.swift
//  SwiftNote — adds the page you're looking at (title and link) to your quick note as a Markdown link.
//  Works with Safari, Chrome, Brave, Edge and Arc. macOS asks once for permission to control the browser.
//

import AppKit

struct BrowserPage: Equatable {
    let title: String
    let url: String

    /// `[Title](https://…)`, with brackets in the title made safe.
    var markdownLink: String {
        let safe = title.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
            .replacingOccurrences(of: "\n", with: " ").trimmed()
        return "[\(safe.isEmpty ? url : safe)](\(url))"
    }
}

@MainActor
enum BrowserClip {
    private struct Browser { let bundleID: String; let name: String; let titleExpr: String }

    private static let browsers: [Browser] = [
        Browser(bundleID: "com.apple.Safari", name: "Safari", titleExpr: "name of current tab of front window"),
        Browser(bundleID: "com.google.Chrome", name: "Google Chrome", titleExpr: "title of active tab of front window"),
        Browser(bundleID: "com.brave.Browser", name: "Brave Browser", titleExpr: "title of active tab of front window"),
        Browser(bundleID: "com.microsoft.edgemac", name: "Microsoft Edge", titleExpr: "title of active tab of front window"),
        Browser(bundleID: "company.thebrowser.Browser", name: "Arc", titleExpr: "title of active tab of front window")
    ]

    static func run() {
        guard let page = frontPage() else {
            ToastCenter.shared.show("Open a page in Safari, Chrome, Brave, Edge or Arc first")
            return
        }
        NoteManager.shared.appendLine(page.markdownLink)
        ToastCenter.shared.show("Added link to your quick note")
    }

    /// The page in the browser that is running, preferring the one that was in front.
    static func frontPage() -> BrowserPage? {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier })
        let frontID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let candidates = browsers.filter { running.contains($0.bundleID) }
            .sorted { ($0.bundleID == frontID ? 0 : 1) < ($1.bundleID == frontID ? 0 : 1) }
        for browser in candidates {
            if let page = read(browser) { return page }
        }
        return nil
    }

    private static func read(_ browser: Browser) -> BrowserPage? {
        let urlExpr = browser.bundleID == "com.apple.Safari" ? "URL of current tab of front window" : "URL of active tab of front window"
        let source = """
        tell application id "\(browser.bundleID)"
            if (count of windows) is 0 then return ""
            return (\(urlExpr)) & linefeed & (\(browser.titleExpr))
        end tell
        """
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let result = script.executeAndReturnError(&error)
        if let error, (error[NSAppleScript.errorNumber] as? Int) == -1743 {
            ToastCenter.shared.show("Allow SwiftNote to control \(browser.name) in System Settings ▸ Privacy & Security ▸ Automation")
            return nil
        }
        guard let text = result.stringValue, !text.isEmpty else { return nil }
        let parts = text.components(separatedBy: "\n")
        guard let url = parts.first, url.hasPrefix("http") else { return nil }
        return BrowserPage(title: parts.dropFirst().joined(separator: " "), url: url)
    }
}

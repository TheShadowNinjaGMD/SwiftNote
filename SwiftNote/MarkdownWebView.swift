//
//  MarkdownWebView.swift
//  SwiftNote — the rendered view of a note, drawn like GitHub draws Markdown: real tables, KaTeX math,
//  Mermaid diagrams, alerts, inline HTML and SF Symbols. A WKWebView shows it, but it can't reach the
//  network: the page loads only files from the app bundle through the `swiftnote-web` scheme, note
//  attachments through `swiftnote-attachment`, and a Content-Security-Policy blocks everything else.
//

import SwiftUI
import AppKit
import WebKit

struct MarkdownPreviewView: View {
    @Binding var text: String
    /// Sticky notes are always light, so their page must be too, whatever the Mac's appearance is.
    var forceLight = false

    var body: some View {
        MarkdownWebView(html: MarkdownHTML.body(MarkdownBlocks.parse(text)), forceLight: forceLight) { offset in
            guard let change = MarkdownEdit.toggleTask(in: text, at: offset) else { return }
            text = (text as NSString).replacingCharacters(in: change.range, with: change.replacement)
        }
    }
}

struct MarkdownWebView: NSViewRepresentable {
    let html: String
    var forceLight = false
    let onToggleTask: (Int) -> Void

    private static let page = """
    <!doctype html><html><head><meta charset="utf-8">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src swiftnote-web: 'unsafe-inline' 'unsafe-eval'; style-src swiftnote-web: 'unsafe-inline'; img-src swiftnote-web: swiftnote-attachment: data:; font-src swiftnote-web:; connect-src 'none'">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="stylesheet" href="swiftnote-web://app/katex.min.css">
    <link rel="stylesheet" href="swiftnote-web://app/github.css">
    <script src="swiftnote-web://app/katex.min.js"></script>
    <script src="swiftnote-web://app/app.js"></script>
    </head><body></body></html>
    """

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let handler = MarkdownSchemeHandler()
        config.setURLSchemeHandler(handler, forURLScheme: MarkdownSchemeHandler.webScheme)
        config.setURLSchemeHandler(handler, forURLScheme: AttachmentRefs.scheme)
        config.userContentController.add(context.coordinator, name: "app")
        let view = WKWebView(frame: .zero, configuration: config)
        view.setValue(false, forKey: "drawsBackground")
        view.navigationDelegate = context.coordinator
        context.coordinator.webView = view
        view.loadHTMLString(Self.page, baseURL: URL(string: "swiftnote-web://app/"))
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        view.appearance = forceLight ? NSAppearance(named: .aqua) : nil
        context.coordinator.onToggleTask = onToggleTask
        context.coordinator.show(html)
    }

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "app")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        weak var webView: WKWebView?
        var onToggleTask: (Int) -> Void = { _ in }
        private var ready = false
        private var pending: String?
        private var shown: String?

        func show(_ html: String) {
            guard ready else { pending = html; return }
            guard html != shown, let webView else { return }
            shown = html
            // A JSON array is a safe way to hand any string to JavaScript.
            guard let data = try? JSONSerialization.data(withJSONObject: [html]),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView.evaluateJavaScript("setBody(\(json)[0])", completionHandler: nil)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            switch type {
            case "ready":
                ready = true
                if let pending { self.pending = nil; show(pending) }
            case "toggle":
                if let offset = body["offset"] as? Int { onToggleTask(offset) }
            case "copy":
                guard let text = body["text"] as? String else { return }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                ToastCenter.shared.show("Copied the code")
            case "open":
                if let raw = body["url"] as? String { open(raw) }
            default:
                break
            }
        }

        private func open(_ raw: String) {
            guard MarkdownHTML.allowedLink(raw), let url = URL(string: raw) else { return }
            if raw.hasPrefix(AttachmentRefs.prefix) {
                let name = String(raw.dropFirst(AttachmentRefs.prefix.count)).removingPercentEncoding ?? ""
                if !name.isEmpty, !name.contains("/") { NSWorkspace.shared.open(AttachmentStore.url(forStored: name)) }
                return
            }
            NSWorkspace.shared.open(url)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            // Only the page's own first load may navigate. Links are opened by `open(_:)`.
            navigationAction.navigationType == .other ? .allow : .cancel
        }
    }
}

/// Serves the bundled `Web` folder, SF Symbols as PNG masks and note attachments to the page.
final class MarkdownSchemeHandler: NSObject, WKURLSchemeHandler {
    static let webScheme = "swiftnote-web"
    private var symbolCache: [String: Data] = [:]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let (data, mime) = resource(for: url) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let headers = ["Content-Type": mime, "Content-Length": "\(data.count)", "Access-Control-Allow-Origin": "*", "Cache-Control": "max-age=3600"]
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers) else {
            task.didFailWithError(URLError(.badServerResponse))
            return
        }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func resource(for url: URL) -> (Data, String)? {
        if url.scheme == AttachmentRefs.scheme {
            let raw = url.absoluteString.dropFirst(AttachmentRefs.prefix.count)
            let name = String(raw.split(separator: "?").first ?? "").removingPercentEncoding ?? ""
            guard !name.isEmpty, !name.contains("/"), !name.hasPrefix("."),
                  let data = try? Data(contentsOf: AttachmentStore.url(forStored: name)) else { return nil }
            return (data, Self.mime(for: name))
        }
        let path = url.path
        if path.hasPrefix("/symbol/") {
            let name = String(path.dropFirst("/symbol/".count)).replacingOccurrences(of: ".png", with: "")
            guard let png = symbolPNG(name) else { return nil }
            return (png, "image/png")
        }
        let relative = String(path.dropFirst())
        guard !relative.isEmpty, !relative.contains(".."),
              let root = Bundle.main.resourceURL?.appendingPathComponent("Web") else { return nil }
        let file = root.appendingPathComponent(relative)
        guard let data = try? Data(contentsOf: file) else { return nil }
        return (data, Self.mime(for: relative))
    }

    private func symbolPNG(_ name: String) -> Data? {
        if let cached = symbolCache[name] { return cached }
        let config = NSImage.SymbolConfiguration(pointSize: 96, weight: .regular)
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config),
              let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
        symbolCache[name] = png
        return png
    }

    private static func mime(for name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "js": return "text/javascript"
        case "css": return "text/css"
        case "woff2": return "font/woff2"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "heic": return "image/heic"
        case "svg": return "image/svg+xml"
        default: return "application/octet-stream"
        }
    }
}

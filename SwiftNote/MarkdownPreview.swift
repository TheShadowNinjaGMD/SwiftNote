//
//  MarkdownPreview.swift
//  SwiftNote — the rendered view of a note: headings, lists, clickable checkboxes, quotes, code blocks,
//  tables, rules and images. The Markdown itself is parsed by `MarkdownBlocks` (pure, tested).
//

import SwiftUI
import AppKit

struct MarkdownPreviewView: View {
    @Binding var text: String
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        let blocks = MarkdownBlocks.parse(text)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                row(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func row(_ block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let content):
            inline(content).font(headingFont(level)).padding(.top, level <= 2 ? 6 : 3)
        case .paragraph(let content):
            inline(content)
        case .bullet(let indent, let content):
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(Color.primary.opacity(0.6)).frame(width: 5, height: 5).padding(.top, 7)
                inline(content)
            }
            .padding(.leading, CGFloat(indent) * 16)
        case .numbered(let indent, let number, let content):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(number + ".").monospacedDigit().foregroundStyle(.secondary)
                inline(content)
            }
            .padding(.leading, CGFloat(indent) * 16)
        case .task(let indent, let checked, let content, let offset):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button { toggle(at: offset) } label: {
                    Image(systemName: checked ? "checkmark.square.fill" : "square")
                        .foregroundStyle(checked ? settings.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(content.isEmpty ? "Task" : content)
                .accessibilityValue(checked ? "Done" : "Not done")
                inline(content)
                    .strikethrough(checked)
                    .foregroundStyle(checked ? Color.secondary : Color.primary)
            }
            .padding(.leading, CGFloat(indent) * 16)
        case .quote(let content):
            HStack(spacing: 8) {
                Rectangle().fill(settings.accentColor).frame(width: 3)
                inline(content).foregroundStyle(.secondary)
            }
        case .code(_, let content):
            ScrollView(.horizontal) {
                Text(content.isEmpty ? " " : content)
                    .font(.system(.callout, design: .monospaced))
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
        case .rule:
            Divider().padding(.vertical, 4)
        case .table(let header, let rows):
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow {
                        ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                            inline(cell).fontWeight(.semibold)
                        }
                    }
                    Divider()
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, cells in
                        GridRow {
                            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                                inline(cell)
                            }
                        }
                    }
                }
                .padding(10)
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
        case .image(let alt, let source):
            PreviewImage(alt: alt, source: source)
        case .blank:
            Spacer().frame(height: 4)
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .system(size: 20, weight: .bold)
        case 2: return .system(size: 17, weight: .bold)
        case 3: return .system(size: 15, weight: .semibold)
        default: return .system(size: 14, weight: .semibold)
        }
    }

    private func toggle(at offset: Int) {
        guard let change = MarkdownEdit.toggleTask(in: text, at: offset) else { return }
        text = (text as NSString).replacingCharacters(in: change.range, with: change.replacement)
    }

    private func parse(_ raw: String) -> AttributedString {
        (try? AttributedString(markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(raw)
    }

    /// Markdown inline styles plus <u>underline</u>.
    private func inline(_ raw: String) -> Text {
        // Built as one AttributedString, because joining Text values with + is deprecated on macOS 26.
        let parts = raw.components(separatedBy: "<u>")
        var result = parse(parts[0])
        for part in parts.dropFirst() {
            let pieces = part.components(separatedBy: "</u>")
            var underlined = parse(pieces[0])
            underlined[AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self] = .single
            result.append(underlined)
            if pieces.count > 1 { result.append(parse(pieces.dropFirst().joined(separator: "</u>"))) }
        }
        return Text(result)
    }
}

/// An image in a note. Attached and local pictures are shown; a picture on the web is only a link, because
/// SwiftNote makes no network requests on its own.
private struct PreviewImage: View {
    let alt: String
    let source: String

    private var label: String { alt.isEmpty ? "Image" : alt }

    private var webURL: URL? {
        guard source.hasPrefix("http://") || source.hasPrefix("https://") else { return nil }
        return URL(string: source)
    }

    private var localImage: NSImage? {
        if source.hasPrefix(AttachmentRefs.prefix) {
            let raw = String(source.dropFirst(AttachmentRefs.prefix.count))
            return NSImage(contentsOf: AttachmentStore.url(forStored: raw.removingPercentEncoding ?? raw))
        }
        if source.hasPrefix("file://"), let url = URL(string: source) { return NSImage(contentsOf: url) }
        if source.hasPrefix("/") || source.hasPrefix("~") {
            return NSImage(contentsOfFile: (source as NSString).expandingTildeInPath)
        }
        return nil
    }

    var body: some View {
        if let image = localImage {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 360, alignment: .leading)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel(label)
        } else if let url = webURL {
            Button { NSWorkspace.shared.open(url) } label: {
                Label(label, systemImage: "photo")
            }
            .buttonStyle(.link)
            .help("Open \(url.host ?? "the image") in your browser")
        } else {
            Label("\(label) (not found)", systemImage: "photo.badge.exclamationmark")
                .foregroundStyle(.secondary)
        }
    }
}

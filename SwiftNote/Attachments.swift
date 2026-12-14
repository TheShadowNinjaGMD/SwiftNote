//
//  Attachments.swift
//  SwiftNote — put images and files in a note. They are copied into
//  Application Support/SwiftNote/Attachments and the note links to the copy,
//  so moving or deleting the original doesn't break the note.
//

import Foundation
import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum AttachmentStore {
    static var folder: URL { AppPaths.appSupport.appendingPathComponent("Attachments", isDirectory: true) }

    static func url(forStored name: String) -> URL { folder.appendingPathComponent(name) }

    /// Copies a file in and returns the Markdown that links to it.
    static func add(_ source: URL) throws -> String {
        guard AppPaths.ensure(folder) else {
            throw CocoaError(.fileWriteNoPermission)
        }
        let original = source.lastPathComponent
        let stored = AttachmentRefs.storedName(original: original, unique: String(UUID().uuidString.prefix(6)).lowercased())
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        try FileManager.default.copyItem(at: source, to: url(forStored: stored))
        return AttachmentRefs.markdown(stored: stored, original: original)
    }

    static func open(_ stored: String) {
        let url = url(forStored: stored)
        guard FileManager.default.fileExists(atPath: url.path) else {
            Task { @MainActor in ToastCenter.shared.show("That attachment isn't on this Mac") }
            return
        }
        NSWorkspace.shared.open(url)
    }

    static func reveal(_ stored: String) {
        NSWorkspace.shared.activateFileViewerSelecting([url(forStored: stored)])
    }

    /// Copies the attachments a note uses into `folder/attachments` for Markdown export. Returns the note text with links rewritten.
    static func exportCopy(of text: String, into folder: URL) -> String {
        let names = AttachmentRefs.names(in: text)
        guard !names.isEmpty else { return text }
        let target = folder.appendingPathComponent("attachments", isDirectory: true)
        guard AppPaths.ensure(target) else { return text }
        for name in names {
            let from = url(forStored: name)
            let to = target.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: from.path), !FileManager.default.fileExists(atPath: to.path) {
                try? FileManager.default.copyItem(at: from, to: to)
            }
        }
        return AttachmentRefs.rewrite(text, toFolder: "attachments")
    }
}

/// The row of thumbnails under a note's editor.
struct AttachmentStrip: View {
    let text: String

    var body: some View {
        let names = AttachmentRefs.names(in: text)
        if !names.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(names, id: \.self) { name in
                        Button { AttachmentStore.open(name) } label: {
                            VStack(spacing: 3) {
                                thumbnail(name).frame(width: 54, height: 40).clipShape(RoundedRectangle(cornerRadius: 6))
                                Text(displayName(name)).font(.system(size: 9)).lineLimit(1).frame(width: 64)
                            }
                        }
                        .buttonStyle(.plain)
                        .help("Open \(displayName(name))")
                        .accessibilityLabel("Open attachment \(displayName(name))")
                        .contextMenu { Button("Show in Finder") { AttachmentStore.reveal(name) } }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func displayName(_ stored: String) -> String {
        // "a1b2c3-Report.pdf" shows as "Report.pdf"
        if let dash = stored.firstIndex(of: "-"), stored.distance(from: stored.startIndex, to: dash) == 6 {
            return String(stored[stored.index(after: dash)...])
        }
        return stored
    }

    @ViewBuilder
    private func thumbnail(_ name: String) -> some View {
        let url = AttachmentStore.url(forStored: name)
        if AttachmentRefs.isImage(name), let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFill()
        } else if FileManager.default.fileExists(atPath: url.path) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().scaledToFit()
        } else {
            ZStack { Color.primary.opacity(0.08); Image(systemName: "questionmark.square.dashed").foregroundStyle(.secondary) }
        }
    }
}

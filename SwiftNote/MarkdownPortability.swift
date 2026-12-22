//
//  MarkdownPortability.swift
//  SwiftNote — notes as plain .md files, so they open in Obsidian, iA Writer or any editor.
//  Export writes one file per note with YAML front matter. Import reads the same shape back,
//  and also plain Markdown files that have no front matter.
//

import Foundation
import UniformTypeIdentifiers

// MARK: - Notes <-> files
extension NoteManager {
    /// Writes one `.md` file per note into `folder`. Returns how many were written.
    @discardableResult
    func exportMarkdownFiles(to folder: URL) throws -> Int {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var taken = Set<String>()
        var count = 0
        for note in sortedNotes where !note.locked {   // locked notes stay out of plain-file exports
            let name = MarkdownNotes.uniqueName(MarkdownNotes.fileName(for: note.title), taken: taken)
            taken.insert(name)
            // Attachments are copied next to the files and the links point at them.
            let text = AttachmentStore.exportCopy(of: note.text, into: folder)
            let body = MarkdownNotes.render(title: note.title, text: text, tags: note.tags, isPinned: note.isPinned)
            try body.write(to: folder.appendingPathComponent(name + ".md"), atomically: true, encoding: .utf8)
            count += 1
        }
        return count
    }

    /// Adds each `.md` or `.txt` file (and the ones inside any folder) as a note. Returns how many were added.
    @discardableResult
    func importMarkdown(from urls: [URL]) -> Int {
        var files: [URL] = []
        for url in urls {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { continue }
            if isDirectory.boolValue {
                let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
                while let item = walker?.nextObject() as? URL { files.append(item) }
            } else {
                files.append(url)
            }
        }
        var added = 0
        for file in files where ["md", "markdown", "txt"].contains(file.pathExtension.lowercased()) {
            guard let contents = try? String(contentsOf: file, encoding: .utf8) else { continue }
            let parsed = MarkdownNotes.parse(fileName: file.lastPathComponent, contents: contents)
            let id = addNote(title: parsed.title, text: parsed.text)
            if let i = notes.firstIndex(where: { $0.id == id }) {
                notes[i].tags = parsed.tags.map { AppSettings.shared.tagsLowercase ? $0.lowercased() : $0 }
                notes[i].isPinned = parsed.isPinned
            }
            added += 1
        }
        if added > 0 { writeNow() }
        return added
    }
}

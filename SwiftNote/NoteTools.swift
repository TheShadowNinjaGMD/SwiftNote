//
//  NoteTools.swift
//  SwiftNote — the row of note tools under the Manager's editor: link to a note, see links and backlinks,
//  attach files, pull out tasks or tags, version history and the lock.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct NoteToolsBar: View {
    let noteID: UUID
    @ObservedObject var editor: EditorController
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var settings = AppSettings.shared

    @State private var showHistory = false
    @State private var showPicker = false
    @State private var showLinks = false
    @State private var insight: NoteInsightKind?

    var body: some View {
        if let note = notes.note(noteID) {
            let backlinks = notes.backlinks(for: noteID)
            HStack(spacing: 6) {
                tool("link", "Link to another note", "Type [[ ]] around a note's title, or pick one here") { showPicker = true }
                    .popover(isPresented: $showPicker, arrowEdge: .bottom) {
                        NoteLinkPicker(excluding: noteID) { title in
                            editor.insert(NoteLinks.link(to: title))
                            showPicker = false
                        }
                    }
                Button { showLinks = true } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.turn.down.left")
                        if !backlinks.isEmpty { Text("\(backlinks.count)").font(.caption.monospacedDigit()) }
                    }
                }
                .buttonStyle(IconButtonStyle())
                .help("Links from this note and notes that link here")
                .accessibilityLabel(backlinks.isEmpty ? "Links and backlinks" : "Links and backlinks, \(backlinks.count) notes link here")
                .popover(isPresented: $showLinks, arrowEdge: .bottom) { NoteLinksPopover(noteID: noteID, backlinks: backlinks) }

                tool("paperclip", "Attach a file or image", "Attach files or images (you can also drop them on the editor)") { attach() }

                Menu {
                    Button("Find tasks in this note") { insight = .tasks }
                    Button("Suggest tags") { insight = .tags }
                } label: { Image(systemName: "sparkles") }
                .menuStyle(.borderlessButton).fixedSize()
                .help(AppleIntelligence.isAvailable ? "Pull tasks or tags out of the note (Apple Intelligence)" : "Pull tasks or tags out of the note")
                .accessibilityLabel("Find tasks or suggest tags")

                tool("clock.arrow.circlepath", "Version history", "Earlier versions of this note") { showHistory = true }
                tool(note.locked ? "lock.fill" : "lock.open", note.locked ? "Remove the lock" : "Lock this note",
                     "Hide this note until you use Touch ID or your Mac password") { Task { await notes.toggleLock(noteID) } }
                Spacer()
            }
            .sheet(isPresented: $showHistory) { VersionHistorySheet(noteID: noteID) }
            .sheet(item: $insight) { kind in NoteInsightSheet(kind: kind, noteID: noteID, editor: editor) }
        }
    }

    private func tool(_ symbol: String, _ label: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(IconButtonStyle())
            .help(help)
            .accessibilityLabel(label)
    }

    private func attach() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Choose files or images to attach to this note"
        guard PanelHold.run({ panel.runModal() }) == .OK else { return }
        add(panel.urls)
    }

    private func add(_ urls: [URL]) {
        var snippets: [String] = []
        for url in urls {
            do { snippets.append(try AttachmentStore.add(url)) }
            catch { ToastCenter.shared.show("Couldn't attach \(url.lastPathComponent): \(error.localizedDescription)") }
        }
        guard !snippets.isEmpty else { return }
        editor.insert(snippets.joined(separator: "\n") + "\n")
    }
}

/// Lets files dropped on the editor become attachments.
struct AttachmentDrop: ViewModifier {
    let editor: EditorController
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.accentColor, lineWidth: targeted ? 2 : 0))
            .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
                for provider in providers {
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                        guard let url else { return }
                        Task { @MainActor in
                            do { editor.insert(try AttachmentStore.add(url) + "\n") }
                            catch { ToastCenter.shared.show("Couldn't attach \(url.lastPathComponent)") }
                        }
                    }
                }
                return true
            }
    }
}

extension View {
    func acceptsAttachments(_ editor: EditorController) -> some View { modifier(AttachmentDrop(editor: editor)) }
}

// MARK: - Picking a note to link to
struct NoteLinkPicker: View {
    let excluding: UUID
    let onPick: (String) -> Void
    @ObservedObject private var notes = NoteManager.shared
    @State private var query = ""

    var body: some View {
        let matches = NoteLinks.suggestions(prefix: query, in: notes.linkTargets(), excluding: excluding)
        VStack(alignment: .leading, spacing: 6) {
            TextField("Find a note or type a new title", text: $query)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if let first = matches.first { onPick(first.title) } else if !query.trimmed().isEmpty { onPick(query.trimmed()) } }
            ForEach(matches, id: \.id) { match in
                Button { onPick(match.title) } label: {
                    HStack { Image(systemName: "note.text"); Text(match.title.isEmpty ? "Untitled" : match.title).lineLimit(1); Spacer() }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if !query.trimmed().isEmpty, !matches.contains(where: { NoteLinks.key($0.title) == NoteLinks.key(query) }) {
                Divider()
                Button { onPick(query.trimmed()) } label: {
                    Label("Link to a new note “\(query.trimmed())”", systemImage: "plus.circle")
                }
                .buttonStyle(.plain)
            }
            if matches.isEmpty && query.trimmed().isEmpty {
                Text("No other notes yet").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(width: 280)
    }
}

// MARK: - Links and backlinks
struct NoteLinksPopover: View {
    let noteID: UUID
    let backlinks: [Backlink]
    @ObservedObject private var notes = NoteManager.shared

    var body: some View {
        let text = notes.note(noteID)?.text ?? ""
        let outgoing = NoteLinks.extract(from: text)
        var seen = Set<String>()
        let unique = outgoing.filter { seen.insert(NoteLinks.key($0.title)).inserted }
        VStack(alignment: .leading, spacing: 10) {
            Text("Links in this note").font(.headline)
            if unique.isEmpty {
                Text("Write [[Another note]] to link to it.").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(unique, id: \.range.location) { ref in
                let target = notes.resolveLink(ref.title)
                Button { notes.openNote(titled: ref.title) } label: {
                    HStack {
                        Image(systemName: target == nil ? "plus.circle" : "arrow.right.circle")
                        Text(ref.title).lineLimit(1)
                        if target == nil { Text("will be created").font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Divider()
            Text("Linked from").font(.headline)
            if backlinks.isEmpty {
                Text("No other note links here yet.").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(backlinks, id: \.id) { link in
                Button { notes.openNote(id: link.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(link.title.isEmpty ? "Untitled" : link.title).lineLimit(1)
                        Text(link.snippet).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}

// MARK: - Tasks and tags
enum NoteInsightKind: String, Identifiable {
    case tasks, tags
    var id: String { rawValue }
}

enum NoteInsightRunner {
    struct Outcome { var items: [String]; var usedAppleIntelligence: Bool }

    static func run(_ kind: NoteInsightKind, text: String, existingTags: [String]) async -> Outcome {
        if AppleIntelligence.isAvailable, !text.trimmed().isEmpty {
            let instructions: String
            switch kind {
            case .tasks:
                instructions = "You read a note and list the action items in it: things the writer still has to do. Reply with one short task per line, no numbers, no bullets, nothing else. If there are none, reply with nothing."
            case .tags:
                instructions = "You read a note and suggest up to 5 short tags for it. Reply with the tags separated by commas: lowercase single words, no # symbols, nothing else."
            }
            if let reply = try? await AppleIntelligence.respond(instructions: instructions, prompt: String(text.prefix(6000))) {
                let items = parse(reply, kind: kind)
                if !items.isEmpty { return Outcome(items: items, usedAppleIntelligence: true) }
            }
        }
        switch kind {
        case .tasks: return Outcome(items: TaskExtractor.extract(from: text), usedAppleIntelligence: false)
        case .tags:  return Outcome(items: TagSuggester.suggest(from: text, existing: existingTags), usedAppleIntelligence: false)
        }
    }

    static func parse(_ reply: String, kind: NoteInsightKind) -> [String] {
        switch kind {
        case .tasks:
            return reply.components(separatedBy: .newlines).compactMap { line in
                var t = line.trimmingCharacters(in: .whitespaces)
                for bullet in ["- [ ] ", "- ", "* ", "• "] where t.hasPrefix(bullet) { t = String(t.dropFirst(bullet.count)); break }
                if let dot = t.firstIndex(where: { $0 == "." || $0 == ")" }), t[t.startIndex..<dot].allSatisfy(\.isNumber), !t[t.startIndex..<dot].isEmpty {
                    t = String(t[t.index(after: dot)...]).trimmingCharacters(in: .whitespaces)
                }
                return t.count >= 2 ? t : nil
            }.prefix(12).map { $0 }
        case .tags:
            return reply.components(separatedBy: CharacterSet(charactersIn: ",\n"))
                .map { $0.replacingOccurrences(of: "#", with: "").trimmingCharacters(in: .whitespaces).lowercased() }
                .filter { !$0.isEmpty && !$0.contains(" ") && $0.count <= 24 }
                .prefix(5).map { $0 }
        }
    }
}

struct NoteInsightSheet: View {
    let kind: NoteInsightKind
    let noteID: UUID
    @ObservedObject var editor: EditorController
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var ek = EventKitManager.shared
    @State private var outcome: NoteInsightRunner.Outcome?
    @State private var chosen = Set<String>()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(kind == .tasks ? "Tasks in this note" : "Suggested tags", systemImage: kind == .tasks ? "checklist" : "tag")
                    .font(.headline)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let outcome {
                if outcome.items.isEmpty {
                    Text(kind == .tasks ? "No tasks found. Write them as “- [ ] task” or “todo: task”." : "Nothing stood out. Tags need a word that comes up more than once.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(outcome.items, id: \.self) { item in
                        Toggle(isOn: Binding(get: { chosen.contains(item) },
                                             set: { if $0 { chosen.insert(item) } else { chosen.remove(item) } })) {
                            Text(kind == .tags ? "#\(item)" : item)
                        }
                    }
                    Text(outcome.usedAppleIntelligence ? "Found with Apple Intelligence on this Mac." : "Found by reading the note on this Mac.")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        if kind == .tasks {
                            Button("Insert as checklist") {
                                editor.insert("\n" + chosen.sorted().map { "- [ ] \($0)" }.joined(separator: "\n") + "\n")
                                dismiss()
                            }
                            Button("Add to Reminders") { Task { await addReminders() } }
                        } else {
                            Button("Add tags") {
                                for tag in chosen { notes.addTag(tag, to: noteID) }
                                dismiss()
                            }
                        }
                    }
                    .disabled(chosen.isEmpty)
                }
            } else {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Reading the note…") }
            }
        }
        .padding(18)
        .frame(width: 400)
        .task {
            guard let note = notes.note(noteID) else { return }
            let result = await NoteInsightRunner.run(kind, text: note.text, existingTags: notes.allTags)
            outcome = result
            chosen = Set(result.items)
        }
    }

    private func addReminders() async {
        if ek.reminderAuthStatus != .fullAccess { await ek.requestReminderAccess() }
        guard ek.reminderAuthStatus == .fullAccess else {
            ToastCenter.shared.show("Allow Reminders access to add tasks")
            return
        }
        var added = 0
        for task in chosen.sorted() {
            if await ek.addReminder(title: task, notes: "From the note “\(notes.note(noteID)?.title ?? "")”", dueDate: nil, listID: nil) { added += 1 }
        }
        ToastCenter.shared.show("Added \(added) reminder\(added == 1 ? "" : "s")")
        dismiss()
    }
}

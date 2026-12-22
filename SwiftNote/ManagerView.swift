//
//  ManagerView.swift
//  SwiftNote — the Dock-mode management window.
//

import SwiftUI
import AppKit

enum ManagerSection: String, CaseIterable, Identifiable {
    case write, notes, history, saves
    var id: String { rawValue }
    var title: String {
        switch self {
        case .write: return "Write"
        case .notes: return "Notes"
        case .history: return "History"
        case .saves: return "Save Manager"
        }
    }
    var symbol: String {
        switch self {
        case .write: return "square.and.pencil"
        case .notes: return "note.text"
        case .history: return "clock.arrow.circlepath"
        case .saves: return "externaldrive"
        }
    }
}

struct ManagerView: View {
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var navigator = NoteNavigator.shared
    @State private var section: ManagerSection = .write

    var body: some View {
        HStack(spacing: 0) {
            ManagerSidebar(section: $section)
            Divider().opacity(0.4)
            VStack(spacing: 0) {
                BriefCard()
                Group {
                    switch section {
                    case .write: ManagerWriteView()
                    case .notes: ManagerNotesView()
                    case .history: ManagerHistoryView()
                    case .saves: SaveManagerView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(AppBackground(cornerRadius: 0).ignoresSafeArea())
        .toastOverlay()
        // A link, Spotlight or the daily note asked for a note: show the Notes page.
        .onAppear { if navigator.requested != nil { section = .notes } }
        .onChange(of: navigator.requested) { _, id in if id != nil { section = .notes } }
    }
}

// MARK: - Write
struct ManagerWriteView: View {
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @StateObject private var editor = EditorController()
    @State private var confirmClear = false
    @ObservedObject private var dictation = DictationManager.shared

    private var words: Int { notes.noteText.split { $0.isWhitespace || $0.isNewline }.count }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Quick note").font(.title2.bold())
                Spacer()
                Text("\(words) words · \(notes.noteText.count) characters").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                if !dictation.isRecording {
                    fmt("bold", "Bold") { editor.wrap("**") }
                    fmt("italic", "Italic") { editor.wrap("*") }
                    fmt("underline", "Underline") { editor.wrap("<u>", "</u>") }
                    fmt("strikethrough", "Strikethrough") { editor.wrap("~~") }
                    fmt("list.bullet", "Bulleted list") { editor.prefixLines("- ") }
                    fmt("text.quote", "Quote") { editor.prefixLines("> ") }
                    EditorInsertButtons(editor: editor)
                }
                Spacer()
                DictationControls(getText: { NoteManager.shared.noteText }, setText: { NoteManager.shared.noteText = $0 })
            }
            NoteTextEditor(text: $notes.noteText, controller: editor, listensForFocus: false)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(settings.cardOpacity)))
            EditorEventBar(noteText: notes.noteText, editor: editor)
            HStack {
                Button { _ = notes.saveQuickNote() } label: { Label("Save as .md", systemImage: "square.and.arrow.down") }
                    .buttonStyle(SoftButtonStyle(tint: .green))
                Button {
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(notes.noteText, forType: .string)
                    ToastCenter.shared.show("Copied")
                } label: { Label("Copy", systemImage: "doc.on.doc") }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                Button {
                    let t = notes.noteText.trimmed()
                    guard !t.isEmpty else { return }
                    notes.addNote(title: String(t.split(separator: "\n").first?.prefix(40) ?? "Note"), text: t)
                    ToastCenter.shared.show("Added as a sticky note")
                } label: { Label("Make sticky note", systemImage: "note.text.badge.plus") }
                    .buttonStyle(SoftButtonStyle(tint: .orange))
                Spacer()
                Button(role: .destructive) { confirmClear = true } label: { Label("Clear", systemImage: "trash") }
                    .buttonStyle(SoftButtonStyle(tint: .red))
                    .confirmationDialog("Clear the quick note?", isPresented: $confirmClear) {
                        Button("Clear", role: .destructive) { notes.noteText = "" }
                    } message: { Text("This can't be undone.") }
            }
        }
        .padding(20)
    }

    private func fmt(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(label).accessibilityLabel(label)
    }
}

// MARK: - Notes (list + detail)
struct ManagerNotesView: View {
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var navigator = NoteNavigator.shared
    @ObservedObject private var lock = NoteLock.shared
    @State private var selected: UUID?
    @State private var search = ""
<<<<<<< HEAD
=======
    @State private var noteToDelete: UUID?
>>>>>>> origin/main
    @FocusState private var searchFocused: Bool

    private var filtered: [StickyNote] {
        let q = search.lowercased().trimmingCharacters(in: .whitespaces)
        let tagQuery = q.hasPrefix("#") ? String(q.dropFirst()) : q
        return notes.sortedNotes.filter {
<<<<<<< HEAD
            q.isEmpty || $0.title.lowercased().contains(q) || $0.text.lowercased().contains(q)
                || (!tagQuery.isEmpty && $0.tags.contains { $0.lowercased().contains(tagQuery) })
        }
=======
            // A locked note matches on its title only, so a search can't reveal its text.
            let textMatches = !lock.isHidden($0) && $0.text.lowercased().contains(q)
            return q.isEmpty || $0.title.lowercased().contains(q) || textMatches
                || (!tagQuery.isEmpty && $0.tags.contains { $0.lowercased().contains(tagQuery) })
        }
    }

    private func takeRequestedNote() {
        guard let id = navigator.requested else { return }
        selected = id
        navigator.requested = nil
    }

    private func newNote(from template: NoteTemplate?) {
        let id: UUID
        if let template {
            id = notes.addNote(from: template, title: "New note")
        } else {
            id = notes.addNote(title: "New note")
        }
        selected = id
>>>>>>> origin/main
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search notes or #tags", text: $search).textFieldStyle(.plain)
                        .focused($searchFocused)
                        .onExitCommand { search = ""; searchFocused = false }
<<<<<<< HEAD
                    Button { selected = notes.addNote(title: "New note") } label: { Image(systemName: "plus") }
                        .buttonStyle(IconButtonStyle(size: 24))
                }
                .padding(8).background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
                .background(Button("") { searchFocused = true }.keyboardShortcut("f", modifiers: .command).opacity(0).accessibilityHidden(true))
=======
                    Menu {
                        Button("Blank note") { newNote(from: nil) }
                        Button("Today's note") { notes.openDailyNote() }
                        Divider()
                        ForEach(notes.templates()) { template in
                            Button { newNote(from: template) } label: { Label(template.name, systemImage: template.symbol) }
                        }
                    } label: { Image(systemName: "plus").frame(width: 24, height: 24).contentShape(Rectangle()) } primaryAction: { newNote(from: nil) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .help("New note. Hold for templates and today's note.")
                    .accessibilityLabel("New note")
                }
                .padding(8).background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
                .background(Button("") { searchFocused = true }.keyboardShortcut("f", modifiers: .command).opacity(0).accessibilityHidden(true))
                if filtered.isEmpty && !search.isEmpty {
                    ContentUnavailableView.search(text: search).frame(maxHeight: .infinity)
                }
>>>>>>> origin/main
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filtered) { n in
                            Button { selected = n.id } label: {
                                HStack(alignment: .top) {
                                    Circle().fill(n.color()).frame(width: 10, height: 10).padding(.top, 5)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(n.title.isEmpty ? "Untitled" : n.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                            if n.isPinned { Image(systemName: "pin.fill").font(.caption2).accessibilityLabel("Pinned") }
                                        }
                                        if lock.isHidden(n) {
                                            Label("Locked", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
                                        } else {
                                            Text(n.text).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 8)
                                    .fill(selected == n.id ? settings.accentColor.opacity(0.2) : Color.primary.opacity(0.05)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected == n.id ? .isSelected : [])
                            .contextMenu {
                                Button(n.isPinned ? "Unpin" : "Pin") { notes.togglePin(n.id) }
                                Button("Duplicate") { notes.duplicateNote(n.id) }
                                Divider()
                                Button("Delete…", role: .destructive) { noteToDelete = n.id }
                            }
                        }
                    }
                }
            }
            .confirmationDialog("Delete this note?", isPresented: Binding(get: { noteToDelete != nil }, set: { if !$0 { noteToDelete = nil } })) {
                Button("Delete", role: .destructive) {
                    if let id = noteToDelete { notes.deleteNote(id); if selected == id { selected = nil } }
                    noteToDelete = nil
                }
            } message: { Text("This can't be undone.") }
            .padding(14).frame(width: 290)
            Divider().opacity(0.4)
            if let id = selected, let note = notes.note(id) {
                NoteDetail(note: note, onDelete: { selected = nil })
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "note.text").font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Select or create a note").foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { takeRequestedNote() }
        .onChange(of: navigator.requested) { _, _ in takeRequestedNote() }
    }
}

private struct NoteDetail: View {
    let note: StickyNote
    let onDelete: () -> Void
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var lock = NoteLock.shared
    @StateObject private var editor = EditorController()
    @State private var tagDraft = ""
    @State private var confirmDelete = false
    @State private var rendered = AppSettings.shared.markdownRenderedOnly
    @FocusState private var titleFocused: Bool
    @State private var titleAtFocus = ""

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                if lock.isHidden(note) { Image(systemName: "lock.fill").foregroundStyle(.secondary) }
                TextField("Title", text: Binding(get: { notes.note(note.id)?.title ?? "" },
                                                 set: { notes.updateNoteTitle(note.id, title: $0) }))
                    .textFieldStyle(.plain).font(.title2.bold())
                    .focused($titleFocused)
                    // Links to this note follow its new title once you leave the field.
                    .onChange(of: titleFocused) { _, focused in
                        if focused { titleAtFocus = notes.note(note.id)?.title ?? "" }
                        else if !titleAtFocus.isEmpty { notes.propagateRename(of: note.id, from: titleAtFocus); titleAtFocus = "" }
                    }
                Button { notes.togglePin(note.id) } label: { Image(systemName: note.isPinned ? "pin.fill" : "pin") }
                    .buttonStyle(IconButtonStyle()).accessibilityLabel(note.isPinned ? "Unpin note" : "Pin note")
                Button { notes.duplicateNote(note.id) } label: { Image(systemName: "plus.square.on.square") }
                    .buttonStyle(IconButtonStyle()).accessibilityLabel("Duplicate note")
                Button { DesktopStickyManager.shared.showSticky(note: note) } label: { Image(systemName: "rectangle.on.rectangle") }
                    .buttonStyle(IconButtonStyle()).help("Show as a desktop sticky").accessibilityLabel("Show as a desktop sticky")
                    .disabled(lock.isHidden(note))
                Button { animated { rendered.toggle() } } label: { Image(systemName: rendered ? "pencil" : "eye") }
                    .buttonStyle(IconButtonStyle(tint: rendered ? settings.accentColor : .secondary))
                    .help(rendered ? "Edit the text" : "Show the rendered page")
                    .accessibilityLabel(rendered ? "Edit the text" : "Show the rendered page")
                    .disabled(lock.isHidden(note))
                Divider().frame(height: 18)
                Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
                    .buttonStyle(IconButtonStyle(tint: .red)).help("Delete note").accessibilityLabel("Delete note")
                    .confirmationDialog("Delete this note?", isPresented: $confirmDelete) {
                        Button("Delete", role: .destructive) { notes.deleteNote(note.id); onDelete() }
                    } message: { Text("This can't be undone.") }
            }
            if lock.isHidden(note) {
                VStack(spacing: 12) {
                    Image(systemName: "lock.fill").font(.system(size: 34)).foregroundStyle(.secondary)
                    Text("This note is locked").font(.headline)
                    Button("Unlock with Touch ID or password") { Task { await lock.unlock() } }
                        .buttonStyle(.borderedProminent)
                    Button("Remove the lock") { Task { await notes.toggleLock(note.id) } }.buttonStyle(.link)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(settings.cardOpacity)))
            } else {
                HStack(spacing: 6) {
                    ForEach(0..<StickyNote.noteColors.count, id: \.self) { i in
                        Button { notes.updateNoteColor(note.id, colorIndex: i) } label: {
                            Circle().fill(StickyNote.noteColors[i]).frame(width: 20, height: 20)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(note.colorIndex == i ? 0.8 : 0.35), lineWidth: 1.5))
                                .overlay { if note.colorIndex == i { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(.black.opacity(0.6)) } }
                                .frame(width: 24, height: 24).contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(StickyNote.colorNames[i % StickyNote.colorNames.count])
                        .accessibilityLabel(StickyNote.colorNames[i % StickyNote.colorNames.count])
                        .accessibilityAddTraits(note.colorIndex == i ? .isSelected : [])
                    }
                    Spacer()
                }
                let noteText = Binding(get: { notes.note(note.id)?.text ?? "" }, set: { notes.updateNote(note.id, text: $0) })
                Group {
                    if rendered {
                        MarkdownPreviewView(text: noteText)
                    } else {
                        NoteTextEditor(text: noteText, controller: editor).acceptsAttachments(editor)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(settings.cardOpacity)))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                AttachmentStrip(text: note.text)
                HStack {
                    ForEach(note.tags, id: \.self) { tag in
                        Button { notes.removeTag(tag, from: note.id) } label: { Text("#\(tag) ✕").font(.caption) }
                            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                            .accessibilityLabel("Remove tag \(tag)")
                    }
                    TextField("add tag", text: $tagDraft).textFieldStyle(.roundedBorder).frame(width: 110)
                        .onSubmit { notes.addTag(tagDraft, to: note.id); tagDraft = "" }
                    Spacer()
                    DictationControls(getText: { notes.note(note.id)?.text ?? "" }, setText: { notes.updateNote(note.id, text: $0) })
                    Text("\(note.wordCount) words").font(.caption).foregroundStyle(.secondary)
                }
                if !rendered {
                    NoteToolsBar(noteID: note.id, editor: editor)
                    EditorEventBar(noteText: note.text, editor: editor)
                }
            }
        }
        .padding(20)
        .id(note.id)
        .onAppear {
            // A note made from a template starts with the caret where the template said.
            if let offset = NoteNavigator.shared.cursorHints.removeValue(forKey: note.id) {
                DispatchQueue.main.async { editor.placeCaret(at: offset) }
            }
        }
    }
}

// MARK: - History
struct ManagerHistoryView: View {
    @ObservedObject private var notes = NoteManager.shared
    @State private var items: [HistoryItem] = []
    @State private var filter: HistoryKind? = nil
    @State private var query = ""

    private var shown: [HistoryItem] {
        items.filter { (filter == nil || $0.kind == filter) && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)) }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("History").font(.title2.bold())
                Spacer()
                Button("Refresh") { reload() }
            }
            HStack {
                Picker("Filter history", selection: $filter) {
                    Text("All").tag(HistoryKind?.none)
                    Text("Dictations").tag(HistoryKind?.some(.dictation))
                    Text("Saved").tag(HistoryKind?.some(.saved))
                    Text("Backups").tag(HistoryKind?.some(.backup))
                }.pickerStyle(.segmented).labelsHidden()
                TextField("Search", text: $query).textFieldStyle(.roundedBorder).frame(width: 180)
            }
            List(shown) { item in row(item) }.scrollContentBackground(.hidden)
                .overlay { if shown.isEmpty { ContentUnavailableView("Nothing here yet", systemImage: "clock.arrow.circlepath") } }
        }
        .padding(20)
        .confirmationDialog("Delete this dictation?", isPresented: Binding(get: { dictationToDelete != nil }, set: { if !$0 { dictationToDelete = nil } })) {
            Button("Delete", role: .destructive) { if let id = dictationToDelete { notes.deleteDictationSession(id); reload() }; dictationToDelete = nil }
        } message: { Text("This can't be undone.") }
        .confirmationDialog("Replace every note with this backup?", isPresented: Binding(get: { backupToReplace != nil }, set: { if !$0 { backupToReplace = nil } })) {
            Button("Replace all notes", role: .destructive) {
                if let url = backupToReplace { _ = BackupManager.shared.restore(from: url, replace: true); reload() }
                backupToReplace = nil
            }
            Button("Cancel", role: .cancel) { backupToReplace = nil }
        } message: { Text("Your current notes are replaced. Use Merge to keep them.") }
        .onAppear { reload() }
        .onReceive(notes.objectWillChange) { _ in DispatchQueue.main.async { reload() } }
    }

    @State private var dictationToDelete: UUID?
    @State private var backupToReplace: URL?

    private func reload() { items = HistoryBuilder.items() }

    private func icon(_ k: HistoryKind) -> String {
        switch k { case .dictation: return "mic.fill"; case .saved: return "doc.text"; case .backup: return "externaldrive" }
    }

    private func row(_ item: HistoryItem) -> some View {
        HStack {
            Image(systemName: icon(item.kind)).frame(width: 22).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).lineLimit(2)
                Text("\(item.date.formatted(date: .abbreviated, time: .shortened)) · \(item.detail)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            switch item.kind {
            case .dictation:
                if let id = item.sessionID, let s = notes.dictationSessions.first(where: { $0.id == id }) {
                    Button("Insert") { notes.noteText += (notes.noteText.isEmpty ? "" : "\n") + s.transcript; ToastCenter.shared.show("Inserted into the quick note") }
                    Button("Copy") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s.transcript, forType: .string) }
                    Button { dictationToDelete = id } label: { Image(systemName: "trash") }
                        .buttonStyle(IconButtonStyle(tint: .red, size: 24)).help("Delete this dictation").accessibilityLabel("Delete dictation")
                }
            case .saved:
                if let url = item.url {
                    Button("Load") {
                        if let t = try? String(contentsOf: url, encoding: .utf8) { notes.noteText = t; ToastCenter.shared.show("Loaded into the quick note") }
                    }
                    Button { NSWorkspace.shared.open(url) } label: { Image(systemName: "arrow.up.forward.app") }
                        .buttonStyle(IconButtonStyle(size: 24)).help("Open").accessibilityLabel("Open \(item.title)")
                    Button { FileStore.reveal(url) } label: { Image(systemName: "folder") }
                        .buttonStyle(IconButtonStyle(size: 24)).help("Show in Finder").accessibilityLabel("Show \(item.title) in Finder")
                }
            case .backup:
                if let url = item.url {
                    Button("Merge") { _ = BackupManager.shared.restore(from: url, replace: false); reload() }
                    Button("Replace…", role: .destructive) { backupToReplace = url }
                        .accessibilityLabel("Replace all notes with \(item.title)")
                    Button { FileStore.reveal(url) } label: { Image(systemName: "folder") }
                        .buttonStyle(IconButtonStyle(size: 24)).help("Show in Finder").accessibilityLabel("Show \(item.title) in Finder")
                }
            }
        }
    }
}

// MARK: - Save manager
struct SaveManagerView: View {
    @ObservedObject private var backup = BackupManager.shared
    @ObservedObject private var settings = AppSettings.shared
    @State private var saves: [StoredFile] = []
    @State private var backups: [StoredFile] = []
    @State private var desktop: [StoredFile] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Save Manager").font(.title2.bold())
                    Spacer()
                    Button { _ = backup.runBackup(manual: true); reload() } label: { Label("Back up now", systemImage: "arrow.triangle.2.circlepath") }
                        .buttonStyle(SoftButtonStyle(tint: .green))
                }
                Text(backup.lastStatus).font(.caption).foregroundStyle(.secondary)
                group("Saved notes (.md)", saves, AppPaths.saves)
                group("Backups", backups, AppPaths.backups)
                group("Desktop mirror — ~/Desktop/\(settings.desktopFolderName)", desktop, backup.desktopFolderURL)
            }
            .padding(20)
        }
        .onAppear { reload() }
    }

    private func reload() {
        saves = FileStore.list(AppPaths.saves).sorted { $0.date > $1.date }
        backups = FileStore.list(AppPaths.backups).sorted { $0.date > $1.date }
        desktop = FileStore.list(backup.desktopFolderURL).sorted { $0.date > $1.date }
    }

    private func group(_ title: String, _ files: [StoredFile], _ folder: URL) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionTitle(title: "\(title) · \(files.count)")
                Spacer()
                Button("Open folder") { FileStore.openFolder(folder) }.buttonStyle(.link)
            }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    if files.isEmpty { Text("Nothing here yet.").font(.caption).foregroundStyle(.secondary) }
                    ForEach(files.prefix(25)) { f in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(f.name).font(.system(size: 12)).lineLimit(1)
                                Text("\(f.date.formatted()) · \(f.sizeString)").font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { NSWorkspace.shared.open(f.url) } label: { Image(systemName: "arrow.up.forward.app") }
                                .buttonStyle(IconButtonStyle(size: 24)).help("Open").accessibilityLabel("Open \(f.name)")
                            Button { FileStore.reveal(f.url) } label: { Image(systemName: "folder") }
                                .buttonStyle(IconButtonStyle(size: 24)).help("Show in Finder").accessibilityLabel("Show \(f.name) in Finder")
                            Button { try? FileManager.default.trashItem(at: f.url, resultingItemURL: nil); reload() } label: { Image(systemName: "trash") }
                                .buttonStyle(IconButtonStyle(tint: .red, size: 24)).help("Move to Trash").accessibilityLabel("Move \(f.name) to Trash")
                        }
                    }
                }
            }
        }
    }
}

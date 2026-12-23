//
//  InsertPickers.swift
//  SwiftNote — the editor's insert buttons: to-do list, table, emoji and SF Symbol pickers.
//

import SwiftUI
import AppKit

/// To-do, table, emoji and symbol buttons for the formatting bar.
struct EditorInsertButtons: View {
    @ObservedObject var editor: EditorController
    @State private var showEmoji = false
    @State private var showSymbols = false
    @State private var showHelp = false

    var body: some View {
        Button { editor.prefixLines("- [ ] ") } label: { Image(systemName: "checklist") }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("To-do list").accessibilityLabel("Insert to-do list")
        Button { editor.insertTable() } label: { Image(systemName: "tablecells") }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Table").accessibilityLabel("Insert table")
        Button { showEmoji.toggle() } label: { Image(systemName: "face.smiling") }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Emoji").accessibilityLabel("Insert emoji")
            .popover(isPresented: $showEmoji, arrowEdge: .bottom) {
                EmojiPickerView { emoji in
                    editor.insert(emoji)
                    showEmoji = false
                }
            }
        Button { showSymbols.toggle() } label: { Image(systemName: "star.circle") }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("SF Symbol (types sf==name)").accessibilityLabel("Insert SF Symbol")
            .popover(isPresented: $showSymbols, arrowEdge: .bottom) {
                SymbolPickerView { name in
                    editor.insert("sf==\(name) ")
                    showSymbols = false
                }
            }
        Button { showHelp.toggle() } label: { Image(systemName: "questionmark.circle") }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Markdown help").accessibilityLabel("Markdown help")
            .popover(isPresented: $showHelp, arrowEdge: .bottom) { MarkdownHelpView() }
    }
}

struct EmojiPickerView: View {
    let onPick: (String) -> Void
    @State private var query = ""
    @State private var groupID = EmojiData.groups[0].id
    @FocusState private var searchFocused: Bool
    private let columns = [GridItem(.adaptive(minimum: 34), spacing: 4)]

    private var items: [(emoji: String, name: String)] {
        query.isEmpty ? (EmojiData.groups.first { $0.id == groupID }?.items ?? []) : EmojiData.search(query)
    }

    var body: some View {
        VStack(spacing: 8) {
            TextField("Search emoji", text: $query).textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit { if let first = items.first { onPick(first.emoji) } }
                .onAppear { searchFocused = true }
            if query.isEmpty {
                HStack(spacing: 2) {
                    ForEach(EmojiData.groups) { group in
                        Button { groupID = group.id } label: { Image(systemName: group.symbol).frame(width: 28, height: 24) }
                            .buttonStyle(.plain)
                            .foregroundStyle(group.id == groupID ? Color.accentColor : Color.secondary)
                            .help(group.name)
                            .accessibilityLabel(group.name)
                            .accessibilityAddTraits(group.id == groupID ? .isSelected : [])
                    }
                }
            }
            ScrollView {
                if items.isEmpty {
                    Text("No matches").foregroundStyle(.secondary).padding(.top, 20)
                } else {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            Button { onPick(item.emoji) } label: { Text(item.emoji).font(.title2).frame(width: 34, height: 34) }
                                .buttonStyle(.plain)
                                .help(":\(item.name):")
                                .accessibilityLabel(item.name.replacingOccurrences(of: "_", with: " "))
                        }
                    }
                }
            }
            .frame(height: 220)
            Text("Tip: type :tada: to get 🎉").font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 330)
    }
}

struct SymbolPickerView: View {
    let onPick: (String) -> Void
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    private let columns = [GridItem(.adaptive(minimum: 34), spacing: 4)]
    /// Names this macOS doesn't have would show as blank cells, so they are left out.
    private static let available = MarkdownSymbols.popular.filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil }

    private var names: [String] {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Self.available }
        var found = Self.available.filter { $0.contains(q) }
        // Any real SF Symbol name works, even if it isn't in the short list.
        if !found.contains(q), NSImage(systemSymbolName: q, accessibilityDescription: nil) != nil { found.insert(q, at: 0) }
        return found
    }

    var body: some View {
        VStack(spacing: 8) {
            TextField("Search or type a symbol name", text: $query).textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onSubmit { if let first = names.first { onPick(first) } }
                .onAppear { searchFocused = true }
            ScrollView {
                if names.isEmpty {
                    Text("No matches").foregroundStyle(.secondary).padding(.top, 20)
                } else {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(names, id: \.self) { name in
                            Button { onPick(name) } label: { Image(systemName: name).font(.title3).frame(width: 34, height: 34) }
                                .buttonStyle(.plain)
                                .help(name)
                                .accessibilityLabel(name.replacingOccurrences(of: ".", with: " "))
                        }
                    }
                }
            }
            .frame(height: 220)
            Text("Written as sf==name and shown as the symbol in the preview").font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 330)
    }
}

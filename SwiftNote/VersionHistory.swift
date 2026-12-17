//
//  VersionHistory.swift
//  SwiftNote — earlier versions of each note, kept on your Mac, with a restore button.
//  A snapshot is taken at most every few minutes while you edit, and before a sync overwrites a note.
//  Files live in Application Support/SwiftNote/Versions, one JSON file per note.
//

import Foundation
import SwiftUI

struct NoteVersion: Codable, Identifiable, Equatable {
    var id: UUID
    var date: Date
    var title: String
    var text: String
    /// Why it was kept: nil for the regular snapshots, otherwise "Before sync", "Before restore".
    var reason: String?
}

@MainActor
final class VersionStore: ObservableObject {
    static let shared = VersionStore()

    @Published private(set) var revision = 0      // bumps when anything changes, so open lists refresh
    private var cache: [UUID: [NoteVersion]] = [:]
    private var lastSnapshot: [UUID: Date] = [:]

    private var folder: URL { AppPaths.appSupport.appendingPathComponent("Versions", isDirectory: true) }
    private func file(_ id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).json") }

    /// Newest first.
    func versions(for id: UUID) -> [NoteVersion] {
        if let cached = cache[id] { return cached }
        var list: [NoteVersion] = []
        if let data = try? Data(contentsOf: file(id)) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            list = (try? decoder.decode([NoteVersion].self, from: data)) ?? []
        }
        list.sort { $0.date > $1.date }
        cache[id] = list
        return list
    }

    /// Call just before a note's text changes. Keeps the old text when enough time has passed since the last snapshot.
    func recordIfNeeded(id: UUID, title: String, previousText: String, newText: String, now: Date = Date()) {
        guard AppSettings.shared.versionHistoryEnabled else { return }
        let existing = versions(for: id)
        let last = lastSnapshot[id] ?? existing.first?.date
        guard VersionPolicy.shouldSnapshot(lastSnapshot: last, previousText: previousText, newText: newText, now: now) else { return }
        append(id: id, title: title, text: previousText, reason: nil, now: now)
    }

    /// Keeps `text` as a version right now (before a restore or a sync overwrites it).
    func snapshot(id: UUID, title: String, text: String, reason: String, now: Date = Date()) {
        guard AppSettings.shared.versionHistoryEnabled,
              !text.trimmed().isEmpty,
              versions(for: id).first?.text != text else { return }
        append(id: id, title: title, text: text, reason: reason, now: now)
    }

    func delete(id: UUID) {
        cache[id] = nil
        lastSnapshot[id] = nil
        try? FileManager.default.removeItem(at: file(id))
        revision += 1
    }

    func deleteAll() {
        cache = [:]
        lastSnapshot = [:]
        try? FileManager.default.removeItem(at: folder)
        revision += 1
    }

    private func append(id: UUID, title: String, text: String, reason: String?, now: Date) {
        var list = versions(for: id)
        list.insert(NoteVersion(id: UUID(), date: now, title: title, text: text, reason: reason), at: 0)
        let keep = VersionPolicy.keep(list.map { $0.date }, now: now)
        list = list.indices.filter { keep.contains($0) }.map { list[$0] }
        cache[id] = list
        lastSnapshot[id] = now
        persist(id, list)
        revision += 1
    }

    private func persist(_ id: UUID, _ list: [NoteVersion]) {
        guard AppPaths.ensure(folder) else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(list) { try? data.write(to: file(id), options: .atomic) }
    }
}

@MainActor
extension NoteManager {
    func restoreVersion(_ version: NoteVersion, for id: UUID) {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return }
        VersionStore.shared.snapshot(id: id, title: notes[i].title, text: notes[i].text, reason: "Before restore")
        notes[i].text = version.text
        notes[i].modifiedDate = Date()
        writeNow()
        ToastCenter.shared.show("Restored the version from \(version.date.formatted(date: .abbreviated, time: .shortened))")
    }
}

// MARK: - The list
struct VersionHistorySheet: View {
    let noteID: UUID
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var notes = NoteManager.shared
    @ObservedObject private var store = VersionStore.shared
    @ObservedObject private var settings = AppSettings.shared
    @State private var selection: UUID?

    private var versions: [NoteVersion] { _ = store.revision; return store.versions(for: noteID) }
    private var current: String { notes.note(noteID)?.text ?? "" }
    private var chosen: NoteVersion? { versions.first { $0.id == selection } ?? versions.first }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Version history").font(.title3.bold())
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(14)
            Divider()
            if versions.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 34)).foregroundStyle(.secondary)
                    Text(settings.versionHistoryEnabled ? "No earlier versions yet" : "Version history is turned off")
                        .font(.headline)
                    Text(settings.versionHistoryEnabled
                         ? "SwiftNote keeps a version every few minutes while you edit this note."
                         : "Turn it on in Settings ▸ Sticky Notes.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    List(versions, selection: $selection) { v in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(v.date.formatted(date: .abbreviated, time: .shortened)).font(.system(size: 12, weight: .medium))
                            Text([VersionPolicy.change(from: v.text, to: current), v.reason].compactMap { $0 }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .tag(v.id)
                        .accessibilityElement(children: .combine)
                    }
                    .frame(width: 220)
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        if let v = chosen {
                            ScrollView {
                                Text(v.text.isEmpty ? "(empty)" : v.text)
                                    .font(.system(size: 12, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                            }
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
                            HStack {
                                Text("Restoring keeps today's text as a version, so you can undo it.")
                                    .font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button("Restore this version") {
                                    notes.restoreVersion(v, for: noteID)
                                    dismiss()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                    .padding(12)
                }
            }
        }
        .frame(width: 720, height: 480)
    }
}

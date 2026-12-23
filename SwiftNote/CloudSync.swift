//
//  CloudSync.swift
//  SwiftNote — optional iCloud sync of your notes through CloudKit (your private database, nobody else can read it).
//
//  CloudKit needs the iCloud capability, and Apple only grants that to a paid Apple Developer Program team.
//  So the sync code is compiled only when the build defines SWIFTNOTE_CLOUDKIT, which ./add-widgets.sh --cloudkit does.
//  Every other build gets the stub at the bottom of this file and the Settings page explains how to turn it on.
//
//  How it works: a CKSyncEngine keeps one record per sticky note (record type "Note") and one for the quick note
//  ("QuickNote") in a custom zone called "SwiftNote" in the private database. The engine handles change tokens,
//  batching, retries and push notifications. When two Macs edit the same note, the newer modifiedDate wins.
//

import Foundation
import Combine

/// What a sync run last did, for the Settings page.
enum CloudSyncState: Equatable {
    case off
    case unavailable(String)
    case idle(Date?)
    case syncing
    case failed(String)

    var summary: String {
        switch self {
        case .off: return "Off"
        case .unavailable(let why): return why
        case .idle(let date):
            guard let date else { return "Up to date" }
            return "Up to date, last synced " + date.formatted(date: .omitted, time: .shortened)
        case .syncing: return "Syncing…"
        case .failed(let why): return "Couldn't sync: \(why)"
        }
    }
}

#if SWIFTNOTE_CLOUDKIT
import CloudKit
import AppKit

@MainActor
final class CloudSync: NSObject, ObservableObject, CKSyncEngineDelegate {
    static let shared = CloudSync()
    static let isCompiledIn = true
    static let containerID = "iCloud.com.anaypatro.SwiftNote"

    @Published private(set) var state: CloudSyncState = .off

    private struct Fingerprint: Codable, Hashable {
        var title: String, text: String, colorIndex: Int, isPinned: Bool, tags: [String], modified: Date
        init(_ n: StickyNote) {
            title = n.title; text = n.text; colorIndex = n.colorIndex; isPinned = n.isPinned; tags = n.tags; modified = n.modifiedDate
        }
    }

    /// Everything that has to survive a relaunch.
    private struct Saved: Codable {
        var engine: CKSyncEngine.State.Serialization?
        /// Server change tags per record name, so updates don't collide with the copy already in iCloud.
        var systemFields: [String: Data] = [:]
        var seen: [UUID: Fingerprint] = [:]
        var quickText = ""
        var quickModified = Date.distantPast
    }

    private let zoneID = CKRecordZone.ID(zoneName: "SwiftNote", ownerName: CKCurrentUserDefaultName)
    private let quickName = "quick-note"
    private var engine: CKSyncEngine?
    private var saved = CloudSync.loadSaved()
    private var bag = Set<AnyCancellable>()
    private var started = false

    private static var file: URL { AppPaths.appSupport.appendingPathComponent("cloudkit-state.json") }
    private static func loadSaved() -> Saved {
        guard let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Saved.self, from: data) else { return Saved() }
        return s
    }
    private func persist() {
        if let data = try? JSONEncoder().encode(saved) { try? data.write(to: Self.file, options: .atomic) }
    }

    // MARK: Start / stop
    /// Starts or stops syncing to match the setting. Safe to call as often as you like.
    func refresh() {
        if AppSettings.shared.cloudSyncEnabled { start() } else { stop() }
    }

    func syncNow() {
        guard let engine else { return }
        state = .syncing
        Task {
            do {
                try await engine.sendChanges()
                try await engine.fetchChanges()
                state = .idle(Date())
            } catch { state = .failed(Self.describe(error)) }
        }
    }

    private func start() {
        guard !started else { return }
        started = true
        state = .syncing
        Task {
            let container = CKContainer(identifier: Self.containerID)
            do {
                let status = try await container.accountStatus()
                guard status == .available else {
                    started = false
                    state = .unavailable("Sign in to iCloud in System Settings to sync")
                    return
                }
            } catch {
                started = false
                state = .failed(Self.describe(error))
                return
            }
            NSApp.registerForRemoteNotifications()
            var config = CKSyncEngine.Configuration(database: container.privateCloudDatabase,
                                                    stateSerialization: saved.engine, delegate: self)
            config.automaticallySync = true
            let engine = CKSyncEngine(config)
            self.engine = engine
            engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
            watchLocalChanges()
            queueLocalChanges()
            state = .idle(nil)
        }
    }

    private func stop() {
        guard started else { state = .off; return }
        started = false
        engine = nil
        bag.removeAll()
        state = .off
    }

    // MARK: Local changes -> pending record changes
    private func watchLocalChanges() {
        bag.removeAll()
        let manager = NoteManager.shared
        manager.$notes.dropFirst().debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.queueLocalChanges() }.store(in: &bag)
        manager.$noteText.dropFirst().debounce(for: .seconds(2), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.queueLocalChanges() }.store(in: &bag)
    }

    private func recordID(_ name: String) -> CKRecord.ID { CKRecord.ID(recordName: name, zoneID: zoneID) }

    /// Compares the notes with what was last sent, and queues the difference.
    private func queueLocalChanges() {
        guard let engine else { return }
        let manager = NoteManager.shared
        var changes: [CKSyncEngine.PendingRecordZoneChange] = []
        var current: [UUID: Fingerprint] = [:]

        for note in manager.notes {
            var print = Fingerprint(note)
            if let old = saved.seen[note.id], old != print {
                // A pin, tag or colour change leaves modifiedDate alone. Bump it so the newest edit wins on other Macs.
                if old.modified == print.modified, let i = manager.notes.firstIndex(where: { $0.id == note.id }) {
                    manager.notes[i].modifiedDate = Date()
                    print = Fingerprint(manager.notes[i])
                }
                changes.append(.saveRecord(recordID(note.id.uuidString)))
            } else if saved.seen[note.id] == nil {
                changes.append(.saveRecord(recordID(note.id.uuidString)))
            }
            current[note.id] = print
        }
        for id in saved.seen.keys where current[id] == nil {
            changes.append(.deleteRecord(recordID(id.uuidString)))
            saved.systemFields[id.uuidString] = nil
        }
        saved.seen = current

        if manager.noteText != saved.quickText {
            saved.quickText = manager.noteText
            saved.quickModified = Date()
            changes.append(.saveRecord(recordID(quickName)))
        }
        guard !changes.isEmpty else { return }
        engine.state.add(pendingRecordZoneChanges: changes)
        persist()
    }

    // MARK: Records <-> notes
    private func record(for id: CKRecord.ID) -> CKRecord? {
        let manager = NoteManager.shared
        let record: CKRecord
        if let data = saved.systemFields[id.recordName],
           let coder = try? NSKeyedUnarchiver(forReadingFrom: data) {
            coder.requiresSecureCoding = true
            record = CKRecord(coder: coder) ?? CKRecord(recordType: "Note", recordID: id)
        } else {
            record = CKRecord(recordType: id.recordName == quickName ? "QuickNote" : "Note", recordID: id)
        }
        if id.recordName == quickName {
            record["text"] = manager.noteText as CKRecordValue
            record["modified"] = saved.quickModified as CKRecordValue
            return record
        }
        guard let uuid = UUID(uuidString: id.recordName), let note = manager.note(uuid) else { return nil }
        record["title"] = note.title as CKRecordValue
        record["text"] = note.text as CKRecordValue
        record["colorIndex"] = note.colorIndex as CKRecordValue
        record["created"] = note.createdDate as CKRecordValue
        record["modified"] = note.modifiedDate as CKRecordValue
        record["isPinned"] = (note.isPinned ? 1 : 0) as CKRecordValue
        record["tags"] = note.tags as CKRecordValue
        return record
    }

    private func remember(_ record: CKRecord) {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        saved.systemFields[record.recordID.recordName] = coder.encodedData
    }

    /// Applies a record from iCloud. The newer modifiedDate wins.
    private func apply(_ record: CKRecord) {
        remember(record)
        let manager = NoteManager.shared
        let remoteModified = record["modified"] as? Date ?? .distantPast
        if record.recordID.recordName == quickName {
            guard remoteModified > saved.quickModified, let text = record["text"] as? String else { return }
            saved.quickText = text
            saved.quickModified = remoteModified
            manager.noteText = text
            return
        }
        guard let id = UUID(uuidString: record.recordID.recordName) else { return }
        let local = manager.note(id)
        if let local, local.modifiedDate >= remoteModified { return }
        let note = StickyNote(id: id,
                              title: record["title"] as? String ?? "Untitled",
                              text: record["text"] as? String ?? "",
                              colorIndex: record["colorIndex"] as? Int ?? 0,
                              createdDate: record["created"] as? Date ?? remoteModified,
                              modifiedDate: remoteModified,
                              isPinned: (record["isPinned"] as? Int ?? 0) == 1,
                              tags: record["tags"] as? [String] ?? [],
                              addedToCalendar: local?.addedToCalendar, addedToReminders: local?.addedToReminders)
        saved.seen[id] = Fingerprint(note)
        if let i = manager.notes.firstIndex(where: { $0.id == id }) { manager.notes[i] = note } else { manager.notes.insert(note, at: 0) }
    }

    private func applyDeletion(_ id: CKRecord.ID) {
        saved.systemFields[id.recordName] = nil
        guard let uuid = UUID(uuidString: id.recordName) else { return }
        saved.seen[uuid] = nil
        NoteManager.shared.deleteNote(uuid)
    }

    // MARK: CKSyncEngineDelegate
    nonisolated func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        await MainActor.run { self.handle(event) }
    }

    nonisolated func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                               syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let scope = context.options.scope
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { scope.contains($0) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { recordID in
            let record = await MainActor.run { self.record(for: recordID) }
            if record == nil { syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(recordID)]) }
            return record
        }
    }

    private func handle(_ event: CKSyncEngine.Event) {
        switch event {
        case .stateUpdate(let update):
            saved.engine = update.stateSerialization
            persist()
        case .accountChange(let change):
            switch change.changeType {
            case .signOut: state = .unavailable("Signed out of iCloud")
            case .switchAccounts:
                // A different Apple ID: forget what the old one knew, so everything is sent to the new one.
                saved = Saved()
                persist()
                stop(); start()
            default: break
            }
        case .fetchedDatabaseChanges(let changes):
            if changes.deletions.contains(where: { $0.zoneID == zoneID }) {
                // The zone was deleted from iCloud (for example by "Manage Storage"). Send everything again.
                saved = Saved(engine: saved.engine)
                engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
                queueLocalChanges()
            }
        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications { apply(modification.record) }
            for deletion in changes.deletions { applyDeletion(deletion.recordID) }
            NoteManager.shared.writeNow()
            persist()
            state = .idle(Date())
        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords { remember(record) }
            for failure in sent.failedRecordSaves { handleFailedSave(failure) }
            persist()
            state = .idle(Date())
        case .willSendChanges, .willFetchChanges: state = .syncing
        default: break
        }
    }

    private func handleFailedSave(_ failure: CKSyncEngine.Event.SentRecordZoneChanges.FailedRecordSave) {
        let id = failure.record.recordID
        switch failure.error.code {
        case .serverRecordChanged:
            // Someone saved first. Take their copy if it is newer, otherwise send ours again on top of it.
            if let server = failure.error.serverRecord {
                remember(server)
                let remoteModified = server["modified"] as? Date ?? .distantPast
                let localModified = id.recordName == quickName ? saved.quickModified : (UUID(uuidString: id.recordName).flatMap { NoteManager.shared.note($0)?.modifiedDate } ?? .distantPast)
                if remoteModified > localModified { apply(server) } else { engine?.state.add(pendingRecordZoneChanges: [.saveRecord(id)]) }
            }
        case .zoneNotFound:
            engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
        case .unknownItem:
            saved.systemFields[id.recordName] = nil
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
        case .networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            state = .failed("Offline. Will retry")
        default:
            state = .failed(Self.describe(failure.error))
        }
    }

    private static func describe(_ error: Error) -> String {
        guard let ck = error as? CKError else { return error.localizedDescription }
        switch ck.code {
        case .notAuthenticated: return "Sign in to iCloud in System Settings"
        case .quotaExceeded: return "Your iCloud storage is full"
        case .networkUnavailable, .networkFailure: return "No internet connection"
        case .permissionFailure: return "SwiftNote isn't allowed to use iCloud"
        default: return ck.localizedDescription
        }
    }
}

#else

/// This build has no iCloud capability, so nothing syncs. See ./add-widgets.sh --cloudkit.
@MainActor
final class CloudSync: ObservableObject {
    static let shared = CloudSync()
    static let isCompiledIn = false
    @Published private(set) var state: CloudSyncState = .unavailable("Not in this build")
    func refresh() {}
    func syncNow() {}
}

#endif

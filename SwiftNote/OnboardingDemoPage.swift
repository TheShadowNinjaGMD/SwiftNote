//
//  OnboardingDemoPage.swift
//  SwiftNote — the first capture: three quick lines in, one real note out.
//

import SwiftUI

struct OnboardingDemoPage: View {
    let goal: OnboardingGoal?

    @ObservedObject private var settings = AppSettings.shared
    @State private var phase = Phase.compose
    @State private var lines: [String] = []
    @State private var draft = ""
    @State private var saved = false

    private enum Phase { case compose, building, result }

    private var needed: Int { OnboardingDemo.linesNeeded }
    private var note: (title: String, body: String) { OnboardingDemo.note(from: lines) }

    var body: some View {
        switch phase {
        case .compose: compose
        case .building: building
        case .result: result
        }
    }

    // MARK: Compose
    private var compose: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(lines.count >= needed ? "That's three. Build the note." : "Add \(needed - lines.count) more")
                .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)

            if !lines.isEmpty {
                Card(padding: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(lines.enumerated(), id: \.offset) { _, line in
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(settings.accentColor)
                                Text(line).font(.system(size: 13))
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }

            if lines.count < needed {
                TextField("Type a thought, then press return", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { add(draft) }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Or tap one").font(.caption).foregroundStyle(.secondary)
                    ForEach(OnboardingDemo.suggestions(for: goal).filter { !lines.contains($0) }, id: \.self) { line in
                        Button { add(line) } label: {
                            HStack { Text(line); Spacer(); Image(systemName: "plus") }
                        }
                        .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                    }
                }
            } else {
                Button("Build my note") { build() }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
            }
        }
    }

    private func add(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, lines.count < needed else { return }
        lines.append(trimmed)
        draft = ""
    }

    private func build() {
        phase = .building
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            phase = .result
        }
    }

    // MARK: Building
    private var building: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Building your note").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .accessibilityElement(children: .combine)
    }

    // MARK: Result
    private var result: some View {
        let built = note
        let tasks = TaskExtractor.extract(from: built.body)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(built.title).font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                ForEach(built.body.split(separator: "\n").enumerated(), id: \.offset) { _, line in
                    row(String(line))
                }
                Divider().opacity(0.5)
                Text(tasks.isEmpty ? "No open tasks in this note" : "\(tasks.count) open \(tasks.count == 1 ? "task" : "tasks") pulled out for you")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(settings.accentColor)
            }
            .padding(20)
            .background(shape.fill(Color.primary.opacity(0.06)))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))

            HStack(spacing: 8) {
                Button(saved ? "Saved to your notes" : "Keep this note") { save(built) }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                    .disabled(saved)
                ShareLink(item: built.body) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
                Spacer()
                Button("Start over") { reset() }
                    .buttonStyle(.plain).foregroundStyle(.secondary).font(.system(size: 12))
            }
        }
    }

    private func row(_ line: String) -> some View {
        let isTask = line.hasPrefix("- [ ] ")
        let text = isTask ? String(line.dropFirst(6)) : String(line.dropFirst(2))
        return HStack(spacing: 8) {
            Image(systemName: isTask ? "square" : "circle.fill")
                .font(.system(size: isTask ? 13 : 5))
                .foregroundStyle(isTask ? settings.accentColor : Color.secondary)
                .frame(width: 16)
            Text(text).font(.system(size: 13))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isTask ? "Task: \(text)" : text)
    }

    private func save(_ built: (title: String, body: String)) {
        guard !saved else { return }
        _ = NoteManager.shared.addNote(title: built.title, text: built.body)
        saved = true
        ToastCenter.shared.show("Saved to your notes")
    }

    private func reset() {
        lines = []
        draft = ""
        saved = false
        phase = .compose
    }
}

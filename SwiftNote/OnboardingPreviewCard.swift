//
//  OnboardingPreviewCard.swift
//  SwiftNote — a still picture of a note, shown on the first page of the tour.
//

import SwiftUI

struct OnboardingPreviewCard: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Friday plan").font(.system(size: 15, weight: .semibold))
                Spacer()
                Image(systemName: "pin.fill").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            taskRow("Book the flights", done: true)
            HStack(spacing: 8) {
                taskRow("Send the invoice", done: false)
                Label("Friday", systemImage: "calendar")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(settings.accentColor)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(settings.accentColor.opacity(0.14)))
            }
            Text("Ask Sam about the venue, and bring the printed list.")
                .font(.system(size: 13)).foregroundStyle(.secondary)
            Divider().opacity(0.5)
            HStack(spacing: 6) {
                Circle().fill(Color.green).frame(width: 6, height: 6)
                Text("Saved").font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: 380, alignment: .leading)
        .background(shape.fill(Color.primary.opacity(0.06)))
        .overlay(shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example note: Friday plan, with one finished task, one task due Friday, and a line of text. Saved.")
    }

    private func taskRow(_ text: String, done: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: done ? "checkmark.square.fill" : "square")
                .foregroundStyle(done ? settings.accentColor : Color.secondary)
            Text(text)
                .font(.system(size: 13))
                .strikethrough(done)
                .foregroundStyle(done ? Color.secondary : Color.primary)
        }
    }
}

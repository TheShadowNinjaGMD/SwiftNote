//
//  OnboardingChoiceRow.swift
//  SwiftNote — one selectable answer in the welcome tour.
//

import SwiftUI

struct OnboardingChoiceRow: View {
    let symbol: String
    let title: String
    var detail: String?
    let selected: Bool
    /// Multiple answers allowed: draws a checkbox instead of a radio circle.
    var multiple = false
    let action: () -> Void

    @ObservedObject private var settings = AppSettings.shared

    private var markSymbol: String {
        if multiple { return selected ? "checkmark.square.fill" : "square" }
        return selected ? "checkmark.circle.fill" : "circle"
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .foregroundStyle(selected ? settings.accentColor : Color.secondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .medium))
                    if let detail {
                        Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: markSymbol)
                    .imageScale(.large)
                    .foregroundStyle(selected ? settings.accentColor : Color.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(selected ? settings.accentColor.opacity(0.12) : Color.primary.opacity(0.05)))
            .overlay(shape.strokeBorder(selected ? settings.accentColor.opacity(0.6) : Color.primary.opacity(0.08),
                                        lineWidth: selected ? 1 : 0.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

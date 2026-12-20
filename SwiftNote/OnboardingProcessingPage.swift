//
//  OnboardingProcessingPage.swift
//  SwiftNote — a short pause that lists what has been set up, then moves on by itself.
//

import SwiftUI

struct OnboardingProcessingPage: View {
    /// What to list. Each line is something the earlier answers really switched on.
    let lines: [String]
    let onFinished: () -> Void

    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    private var animates: Bool { settings.animationsEnabled && !reduceMotion }

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "sparkles")
                .font(.system(size: 32))
                .foregroundStyle(settings.accentColor)
                .symbolEffect(.pulse, isActive: animates)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(lines.enumerated(), id: \.offset) { index, line in
                    HStack(spacing: 10) {
                        Image(systemName: index < shown ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(index < shown ? settings.accentColor : Color.secondary)
                        Text(line)
                    }
                    .opacity(index < shown ? 1 : 0.5)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
        .task {
            guard !lines.isEmpty else { onFinished(); return }
            let pause: Duration = animates ? .milliseconds(450) : .zero
            for count in 1...lines.count {
                try? await Task.sleep(for: pause)
                if Task.isCancelled { return }
                withAnimation(animates ? .easeOut(duration: 0.2) : nil) { shown = count }
            }
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { onFinished() }
        }
    }
}

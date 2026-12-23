//
//  OnboardingRelatePage.swift
//  SwiftNote — swipe cards: "Which of these sound like you?" Drag a card, or use the buttons or arrow keys.
//

import SwiftUI

struct OnboardingRelatePage: View {
    @Binding var answers: OnboardingAnswers
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0

    private let swipeDistance: CGFloat = 100

    private var remaining: [OnboardingStatement] {
        OnboardingStatement.allCases.filter { !answers.reviewed.contains($0) }
    }

    private var motion: Animation? {
        reduceMotion || !settings.animationsEnabled ? nil : .spring(duration: 0.3, bounce: 0)
    }

    var body: some View {
        VStack(spacing: 16) {
            if let current = remaining.first {
                ZStack {
                    if remaining.count > 1 { cardShape.fill(Color.primary.opacity(0.04)).frame(maxWidth: 380, minHeight: 168).offset(y: 10) }
                    card(current)
                }
                .padding(.top, 8)
                HStack(spacing: 12) {
                    Button { decide(current, agree: false) } label: { Label("Not me", systemImage: "xmark") }
                        .buttonStyle(SoftButtonStyle(tint: .secondary))
                        .keyboardShortcut(.leftArrow, modifiers: [])
                    Button { decide(current, agree: true) } label: { Label("That's me", systemImage: "checkmark") }
                        .buttonStyle(SoftButtonStyle(tint: settings.accentColor, prominent: true))
                        .keyboardShortcut(.rightArrow, modifiers: [])
                }
                Text("\(answers.reviewed.count + 1) of \(OnboardingStatement.allCases.count)")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                finished
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: 20, style: .continuous) }

    private func card(_ statement: OnboardingStatement) -> some View {
        let strength = min(abs(drag) / swipeDistance, 1)
        let tint = drag > 0 ? settings.accentColor : Color.secondary
        return Text(statement.text)
            .font(.system(size: 20, weight: .medium, design: .rounded))
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: 380, minHeight: 168)
            .background(cardShape.fill(Color.primary.opacity(0.08)))
            .overlay(cardShape.strokeBorder(tint.opacity(strength), lineWidth: 1.5))
            .overlay(alignment: drag > 0 ? .topLeading : .topTrailing) {
                Text(drag > 0 ? "That's me" : "Not me")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(16)
                    .opacity(strength)
            }
            .offset(x: drag)
            .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag) / 24))
            .gesture(
                DragGesture()
                    .onChanged { drag = $0.translation.width }
                    .onEnded { value in
                        if abs(value.translation.width) > swipeDistance {
                            decide(statement, agree: value.translation.width > 0)
                        } else {
                            withAnimation(motion) { drag = 0 }
                        }
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(statement.text)
            .accessibilityHint("Use the That's me or Not me buttons")
    }

    private var finished: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 28)).foregroundStyle(settings.accentColor)
                .accessibilityHidden(true)
            Text(answers.agreed.isEmpty
                 ? "None of these? That's fine."
                 : "You related to \(answers.agreed.count) of \(OnboardingStatement.allCases.count).")
                .font(.system(size: 15, weight: .medium))
            Button("Go through them again") {
                withAnimation(motion) { answers.restartStatements() }
            }
            .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
        }
        .padding(.top, 24)
    }

    private func decide(_ statement: OnboardingStatement, agree: Bool) {
        drag = 0
        withAnimation(motion) { answers.decide(statement, agree: agree) }
    }
}

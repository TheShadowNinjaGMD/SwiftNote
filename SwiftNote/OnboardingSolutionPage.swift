//
//  OnboardingSolutionPage.swift
//  SwiftNote — each problem the person picked, next to how SwiftNote handles it.
//

import SwiftUI

struct OnboardingSolutionPage: View {
    let answers: OnboardingAnswers
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        VStack(spacing: 8) {
            ForEach(answers.solutionPains) { pain in
                Card(padding: 16) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: pain.solutionSymbol)
                            .font(.system(size: 16))
                            .foregroundStyle(settings.accentColor)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(pain.title)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Text(pain.solution)
                                .font(.system(size: 14, weight: .medium))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

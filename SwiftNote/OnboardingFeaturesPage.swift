//
//  OnboardingFeaturesPage.swift
//  SwiftNote — which parts of the app to switch on, pre-picked from the earlier answers.
//

import SwiftUI

struct OnboardingFeaturesPage: View {
    @Binding var answers: OnboardingAnswers

    private let columns = [GridItem(.flexible(), spacing: 8, alignment: .top),
                           GridItem(.flexible(), spacing: 8, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(OnboardingFeature.allCases) { feature in
                    OnboardingChoiceRow(symbol: feature.symbol, title: feature.title, detail: feature.detail,
                                        selected: answers.features.contains(feature), multiple: true) {
                        answers.toggle(feature)
                    }
                }
            }
            Text("Everything stays on your Mac. You can change these any time in Advanced Settings.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

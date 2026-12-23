//
//  OnboardingPainsPage.swift
//  SwiftNote — "What gets in your way today?" Any number of answers.
//

import SwiftUI

struct OnboardingPainsPage: View {
    @Binding var answers: OnboardingAnswers

    var body: some View {
        VStack(spacing: 8) {
            ForEach(OnboardingPain.allCases) { pain in
                OnboardingChoiceRow(symbol: pain.symbol, title: pain.title,
                                    selected: answers.pains.contains(pain), multiple: true) {
                    answers.toggle(pain)
                }
            }
        }
    }
}

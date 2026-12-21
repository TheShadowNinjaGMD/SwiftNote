//
//  OnboardingGoalPage.swift
//  SwiftNote — "What will you use SwiftNote for most?" One answer.
//

import SwiftUI

struct OnboardingGoalPage: View {
    @Binding var answers: OnboardingAnswers

    var body: some View {
        VStack(spacing: 8) {
            ForEach(OnboardingGoal.allCases) { goal in
                OnboardingChoiceRow(symbol: goal.symbol, title: goal.title, detail: goal.detail,
                                    selected: answers.goal == goal) {
                    answers.goal = goal
                }
            }
        }
    }
}

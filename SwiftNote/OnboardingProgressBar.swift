//
//  OnboardingProgressBar.swift
//  SwiftNote — thin progress line across the top of the welcome tour.
//

import SwiftUI

struct OnboardingProgressBar: View {
    /// 0 to 1.
    let value: Double
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        ProgressView(value: min(max(value, 0), 1))
            .progressViewStyle(.linear)
            .tint(settings.accentColor)
            .accessibilityLabel("Setup progress")
    }
}

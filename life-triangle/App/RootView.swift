//
//  RootView.swift
//  life-triangle
//
//  Onboarding gate + navigation root (spec §22 Screen 1).
//

import SwiftData
import SwiftUI

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                HomeView()
            } else {
                OnboardingView(onFinish: { hasCompletedOnboarding = true })
            }
        }
        .task {
            PreparednessItem.seedIfNeeded(context: modelContext)
        }
    }
}

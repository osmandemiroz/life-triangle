//
//  RootView.swift
//  life-triangle
//
//  Onboarding gate + navigation root (spec §22 Screen 1). Earthquake Mode is
//  presented from here so it can cover any screen — including onboarding —
//  the moment it's requested.
//

import SwiftData
import SwiftUI

struct RootView: View {
    @AppStorage(StorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        @Bindable var appState = appState

        Group {
            if hasCompletedOnboarding {
                HomeView()
            } else {
                OnboardingView(onFinish: { hasCompletedOnboarding = true })
            }
        }
        .fullScreenCover(isPresented: $appState.isEarthquakeModePresented) {
            EarthquakeModeView()
        }
        .task {
            PreparednessItem.seedIfNeeded(context: modelContext)
            QuickAction.register()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains(LaunchArgument.sampleRoom) {
                SampleRoomFactory.insertSampleRoomIfNeeded(context: modelContext)
            }
            #endif
        }
    }
}

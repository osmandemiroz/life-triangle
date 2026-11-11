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
    #if DEBUG
    /// Opens a demo room in the simulator straight away (`-debugQuakeDemo bedroom`), for screenshots.
    @State private var debugDemo: DemoRoom?
    #endif

    var body: some View {
        @Bindable var appState = appState

        Group {
            if hasCompletedOnboarding {
                MainTabView()
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 1.04)), removal: .opacity))
            } else {
                OnboardingView(onFinish: { withAnimation(.smooth(duration: 0.6)) { hasCompletedOnboarding = true } })
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        #if DEBUG
        .fullScreenCover(item: $debugDemo) { demo in
            QuakeLabView(source: .demo(demo))
        }
        #endif
        .fullScreenCover(isPresented: $appState.isEarthquakeModePresented) {
            EarthquakeModeView()
        }
        .task {
            PreparednessItem.seedIfNeeded(context: modelContext)
            RoomPersistenceService.releaseMissingProRooms(context: modelContext)
            QuickAction.register()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains(LaunchArgument.sampleRoom) {
                SampleRoomFactory.insertSampleRoomIfNeeded(context: modelContext)
            }
            if let demo = UserDefaults.standard.string(forKey: LaunchArgument.debugQuakeDemo).flatMap(DemoRoom.init(rawValue:)) {
                // A presentation requested before the window is on screen is dropped.
                try? await Task.sleep(for: .milliseconds(600))
                debugDemo = demo
            }
            #endif
        }
    }
}

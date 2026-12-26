//
//  RootView.swift
//  life-triangle
//
//  Onboarding gate + navigation root (spec §22 Screen 1). Earthquake Mode is
//  presented from here so it can cover any screen — including onboarding —
//  the moment it's requested. New users see SafeZone Pro once between
//  onboarding and Home, as a screen of its own rather than a sheet, so
//  Earthquake Mode never has to wait for it to close.
//

import SwiftData
import SwiftUI

struct RootView: View {
    @AppStorage(StorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @Environment(AppState.self) private var appState
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var proStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingWelcomeOffer = false
    #if DEBUG
    /// Opens a demo room in the simulator straight away (`-debugQuakeDemo bedroom`), for screenshots.
    @State private var debugDemo: DemoRoom?
    /// Opens the SafeZone Pro screen straight away (`-debugPaywall testedRoom`), for screenshots.
    @State private var debugPaywall: ProPaywallEntry?
    #endif

    var body: some View {
        @Bindable var appState = appState

        Group {
            if !hasCompletedOnboarding {
                OnboardingView(onFinish: finishOnboarding)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if isShowingWelcomeOffer {
                ProPaywallView(entry: .welcome) {
                    withAnimation(.smooth(duration: 0.6)) { isShowingWelcomeOffer = false }
                }
                .transition(.opacity)
            } else {
                MainTabView()
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 1.04)), removal: .opacity))
            }
        }
        #if DEBUG
        .fullScreenCover(item: $debugDemo) { demo in
            QuakeLabView(source: .demo(demo))
        }
        .sheet(item: $debugPaywall) { ProPaywallView(entry: $0) }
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
            if let name = UserDefaults.standard.string(forKey: LaunchArgument.debugPaywall) {
                try? await Task.sleep(for: .milliseconds(600))
                let room = try? modelContext.fetch(FetchDescriptor<ScannedSpace>()).first
                debugPaywall = switch name {
                case "welcome": .welcome
                case "testedRoom": .testedRoom
                case "lockedRoom": .lockedRoom(id: room?.id ?? UUID(), name: room?.name ?? String(localized: "Kitchen"))
                default: .general
                }
            }
            #endif
        }
        .onOpenURL { url in
            // An event's App Store card. Anything else just opens the app.
            if let event = SeasonalEvent.event(for: url) { router.showEvent(event) }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active, hasCompletedOnboarding { ReviewPrompt.countVisit() }
        }
    }

    private func finishOnboarding() {
        // Someone who came for an event goes straight to it.
        let showsOffer = !appState.isEarthquakeModePresented && !router.isShowingEvent && ProOffer.claim(.welcome, store: proStore)
        withAnimation(.smooth(duration: 0.6)) {
            isShowingWelcomeOffer = showsOffer
            hasCompletedOnboarding = true
        }
    }
}

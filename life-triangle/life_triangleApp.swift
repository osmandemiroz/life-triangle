//
//  life_triangleApp.swift
//  life-triangle
//
//  SafeZone AR — an on-device earthquake preparedness app. No backend, no
//  account system, no network dependency for core functionality (spec §1).
//

import OSLog
import SwiftData
import SwiftUI

@main
struct life_triangleApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState.shared
    @State private var router = AppRouter()
    @State private var proStore = ProStore.shared
    @State private var emergencyPlan = EmergencyPlan.shared

    /// Nil while hosting unit tests: they create their own in-memory containers, and SwiftData
    /// doesn't support a second container for the same models in one process.
    private let modelContainer: ModelContainer? = Self.isHostingUnitTests ? nil : Self.makeModelContainer()

    init() {
        #if DEBUG
        // UI tests start from a first-launch state. (Passing preference values as launch arguments
        // would pin them for the whole run, so onboarding could never be completed.)
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.resetDefaults), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        #endif
        // SafeZone Pro is the app's only network use; unit tests never reach RevenueCat.
        if !Self.isHostingUnitTests {
            ProStore.shared.configure()
        }
    }

    var body: some Scene {
        WindowGroup {
            if let modelContainer {
                RootView()
                    .environment(appState)
                    .environment(router)
                    .environment(proStore)
                    .environment(emergencyPlan)
                    .modelContainer(modelContainer)
            }
        }
    }

    private static var isHostingUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    private static let schema = Schema([
        ScannedSpace.self,
        StoredSurface.self,
        StoredObject.self,
        UserVerification.self,
        ProtectionZone.self,
        HazardZone.self,
        ManualHazard.self,
        ManualProtectionPoint.self,
        PreparednessItem.self,
        FixItTask.self,
    ])

    /// Earthquake Mode must work even if saved rooms can't be loaded, so a storage failure falls
    /// back to a temporary in-memory store instead of crashing at launch.
    private static func makeModelContainer() -> ModelContainer {
        let inMemory = ProcessInfo.processInfo.arguments.contains(LaunchArgument.inMemoryStore)
        do {
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)])
        } catch {
            AppLog.persistence.fault("Could not open the on-disk store, using a temporary one: \(error.localizedDescription, privacy: .public)")
            do {
                return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
            } catch {
                fatalError("Could not create even an in-memory ModelContainer: \(error)")
            }
        }
    }
}

/// Launch arguments used by UI tests and screenshot automation.
enum LaunchArgument {
    static let inMemoryStore = "-inMemoryStore"
    static let sampleRoom = "-sampleRoom"
    static let resetDefaults = "-resetDefaults"
    /// DEBUG: opens a demo room in the earthquake simulator at launch (value: `bedroom` or `livingRoom`).
    static let debugQuakeDemo = "debugQuakeDemo"
    /// DEBUG: treats SafeZone Pro as bought, without contacting RevenueCat (for screenshots).
    static let proUnlocked = "-proUnlocked"
    /// DEBUG: with `-proUnlocked`, a yearly plan in its free trial.
    static let proTrial = "-proTrial"
    /// DEBUG: opens the SafeZone Pro screen at launch as it looks from one place in the app (value:
    /// `general`, `welcome`, `testedRoom`, or `lockedRoom`), for screenshots.
    static let debugPaywall = "debugPaywall"
    /// DEBUG: shows the SafeZone Pro plans at US prices without contacting RevenueCat (for
    /// screenshots and the App Review screenshot).
    static let proPreviewPlans = "-proPreviewPlans"
    /// DEBUG: uses the App Store sandbox instead of RevenueCat's Test Store.
    static let revenueCatAppStore = "-revenueCatAppStore"
    /// DEBUG: the App Store event started yesterday, whatever the date is (for tests and screenshots).
    static let eventRunning = "-eventRunning"
    /// DEBUG: acts as if this device had no LiDAR scanner, so rooms are drawn by hand.
    static let drawRooms = "-drawRooms"
    /// DEBUG: acts as if this device had a LiDAR scanner (the scan copy and buttons), and makes the
    /// `-sampleRoom` a scanned room — for recording App Store previews in the Simulator. A real scan
    /// still needs a LiDAR device.
    static let assumeLiDAR = "-assumeLiDAR"
}

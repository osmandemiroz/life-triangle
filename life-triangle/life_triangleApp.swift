//
//  life_triangleApp.swift
//  life-triangle
//
//  SafeZone AR — an on-device earthquake preparedness app. No backend, no
//  account system, no network dependency for core functionality (spec §1).
//

import SwiftUI
import SwiftData

@main
struct life_triangleApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ScannedSpace.self,
            StoredSurface.self,
            StoredObject.self,
            UserVerification.self,
            ProtectionZone.self,
            HazardZone.self,
            ManualHazard.self,
            ManualProtectionPoint.self,
            PreparednessItem.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(sharedModelContainer)
    }
}

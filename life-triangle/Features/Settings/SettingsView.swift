//
//  SettingsView.swift
//  life-triangle
//

import SwiftUI

struct SettingsView: View {
    var body: some View {
        List {
            Section {
                NavigationLink(String(localized: "Privacy")) { PrivacyView() }
                NavigationLink(String(localized: "Safety Guidance & Sources")) { SourcesView() }
            }
            #if DEBUG
            Section(String(localized: "Developer")) {
                NavigationLink(String(localized: "Spatial Debug Mode")) { DebugSpatialView() }
            }
            #endif
            Section {
                Text(String(localized: "SafeZone AR evaluates visible room geometry and objects. It cannot assess a building's structural integrity or predict earthquake damage."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(String(localized: "Settings"))
    }
}

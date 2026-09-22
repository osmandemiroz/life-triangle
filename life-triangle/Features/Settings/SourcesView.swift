//
//  SourcesView.swift
//  life-triangle
//
//  Spec §32 — permanent, transparent sourcing for the app's behavioral
//  guidance. No implied endorsement.
//

import SwiftUI

struct SourcesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(String(localized: "SafeZone AR's behavioral guidance is informed by publicly available preparedness guidance from:"))
                    .font(.body)

                sourceRow("AFAD", String(localized: "Disaster and Emergency Management Presidency of Türkiye"))
                sourceRow("FEMA", String(localized: "Federal Emergency Management Agency"))
                sourceRow(String(localized: "American Red Cross"), String(localized: "Earthquake safety guidance"))
                sourceRow(String(localized: "Earthquake Country Alliance"), String(localized: "Drop, Cover, and Hold On"))

                Divider()

                Text(String(localized: "About the \"Triangle of Life\""))
                    .font(.headline)
                Text(String(localized: "Guidance around the popular \"Triangle of Life\" concept varies among safety organizations. SafeZone AR does not attempt to predict collapse voids or guarantee survival in any location. Its spatial analysis focuses only on observable indoor hazards — windows, tall furniture, and similar — and on established protective behaviors."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(String(localized: "This app is not endorsed by any of the organizations listed above."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "Safety Guidance & Sources"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sourceRow(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: "book.closed.fill").foregroundStyle(Color.safeEmerald)
            VStack(alignment: .leading) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

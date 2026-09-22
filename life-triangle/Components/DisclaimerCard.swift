//
//  DisclaimerCard.swift
//  life-triangle
//
//  Reusable "not a structural assessment" reminder (spec §2, §40) — plain,
//  readable, not frightening legal boilerplate.
//

import SwiftUI

struct DisclaimerCard: View {
    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(String(localized: "Not a Structural Assessment"), systemImage: "info.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.safeAmber)
                Text(String(localized: "This app cannot predict building collapse or guarantee a safe location. It evaluates visible room hazards and established protective behaviors only."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

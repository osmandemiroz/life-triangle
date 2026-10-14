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
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.title3)
                .foregroundStyle(Color.safeAmber)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Not a Structural Assessment"))
                    .font(.subheadline.weight(.semibold))
                Text(String(localized: "This app cannot predict building collapse or guarantee a safe location. It evaluates visible room hazards and established protective behaviors only."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.safeAmber.opacity(0.09), in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

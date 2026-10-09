//
//  HazardBadge.swift
//  life-triangle
//
//  A hazard band at a glance. Every band has its own shape and word as well
//  as its color, so the meaning never depends on color alone.
//

import SwiftUI

struct HazardBadge: View {
    let band: HazardBand
    var score: Int?
    var prominent = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: band.symbolName)
                .accessibilityHidden(true)
            Text(band.displayName)
            if let score {
                Text(score, format: .number)
                    .monospacedDigit()
                    .opacity(0.8)
            }
        }
        .font(prominent ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
        .foregroundStyle(band.tintColor)
        .padding(.horizontal, prominent ? 10 : 8)
        .padding(.vertical, prominent ? 5 : 3)
        .background(band.tintColor.opacity(0.14), in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if let score {
            return String(localized: "\(band.displayName) hazard, \(score) out of 100")
        }
        return String(localized: "\(band.displayName) hazard")
    }
}

/// The share of a room's objects in each band, as one segmented bar.
struct HazardBandBar: View {
    let counts: [HazardBand: Int]

    var body: some View {
        let total = max(counts.values.reduce(0, +), 1)
        GeometryReader { proxy in
            HStack(spacing: 3) {
                ForEach(HazardBand.allCases, id: \.self) { band in
                    let count = counts[band] ?? 0
                    if count > 0 {
                        Capsule()
                            .fill(band.tintColor)
                            .frame(width: max((proxy.size.width - 9) * CGFloat(count) / CGFloat(total), 6))
                    }
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

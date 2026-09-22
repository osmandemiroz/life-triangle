//
//  ZoneBadge.swift
//  life-triangle
//
//  Color-independent zone/tier badge: relies on an SF Symbol as well as
//  color, per spec §30 accessibility requirements.
//

import SwiftUI

extension Color {
    static let safeEmerald = Color(red: 0.16, green: 0.78, blue: 0.55)
    static let safeAmber = Color(red: 0.95, green: 0.68, blue: 0.20)
    static let safeRed = Color(red: 0.90, green: 0.28, blue: 0.24)
    static let appGraphite = Color(red: 0.09, green: 0.11, blue: 0.14)
    static let appNavy = Color(red: 0.05, green: 0.08, blue: 0.14)
}

extension SafetyTier {
    var tintColor: Color {
        switch self {
        case .recommended: return .safeEmerald
        case .potential, .needsReview: return .safeAmber
        case .avoid: return .safeRed
        }
    }
}

struct ZoneBadge: View {
    let tier: SafetyTier

    var body: some View {
        Label(tier.displayName, systemImage: tier.symbolName)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tier.tintColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tier.tintColor.opacity(0.15), in: Capsule())
            .accessibilityLabel(tier.displayName)
    }
}

//
//  ZoneBadge.swift
//  life-triangle
//
//  Color-independent zone/tier badge: relies on an SF Symbol as well as
//  color, per spec §30 accessibility requirements.
//

import SwiftUI

struct ZoneBadge: View {
    let tier: SafetyTier

    var body: some View {
        Label(tier.displayName, systemImage: tier.symbolName)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tier.tintColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tier.tintColor.opacity(0.15), in: .capsule)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tier.displayName)
    }
}

/// A small numbered circle linking a spot on the floor plan to its row in a list.
struct ZoneNumberBadge: View {
    let number: Int
    let tint: Color
    var size: CGFloat = 26

    var body: some View {
        Text(number, format: .number)
            .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint, in: .circle)
            .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

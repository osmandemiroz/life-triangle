//
//  SafetyCard.swift
//  life-triangle
//
//  Shared rounded card container used throughout the app (spec §39: large
//  rounded cards, native iOS spacing).
//

import SwiftUI

struct SafetyCard<Content: View>: View {
    var title: String?
    var systemImage: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(spacing: 10) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.brandOrange)
                            .frame(width: 30, height: 30)
                            .background(Color.brandOrange.opacity(0.12), in: .circle)
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .font(.headline)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .cardSurface()
    }
}

/// A section title above a group of cards, with an optional count or "See all" link.
struct SectionTitle: View {
    let title: String
    var trailing: String?
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                        Image(systemName: "arrow.forward").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } else if let trailing {
                Text(trailing)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Color.surfaceMuted, in: .capsule)
            }
        }
        .padding(.top, 10)
    }
}

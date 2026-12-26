//
//  ProPlanPicker.swift
//  life-triangle
//
//  The plan choice on the SafeZone Pro screen: who it's for (just me or the
//  whole family), then annual, monthly, or lifetime. The three plans are
//  tiles directly above the purchase button, so the price and the button are
//  always on screen together; at accessibility text sizes they become rows
//  in the scrolling content instead. Annual comes first, is chosen by
//  default, and carries the savings.
//

import SwiftUI
import UIKit

/// What the picker shows for one plan.
private struct PlanOffer: Identifiable {
    let plan: ProPlan
    let savings: Double?

    var id: String { plan.id }

    static func offers(from plans: [ProPlan], for audience: ProPlan.Audience) -> [PlanOffer] {
        let monthly = plans.first { $0.audience == audience && $0.term == .monthly }
        return ProPlan.Term.allCases.compactMap { term in
            plans.first { $0.audience == audience && $0.term == term }
                .map { PlanOffer(plan: $0, savings: $0.savings(comparedTo: monthly)) }
        }
    }

    var unit: String {
        switch plan.term {
        case .annual: String(localized: "per year")
        case .monthly: String(localized: "per month")
        case .lifetime: String(localized: "one time")
        }
    }

    var savingsText: String? {
        savings.map { String(localized: "Save \($0.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down)))") }
    }
}

// MARK: - Tiles

/// The plans side by side, for the panel above the purchase button.
struct ProPlanTiles: View {
    let plans: [ProPlan]
    let audience: ProPlan.Audience
    @Binding var term: ProPlan.Term

    var body: some View {
        HStack(spacing: 8) {
            ForEach(PlanOffer.offers(from: plans, for: audience)) { offer in
                PlanTile(offer: offer, isSelected: offer.plan.term == term) {
                    withAnimation(.snappy(duration: 0.22)) { term = offer.plan.term }
                }
            }
        }
        // The tiles share the tallest one's height, and none of the room the panel offers beyond it.
        .fixedSize(horizontal: false, vertical: true)
        .sensoryFeedback(.selection, trigger: term)
    }
}

/// One plan: its name, its price in full, and how often that's charged. The savings sit on the
/// tile's top edge.
private struct PlanTile: View {
    let offer: PlanOffer
    let isSelected: Bool
    let action: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(offer.plan.term.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline)
                        .foregroundStyle(isSelected ? Color.ink : Color.secondary.opacity(0.45))
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 6)
                Text(offer.plan.price)
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(offer.unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 11)
            .padding(.top, 14)
            .padding(.bottom, 11)
            .frame(maxWidth: .infinity, minHeight: 88, maxHeight: .infinity, alignment: .leading)
            .background(isSelected ? Color.cardBackground : Color.surfaceMuted.opacity(0.6), in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Color.ink : Color.hairline, lineWidth: isSelected ? 2 : 1)
            }
            .overlay(alignment: .top) {
                if let savings = offer.savingsText {
                    Text(savings)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.onInk)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 20)
                        .background(Color.ink, in: .capsule)
                        .fixedSize()
                        // No height of its own, so it's centered on the edge.
                        .frame(height: 0)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(offer.plan.term.title)
        .accessibilityValue([offer.plan.price, offer.unit, offer.savingsText].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pro.plan.\(offer.id)")
    }
}

// MARK: - Rows

/// The plans as full-width rows, for accessibility text sizes.
struct ProPlanRows: View {
    let plans: [ProPlan]
    let audience: ProPlan.Audience
    @Binding var term: ProPlan.Term

    var body: some View {
        VStack(spacing: 8) {
            ForEach(PlanOffer.offers(from: plans, for: audience)) { offer in
                PlanRow(offer: offer, isSelected: offer.plan.term == term) {
                    withAnimation(.snappy(duration: 0.22)) { term = offer.plan.term }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: term)
    }
}

private struct PlanRow: View {
    let offer: PlanOffer
    let isSelected: Bool
    let action: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.ink : Color.secondary.opacity(0.45))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(offer.plan.term.title)
                        .font(.headline)
                    Text(offer.plan.price)
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text(offer.unit)
                        .foregroundStyle(.secondary)
                    if let savings = offer.savingsText {
                        Text(savings)
                            .fontWeight(.semibold)
                    }
                }
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground, in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Color.ink : Color.hairline, lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pro.plan.\(offer.id)")
    }
}

// MARK: - Audience

/// "Just Me" or "Family", as a two-part capsule with a line about what that means.
struct ProAudiencePicker: View {
    @Binding var audience: ProPlan.Audience

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AudienceToggle(audience: $audience)
            Label {
                Text(audience == .family
                     ? String(localized: "Share Pro with up to 5 family members.")
                     : String(localized: "For you, on every device with your Apple Account."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            } icon: {
                Image(systemName: audience == .family ? "person.3.fill" : "person.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            .animation(.snappy(duration: 0.22), value: audience)
        }
    }
}

private struct AudienceToggle: View {
    @Binding var audience: ProPlan.Audience
    @Namespace private var selection

    /// White on the light track; a lighter gray than the track in dark mode, like a system segment.
    private static let selectedFill = Color(light: .white, dark: UIColor(white: 0.30, alpha: 1))

    var body: some View {
        HStack(spacing: 4) {
            segment(.individual, title: String(localized: "Just Me"), systemImage: "person.fill")
            segment(.family, title: String(localized: "Family"), systemImage: "person.3.fill")
        }
        .padding(4)
        .background(Color.surfaceMuted, in: .capsule)
    }

    private func segment(_ value: ProPlan.Audience, title: String, systemImage: String) -> some View {
        let isSelected = audience == value
        return Button {
            withAnimation(.snappy(duration: 0.25)) { audience = value }
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(Self.selectedFill)
                            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                            .matchedGeometryEffect(id: "selected", in: selection)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(value == .family ? "pro.audience.family" : "pro.audience.individual")
    }
}

#if DEBUG
#Preview("Plans") {
    @Previewable @State var audience = ProPlan.Audience.individual
    @Previewable @State var term = ProPlan.Term.annual
    VStack(spacing: 24) {
        ProAudiencePicker(audience: $audience)
        ProPlanTiles(plans: ProPlan.previews, audience: audience, term: $term)
        ProPlanRows(plans: ProPlan.previews, audience: audience, term: $term)
    }
    .padding()
    .background(Color.screenBackground)
}
#endif

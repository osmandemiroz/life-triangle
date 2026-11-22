//
//  ProPlanPicker.swift
//  life-triangle
//
//  The plan choice on the SafeZone Pro screen: who it's for (just me or the
//  whole family), then annual, monthly, or lifetime. Annual comes first and
//  is chosen by default; it carries the savings and, for new subscribers,
//  the free trial.
//

import SwiftUI
import UIKit

struct ProPlanPicker: View {
    let plans: [ProPlan]
    let trialEligibleProductIDs: Set<String>
    @Binding var audience: ProPlan.Audience
    @Binding var term: ProPlan.Term

    private var audiences: [ProPlan.Audience] {
        ProPlan.Audience.allCases.filter { audience in plans.contains { $0.audience == audience } }
    }

    private var shownPlans: [ProPlan] {
        ProPlan.Term.allCases.compactMap { term in
            plans.first { $0.audience == audience && $0.term == term }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if audiences.count > 1 {
                AudienceToggle(audience: $audience)
                audienceNote
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
            }
            VStack(spacing: 8) {
                ForEach(shownPlans) { plan in
                    PlanRow(
                        plan: plan,
                        savings: plan.savings(comparedTo: plans.first { $0.audience == plan.audience && $0.term == .monthly }),
                        trialDuration: trialEligibleProductIDs.contains(plan.productID)
                            ? plan.freeTrialDuration
                            : nil,
                        isSelected: plan.term == term
                    ) {
                        withAnimation(.snappy(duration: 0.22)) { term = plan.term }
                    }
                }
            }
        }
    }

    private var audienceNote: some View {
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
                .foregroundStyle(Color.brandOrangeText)
        }
        .animation(.snappy(duration: 0.22), value: audience)
    }
}

// MARK: - Audience

/// "Just Me" or "Family", as a two-part capsule.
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

// MARK: - Plan row

/// One plan: a radio mark, its name with any savings or trial, how it's billed, and the price.
private struct PlanRow: View {
    let plan: ProPlan
    let savings: Double?
    /// The free trial this person can start, e.g. "7 days".
    let trialDuration: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.actionOrange : Color.secondary.opacity(0.45))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            title
                            chips
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            title
                            HStack(spacing: 6) { chips }
                        }
                    }
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(plan.price)
                        .font(.headline)
                        .monospacedDigit()
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground, in: .rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Color.actionOrange : Color.hairline, lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(.rect(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pro.plan.\(plan.id)")
    }

    private var title: some View {
        Text(plan.term.title)
            .font(.body.weight(.semibold))
            .lineLimit(1)
    }

    @ViewBuilder
    private var chips: some View {
        if let savings {
            TagChip(
                text: String(localized: "Save \(savings.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down)))"),
                tint: .brandOrangeText
            )
            .fixedSize()
        }
        if let trialDuration {
            TagChip(text: String(localized: "\(trialDuration) free"), tint: .safeEmerald)
                .fixedSize()
        }
    }

    private var detail: String {
        switch plan.term {
        case .annual:
            plan.pricePerMonth.map { String(localized: "\($0)/month, billed yearly") } ?? String(localized: "Billed yearly")
        case .monthly:
            String(localized: "Billed monthly")
        case .lifetime:
            String(localized: "Pay once, keep it forever")
        }
    }

    private var unit: String {
        switch plan.term {
        case .annual: String(localized: "per year")
        case .monthly: String(localized: "per month")
        case .lifetime: String(localized: "one time")
        }
    }
}

#if DEBUG
#Preview("Plan picker") {
    @Previewable @State var audience = ProPlan.Audience.individual
    @Previewable @State var term = ProPlan.Term.annual
    ProPlanPicker(
        plans: ProPlan.previews,
        trialEligibleProductIDs: ["safezone_pro_annual", "safezone_family_annual"],
        audience: $audience,
        term: $term
    )
    .padding()
    .background(Color.screenBackground)
}
#endif

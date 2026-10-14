//
//  AnswerPicker.swift
//  life-triangle
//
//  Yes / No / Not Sure control for verification questions. "Not Sure" is a
//  first-class answer — the app never assumes the safer option (spec §10).
//

import SwiftUI

struct AnswerPicker: View {
    /// nil until the user has answered.
    let answer: VerificationState?
    var onAnswer: (VerificationState) -> Void

    var body: some View {
        HStack(spacing: 8) {
            option(String(localized: "Yes"), value: .confirmed, symbol: "checkmark", tint: .safeEmerald)
            option(String(localized: "No"), value: .rejected, symbol: "xmark", tint: .safeRed)
            option(String(localized: "Not Sure"), value: .unknown, symbol: "questionmark", tint: .safeAmber)
        }
        .sensoryFeedback(.selection, trigger: answer)
    }

    /// Fills dark enough for white text, matching each answer's meaning.
    private func fill(for value: VerificationState) -> Color {
        switch value {
        case .confirmed: return .actionGreen
        case .rejected: return .actionRed
        default: return .actionAmber
        }
    }

    private func option(_ title: String, value: VerificationState, symbol: String, tint: Color) -> some View {
        let isSelected = answer == value
        return Button {
            withAnimation(.lively) { onAnswer(value) }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(isSelected ? .white : Color.primary)
                .background(isSelected ? fill(for: value) : Color.surfaceMuted, in: .capsule)
                .overlay {
                    if !isSelected { Capsule().strokeBorder(tint.opacity(0.35), lineWidth: 1) }
                }
                .scaleEffect(isSelected ? 1 : 0.98)
                .contentShape(.capsule)
        }
        .buttonStyle(.card)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

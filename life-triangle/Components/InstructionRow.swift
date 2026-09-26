//
//  InstructionRow.swift
//  life-triangle
//
//  Building blocks for the plain-language guides: numbered steps, icon
//  bullets, and a compact tip callout.
//

import SwiftUI

/// A numbered step: "1  Scan the room — Walk slowly along the walls…"
struct NumberedStepRow: View {
    let number: Int
    let title: String
    let detail: String
    var tint: Color = .safeEmerald

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number, format: .number)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// An SF Symbol bullet with a title and optional detail.
struct IconBulletRow: View {
    let systemImage: String
    let title: String
    var detail: String?
    var tint: Color = .safeEmerald

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A protective-action pictogram beside an optional title and detail. Stacks vertically at
/// accessibility text sizes so the text keeps the full width.
struct PictogramRow: View {
    let action: ProtectiveAction
    var title: String?
    var detail: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))

        layout {
            ProtectiveActionPictogram(action: action)
                .frame(width: 76, height: 76)
                .padding(4)
                .background(Color.screenBackground, in: .rect(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                if let title {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A highlighted tip, e.g. "Tip: Turn on the lights before scanning."
struct TipCallout: View {
    let text: String
    var systemImage: String = "lightbulb.fill"
    var tint: Color = .safeBlue

    var body: some View {
        Label {
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.12), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

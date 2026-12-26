//
//  ProComparison.swift
//  life-triangle
//
//  What's free and what SafeZone Pro adds, side by side. The simulator, the
//  fix-it plan, and the PDF report come first because that's what changes;
//  the safety features that are free for everyone close the table.
//

import SwiftUI

struct ProComparison: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var freeWidth: CGFloat = 62
    @ScaledMetric(relativeTo: .caption) private var proWidth: CGFloat = 90

    private struct Row: Identifiable {
        let id: Int
        let title: String
        /// True when the free version covers one room and Pro covers all of them; false when the
        /// feature is free everywhere.
        let isExtendedByPro: Bool
    }

    private var rows: [Row] {
        [
            Row(id: 0, title: String(localized: "Earthquake simulator"), isExtendedByPro: true),
            Row(id: 1, title: String(localized: "Fix-it plan, worst hazard first"), isExtendedByPro: true),
            Row(id: 2, title: String(localized: "PDF report to share"), isExtendedByPro: true),
            Row(id: 3, title: String(localized: "Protection spots in every room"), isExtendedByPro: false),
            Row(id: 4, title: String(localized: "Earthquake Mode, drill, and guides"), isExtendedByPro: false),
        ]
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(rows) { stackedRow($0) }
                }
                .padding(16)
            } else {
                VStack(spacing: 0) {
                    header
                    ForEach(rows) { row in
                        Rectangle().fill(Color.hairline).frame(height: 1)
                        tableRow(row)
                    }
                }
                // One tint behind the whole Pro column.
                .background(alignment: .trailing) {
                    Rectangle()
                        .fill(Color.surfaceMuted.opacity(0.7))
                        .frame(width: proWidth)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: .rect(cornerRadius: 22, style: .continuous))
        .clipShape(.rect(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline, lineWidth: 0.5)
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Text(String(localized: "Free"))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: freeWidth)
            Text(String(localized: "Pro"))
                .foregroundStyle(Color.onInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Color.ink, in: .capsule)
                .frame(width: proWidth)
                .padding(.vertical, 9)
        }
        .font(.caption.weight(.bold))
        .accessibilityHidden(true)
    }

    private func tableRow(_ row: Row) -> some View {
        HStack(spacing: 0) {
            Text(row.title)
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 16)
                .padding(.trailing, 6)
                .padding(.vertical, 12)
            freeCell(row)
                .frame(width: freeWidth)
            proCell(row)
                .frame(width: proWidth)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.title)
        .accessibilityValue(spokenValue(row))
    }

    @ViewBuilder
    private func freeCell(_ row: Row) -> some View {
        if row.isExtendedByPro {
            Text(String(localized: "1 room"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
        } else {
            check
        }
    }

    @ViewBuilder
    private func proCell(_ row: Row) -> some View {
        if row.isExtendedByPro {
            Text(String(localized: "Every room"))
                .font(.caption.weight(.bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 4)
        } else {
            check
        }
    }

    private var check: some View {
        Image(systemName: "checkmark")
            .font(.footnote.weight(.heavy))
            .foregroundStyle(Color.safeEmerald)
    }

    /// At accessibility text sizes there's no room for columns, so each row spells itself out.
    private func stackedRow(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.title)
                .font(.headline)
            Text(spokenValue(row))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func spokenValue(_ row: Row) -> String {
        row.isExtendedByPro
            ? String(localized: "Free for one room. With Pro, every room.")
            : String(localized: "Free for everyone")
    }
}

#Preview {
    ProComparison()
        .padding()
        .background(Color.screenBackground)
}

//
//  RoomReviewView.swift
//  life-triangle
//
//  Spec §22 Screen 4 — the scanned room as a 2D plan or 3D dollhouse, plus
//  the detected object list. Users fix anything recognized wrongly before
//  it feeds the safety analysis.
//

import SwiftData
import SwiftUI

struct RoomReviewView: View {
    @Bindable var space: ScannedSpace
    @Environment(AppRouter.self) private var router
    @State private var selectedObject: StoredObject?
    @State private var viewMode: ViewMode?

    private enum ViewMode: Hashable {
        case compare, model, plan

        var title: String {
            switch self {
            case .compare: return String(localized: "Photo vs 3D")
            case .model: return String(localized: "3D Model")
            case .plan: return String(localized: "Floor Plan")
            }
        }
    }

    private var hasPhoto: Bool { space.coverPhotoData != nil && space.coverPhotoPose != nil }
    private var modes: [ViewMode] { hasPhoto ? [.compare, .model, .plan] : [.model, .plan] }

    var body: some View {
        let mode = viewMode ?? modes[0]

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                let intro = space.isDrawnByHand
                    ? String(localized: "Here's the room you drew. Tap anything to change what it is. Forgot something heavy? Add it as a hazard in the next step.")
                    : String(localized: "Make sure the furniture was recognized correctly. Tap anything that's wrong to fix it.")
                if router.isInScanFlow(space) {
                    FlowStepHeader(step: .review, title: space.isDrawnByHand ? String(localized: "Check your room") : nil, subtitle: intro)
                } else {
                    Text(intro)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !space.isDrawnByHand && space.scanQuality.suggestsRescan {
                    rescanCard
                }

                VStack(spacing: 12) {
                    ChipPicker(options: modes, selection: Binding(get: { mode }, set: { viewMode = $0 }), style: .segmented) { $0.title }
                        .accessibilityLabel(String(localized: "View"))

                    Group {
                        switch mode {
                        case .compare:
                            if let photo = space.coverPhotoData, let pose = space.coverPhotoPose {
                                RoomPhotoComparisonView(input: space.quakeInput(), photo: photo, pose: pose)
                            }
                        case .plan:
                            FloorPlanView(content: FloorPlanContent(space: space), showsZones: false)
                                .frame(height: 300)
                                .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                        case .model:
                            RoomDollhouseView(input: space.quakeInput())
                                .frame(height: 320)
                                .background(
                                    LinearGradient(colors: [.stageBackgroundTop, .stageBackgroundBottom], startPoint: .top, endPoint: .bottom),
                                    in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous)
                                )
                                .clipShape(.rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                                .overlay(alignment: .bottom) {
                                    Label(String(localized: "Drag to rotate"), systemImage: "hand.draw")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .glassSurface(in: .capsule)
                                        .padding(10)
                                }
                        }
                    }
                    .id(mode)
                    .transition(.blurReplace)
                }
                .animation(.lively, value: mode)
                .cardSurface(padding: 10)

                MeasuredColorsCard(space: space)

                HStack(spacing: 10) {
                    if space.isDrawnByHand {
                        summaryStat(String(localized: "Source"), space.sourceLabel, symbol: "pencil.and.ruler")
                    } else {
                        summaryStat(String(localized: "Quality"), space.scanQuality.displayName, symbol: "checkmark.seal")
                    }
                    summaryStat(String(localized: "Walls"), space.sortedWalls.count.formatted(), symbol: "square.split.2x1")
                    summaryStat(String(localized: "Objects"), space.objects.count.formatted(), symbol: "sofa")
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(String(localized: "Scan Summary"))

                SectionTitle(title: space.isDrawnByHand ? String(localized: "Furniture") : String(localized: "Detected Objects"), trailing: space.objects.isEmpty ? nil : space.objects.count.formatted())

                if space.objects.isEmpty {
                    Text(String(localized: "No furniture was recognized. That's fine for an empty room — otherwise, try scanning again more slowly."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(space.objects.sorted { $0.category.displayName < $1.category.displayName }.enumerated()), id: \.element.id) { index, object in
                        Button {
                            selectedObject = object
                        } label: {
                            ObjectRow(object: object)
                        }
                        .buttonStyle(.card)
                        .reveal(index)
                    }
                }

                Button {
                    router.showVerify(for: space)
                } label: {
                    Label(String(localized: "Looks Right — Continue"), systemImage: "arrow.forward")
                        .labelStyle(TrailingIconLabelStyle())
                }
                .buttonStyle(.pill(.primary))
                .padding(.top, 8)
                .accessibilityIdentifier("review.continue")
            }
            .screenContent()
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(space.name, subtitle: space.isDrawnByHand ? String(localized: "Review the drawing") : String(localized: "Review the scan"))
        .sheet(item: $selectedObject) { object in
            ObjectDetailView(space: space, object: object)
        }
    }

    private var rescanCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(String(localized: "This scan captured only part of the room"), systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Color.safeAmber)
            Text(String(localized: "Results may miss hazards. For a better map, scan again and walk along every wall."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button(String(localized: "Scan Again")) {
                router.path = [.scanSetup]
            }
            .buttonStyle(.pill(.secondary, compact: true))
        }
        .cardSurface()
    }

    private func summaryStat(_ title: String, _ value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.brandOrange)
                .accessibilityHidden(true)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .cardSurface(radius: 22, padding: 14)
        .accessibilityElement(children: .combine)
    }
}

/// Title first, icon after — for "Continue →" buttons.
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.title
            configuration.icon
        }
    }
}

private struct ObjectRow: View {
    let object: StoredObject

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                IconWell(symbol: object.category.symbolName, tint: .ink, size: 46)
                if let color = object.appearance.flatMap({ $0.body ?? $0.top ?? $0.soft ?? $0.front }) {
                    Circle()
                        .fill(color.color)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(Color.cardBackground, lineWidth: 2.5))
                        .offset(x: 3, y: 3)
                        .accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(object.category.displayName).font(.subheadline.weight(.semibold))
                Text(object.sizeDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if object.confidence == .low {
                Label(String(localized: "Check this"), systemImage: "questionmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.safeAmber)
            } else if object.userCorrectedCategory {
                Image(systemName: "pencil.circle.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(String(localized: "Corrected by you"))
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .cardSurface(radius: 22, padding: 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Opens details where you can change the type"))
    }
}

extension StoredObject {
    /// "1.2 m × 0.8 m" — enough to tell two tables apart.
    var sizeDescription: String {
        let style = Measurement<UnitLength>.FormatStyle(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
        let width = Measurement(value: Double(footprint.halfWidth * 2), unit: UnitLength.meters).formatted(style)
        let depth = Measurement(value: Double(footprint.halfDepth * 2), unit: UnitLength.meters).formatted(style)
        return "\(width) × \(depth)"
    }
}

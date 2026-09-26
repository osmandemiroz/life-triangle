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
    @State private var viewMode: ViewMode = .plan

    private enum ViewMode: Hashable {
        case plan, model
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                let intro = String(localized: "Make sure the furniture was recognized correctly. Tap anything that's wrong to fix it.")
                if router.isInScanFlow(space) {
                    FlowStepHeader(step: .review, subtitle: intro)
                } else {
                    Text(intro)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if space.scanQuality.suggestsRescan {
                    rescanCard
                }

                VStack(spacing: 10) {
                    Picker(String(localized: "View"), selection: $viewMode) {
                        Text(String(localized: "Floor Plan")).tag(ViewMode.plan)
                        Text(String(localized: "3D Model")).tag(ViewMode.model)
                    }
                    .pickerStyle(.segmented)

                    Group {
                        switch viewMode {
                        case .plan:
                            FloorPlanView(content: FloorPlanContent(space: space), showsZones: false)
                        case .model:
                            RoomDollhouseView(surfaces: space.runtimeSurfaces(), objects: space.runtimeObjects())
                                .overlay(alignment: .bottom) {
                                    Label(String(localized: "Drag to rotate"), systemImage: "hand.draw")
                                        .font(.caption)
                                        .padding(8)
                                        .background(.thinMaterial, in: .capsule)
                                        .padding(8)
                                }
                        }
                    }
                    .frame(height: 280)
                    .background(Color.cardBackground, in: .rect(cornerRadius: 20, style: .continuous))
                    .clipShape(.rect(cornerRadius: 20, style: .continuous))
                }

                SafetyCard(title: String(localized: "Scan Summary")) {
                    HStack {
                        summaryStat(String(localized: "Quality"), space.scanQuality.displayName)
                        Divider()
                        summaryStat(String(localized: "Walls"), space.sortedWalls.count.formatted())
                        Divider()
                        summaryStat(String(localized: "Objects"), space.objects.count.formatted())
                    }
                }

                SectionTitle(title: String(localized: "Detected Objects"))

                if space.objects.isEmpty {
                    Text(String(localized: "No furniture was recognized. That's fine for an empty room — otherwise, try scanning again more slowly."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(space.objects.sorted { $0.category.displayName < $1.category.displayName }) { object in
                        Button {
                            selectedObject = object
                        } label: {
                            ObjectRow(object: object)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    router.showVerify(for: space)
                } label: {
                    Text(String(localized: "Looks Right — Continue"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.actionGreen)
                .controlSize(.large)
                .padding(.top, 8)
                .accessibilityIdentifier("review.continue")
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(Color.screenBackground)
        .navigationTitle(space.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedObject) { object in
            ObjectDetailView(space: space, object: object)
        }
    }

    private var rescanCard: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 10) {
                Label(String(localized: "This scan captured only part of the room"), systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.safeAmber)
                Text(String(localized: "Results may miss hazards. For a better map, scan again and walk along every wall."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button(String(localized: "Scan Again")) {
                    router.path = [.scanSetup]
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func summaryStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).multilineTextAlignment(.center)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct ObjectRow: View {
    let object: StoredObject

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: object.category.symbolName)
                .font(.title3)
                .frame(width: 36, height: 36)
                .foregroundStyle(Color.safeBlue)
                .background(Color.safeBlue.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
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
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(12)
        .background(Color.cardBackground, in: .rect(cornerRadius: 16, style: .continuous))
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

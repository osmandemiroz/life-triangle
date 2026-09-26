//
//  VerifyHazardsView.swift
//  life-triangle
//
//  Spec §22 Screen 5 — computer vision cannot determine structural strength,
//  anchoring, or wall type, so every recommendation-relevant object is
//  explicitly confirmed here (spec §10, §13). "Not Sure" is always allowed and
//  is never upgraded to "Yes".
//

import SwiftData
import SwiftUI

struct VerifyHazardsView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @State private var markerSheet: MarkerSheet?

    var body: some View {
        let content = FloorPlanContent(space: space)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                let intro = String(localized: "Your phone can see objects but can't tell how sturdy they are. Answer what you know — choose Not Sure if you're unsure. Nothing is assumed.")
                if router.isInScanFlow(space) {
                    FlowStepHeader(step: .verify, subtitle: intro)
                } else {
                    Text(intro)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if space.totalQuestionCount > 0 {
                    progressCard
                }

                let objects = space.objectsNeedingVerification
                if objects.isEmpty {
                    TipCallout(text: String(localized: "No tables, tall furniture, or TVs were found, so there's nothing to confirm. You can still mark walls or add hazards the scan missed."), systemImage: "checkmark.circle.fill", tint: .safeEmerald)
                } else {
                    SectionTitle(title: String(localized: "Furniture"))
                    ForEach(objects) { object in
                        ObjectQuestionsCard(
                            space: space,
                            object: object,
                            planContent: content,
                            onAnswer: { question, answer in
                                RoomPersistenceService.setVerification(objectID: object.id, question: question, state: answer, in: space, context: modelContext)
                            }
                        )
                    }
                }

                wallsSection(content: content)
                markersSection

                Button {
                    router.showResults(for: space)
                } label: {
                    Text(String(localized: "See My Safety Map"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.actionGreen)
                .controlSize(.large)
                .padding(.top, 8)
                .accessibilityIdentifier("verify.seeResults")

                if space.unansweredQuestionCount > 0 {
                    Text(String(localized: "You can skip questions and come back later. Unanswered items are treated as not confirmed."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(Color.screenBackground)
        .navigationTitle(String(localized: "Verify Hazards"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $markerSheet) { sheet in
            switch sheet {
            case .hazard: AddManualHazardView(space: space, mode: .hazard)
            case .safeSpot: AddManualHazardView(space: space, mode: .protectionPoint)
            }
        }
    }

    // MARK: Progress

    private var progressCard: some View {
        let total = space.totalQuestionCount
        let answered = total - space.unansweredQuestionCount
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(String(localized: "\(answered) of \(total) answered"))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if answered == total {
                    Label(String(localized: "All done"), systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.safeEmerald)
                }
            }
            ProgressView(value: Double(answered), total: Double(max(total, 1)))
                .tint(.safeEmerald)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Walls

    @ViewBuilder
    private func wallsSection(content: FloorPlanContent) -> some View {
        let walls = space.sortedWalls
        if !walls.isEmpty {
            SectionTitle(title: String(localized: "Walls (optional)"))
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 14) {
                    Text(String(localized: "An interior wall has another room of your home on the other side. An exterior wall has the outdoors behind it and often has windows. If there's no sturdy table, the area beside an interior wall — away from windows — is the next-best place to take cover."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(walls.enumerated()), id: \.element.id) { index, wall in
                        WallCard(
                            number: index + 1,
                            wall: wall,
                            planContent: content,
                            onSelect: { state in
                                RoomPersistenceService.setInteriorWallState(surfaceID: wall.id, state: state, in: space, context: modelContext)
                            }
                        )
                    }
                }
                .padding(.top, 10)
            } label: {
                Label(String(localized: "Which walls are interior walls?"), systemImage: "square.split.bottomrightquarter")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(Color.cardBackground, in: .rect(cornerRadius: 20, style: .continuous))
        }
    }

    // MARK: Manual markers

    @ViewBuilder
    private var markersSection: some View {
        SectionTitle(title: String(localized: "Anything the scan missed?"))
        let isARAvailable = CompatibilityChecker.isWorldTrackingSupported && space.hasARAlignment
        VStack(spacing: 12) {
            Button { markerSheet = .hazard } label: {
                DashboardCard(
                    title: String(localized: "Add a Missing Hazard"),
                    subtitle: String(localized: "Mirrors, glass furniture, hanging lamps, heavy frames"),
                    symbol: "exclamationmark.triangle.fill", tint: .safeRed
                )
            }
            .buttonStyle(.plain)
            Button { markerSheet = .safeSpot } label: {
                DashboardCard(
                    title: String(localized: "Mark a Safe Spot Yourself"),
                    subtitle: String(localized: "A place you know is clear of hazards"),
                    symbol: "mappin.and.ellipse", tint: .safeEmerald
                )
            }
            .buttonStyle(.plain)
        }
        .disabled(!isARAvailable)
        .opacity(isARAvailable ? 1 : 0.5)
        if !isARAvailable {
            Text(String(localized: "Marking in AR needs a LiDAR device and a room scanned with this version of the app."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private enum MarkerSheet: String, Identifiable {
        case hazard, safeSpot
        var id: String { rawValue }
    }
}

// MARK: - Object card

private struct ObjectQuestionsCard: View {
    let space: ScannedSpace
    let object: StoredObject
    let planContent: FloorPlanContent
    var onAnswer: (VerificationQuestionKind, VerificationState) -> Void

    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    FloorPlanView(content: planContent, highlightedID: object.id, showsZones: false, showsLabels: false)
                        .frame(width: 96, height: 96)
                        .background(Color.screenBackground, in: .rect(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Label(object.category.displayName, systemImage: object.category.symbolName)
                            .font(.headline)
                        Text(object.sizeDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(String(localized: "Shown in blue on the plan"))
                            .font(.caption)
                            .foregroundStyle(Color.safeBlue)
                    }
                }

                ForEach(space.verificationQuestions(for: object), id: \.self) { question in
                    QuestionRow(
                        question: question,
                        answer: space.answer(for: object.id, question: question),
                        onAnswer: { onAnswer(question, $0) }
                    )
                }
            }
        }
    }
}

private struct QuestionRow: View {
    let question: VerificationQuestionKind
    let answer: VerificationState?
    var onAnswer: (VerificationState) -> Void
    @State private var showsHelp = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.questionText)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            AnswerPicker(answer: answer, onAnswer: onAnswer)
            DisclosureGroup(isExpanded: $showsHelp) {
                Text(question.helpText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            } label: {
                Text(String(localized: "How do I check?"))
                    .font(.footnote.weight(.medium))
            }
            .tint(.safeBlue)
        }
    }
}

// MARK: - Wall card

private struct WallCard: View {
    let number: Int
    let wall: StoredSurface
    let planContent: FloorPlanContent
    var onSelect: (InteriorWallState) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            FloorPlanView(content: planContent, highlightedID: wall.id, showsZones: false, showsLabels: false)
                .frame(width: 84, height: 84)
                .background(Color.screenBackground, in: .rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "Wall \(number)"))
                    .font(.subheadline.weight(.semibold))
                Text(Measurement(value: Double(wall.footprint.halfWidth * 2), unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(1)))))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker(String(localized: "Wall type"), selection: Binding(get: { wall.interiorState }, set: onSelect)) {
                    Text(String(localized: "Interior")).tag(InteriorWallState.confirmedInterior)
                    Text(String(localized: "Exterior")).tag(InteriorWallState.confirmedExterior)
                    Text(String(localized: "Not Sure")).tag(InteriorWallState.unknown)
                }
                .pickerStyle(.segmented)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Wall \(number)"))
    }
}

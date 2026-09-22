//
//  VerifyHazardsView.swift
//  life-triangle
//
//  Spec §22 Screen 5 — computer vision cannot determine structural strength,
//  so every recommendation-relevant object is explicitly confirmed here
//  (spec §10).
//

import SwiftData
import SwiftUI

struct VerifyHazardsView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @State private var showAddHazard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if tableObjects.isEmpty, tallFurnitureObjects.isEmpty, televisionObjects.isEmpty {
                    Text(String(localized: "No objects need verification. You can still add a hazard RoomPlan may have missed."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                ForEach(tableObjects) { object in
                    VerificationCard(
                        title: String(localized: "Table detected"),
                        subtitle: VerificationQuestionKind.sturdyTable.questionText,
                        state: state(for: object.id, question: .sturdyTable)
                    ) { answer in set(object.id, .sturdyTable, answer) }

                    VerificationCard(
                        title: String(localized: "Table detected"),
                        subtitle: VerificationQuestionKind.notGlassOrFolding.questionText,
                        state: state(for: object.id, question: .notGlassOrFolding)
                    ) { answer in set(object.id, .notGlassOrFolding, answer) }
                }

                ForEach(tallFurnitureObjects) { object in
                    VerificationCard(
                        title: String(localized: "\(object.category.displayName) detected"),
                        subtitle: VerificationQuestionKind.furnitureAnchored.questionText,
                        state: state(for: object.id, question: .furnitureAnchored)
                    ) { answer in set(object.id, .furnitureAnchored, answer) }
                }

                ForEach(televisionObjects) { object in
                    VerificationCard(
                        title: String(localized: "Television detected"),
                        subtitle: VerificationQuestionKind.televisionMounted.questionText,
                        state: state(for: object.id, question: .televisionMounted)
                    ) { answer in set(object.id, .televisionMounted, answer) }
                }

                Button {
                    showAddHazard = true
                } label: {
                    Label(String(localized: "Add Missing Hazard"), systemImage: "plus.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                NavigationLink {
                    SafetyAnalysisView(space: space)
                } label: {
                    Text(String(localized: "Analyze Safety"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.safeEmerald)
                .controlSize(.large)
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "Verify Hazards"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddHazard) {
            AddManualHazardView(space: space)
        }
    }

    private var tableObjects: [StoredObject] { space.objects.filter { $0.category == .table } }
    private var tallFurnitureObjects: [StoredObject] { space.objects.filter { $0.category.isPotentialTippingHazard } }
    private var televisionObjects: [StoredObject] { space.objects.filter { $0.category == .television } }

    private func state(for objectID: UUID, question: VerificationQuestionKind) -> VerificationState {
        space.verifications.first { $0.objectID == objectID && $0.questionKind == question }?.state ?? .unknown
    }

    private func set(_ objectID: UUID, _ question: VerificationQuestionKind, _ answer: VerificationState) {
        RoomPersistenceService.setVerification(objectID: objectID, question: question, state: answer, in: space, context: modelContext)
    }
}

private struct VerificationCard: View {
    let title: String
    let subtitle: String
    let state: VerificationState
    var onAnswer: (VerificationState) -> Void

    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.subheadline).foregroundStyle(.secondary)
                Text(subtitle).font(.headline)
                HStack(spacing: 10) {
                    answerButton(String(localized: "Yes"), .confirmed)
                    answerButton(String(localized: "No"), .rejected)
                    answerButton(String(localized: "Not Sure"), .unknown)
                }
            }
        }
    }

    private func answerButton(_ title: String, _ value: VerificationState) -> some View {
        Button(title) { onAnswer(value) }
            .buttonStyle(.bordered)
            .tint(state == value ? Color.safeEmerald : Color.gray)
    }
}

//
//  VerificationModels.swift
//  life-triangle
//
//  Computer vision cannot determine structural strength, anchoring, or wall
//  type — these are always resolved by explicit user confirmation, never
//  inferred silently. See spec §10, §13.
//

import Foundation
import SwiftData

/// The outcome of asking the user a yes/no/not-sure verification question.
nonisolated enum VerificationState: String, Codable, CaseIterable, Hashable, Sendable {
    case unknown
    case confirmed
    case rejected
}

/// The kinds of verification questions the Verify Hazards screen can ask.
nonisolated enum VerificationQuestionKind: String, Codable, CaseIterable, Hashable, Sendable {
    case sturdyTable
    case notGlassOrFolding
    case furnitureAnchored
    case televisionMounted
    case mirrorFixed

    var questionText: String {
        switch self {
        case .sturdyTable: return String(localized: "Is this table sturdy?")
        case .notGlassOrFolding: return String(localized: "Is it made primarily from glass, or is it folding/unstable?")
        case .furnitureAnchored: return String(localized: "Is this furniture anchored to the wall?")
        case .televisionMounted: return String(localized: "Is this television securely wall-mounted?")
        case .mirrorFixed: return String(localized: "Is this glass or mirror securely fixed?")
        }
    }
}

/// Whether a wall separates two interior spaces (spec §13). Never assumed — only
/// confirmed by the user or inferred when two scanned rooms clearly share the wall.
nonisolated enum InteriorWallState: String, Codable, CaseIterable, Hashable, Sendable {
    case confirmedInterior
    case confirmedExterior
    case unknown
}

/// Persisted answer to one verification question about one detected object.
@Model
final class UserVerification {
    var id: UUID
    var objectID: UUID
    var questionKind: VerificationQuestionKind
    var state: VerificationState
    var updatedAt: Date

    var scannedSpace: ScannedSpace?

    init(objectID: UUID, questionKind: VerificationQuestionKind, state: VerificationState = .unknown) {
        self.id = UUID()
        self.objectID = objectID
        self.questionKind = questionKind
        self.state = state
        self.updatedAt = .now
    }
}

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
///
/// Every question is phrased so that **"Yes" (`.confirmed`) is the safer answer**. The Safety
/// engine relies on that polarity — e.g. `.notGlassOrFolding == .confirmed` means the table is
/// solid — so a question must never be reworded in a way that flips it.
nonisolated enum VerificationQuestionKind: String, Codable, CaseIterable, Hashable, Sendable {
    case sturdyTable
    case notGlassOrFolding
    case furnitureAnchored
    case televisionMounted
    case mirrorFixed

    var questionText: String {
        switch self {
        case .sturdyTable: return String(localized: "Is this table sturdy?")
        case .notGlassOrFolding: return String(localized: "Is it solid — not glass and not a folding table?")
        case .furnitureAnchored: return String(localized: "Is this furniture anchored to the wall?")
        case .televisionMounted: return String(localized: "Is this television securely wall-mounted?")
        case .mirrorFixed: return String(localized: "Is this glass or mirror securely fixed?")
        }
    }

    /// Plain-language advice on how to answer, for people who have never thought about it before.
    var helpText: String {
        switch self {
        case .sturdyTable:
            return String(localized: "Press down on the top and give it a firm shake. A sturdy table doesn't wobble and could hold your weight — like a solid wood or metal dining table or desk.")
        case .notGlassOrFolding:
            return String(localized: "Glass tops can shatter and folding or lightweight tables can collapse. Answer No if the top is glass or the table folds.")
        case .furnitureAnchored:
            return String(localized: "Look behind or on top of it for straps, brackets, or screws that fix it to the wall. If you can't see any, answer No or Not Sure.")
        case .televisionMounted:
            return String(localized: "A mount bolted into the wall counts. A TV standing on a stand or cabinet is usually not secured unless it is strapped down.")
        case .mirrorFixed:
            return String(localized: "Mirrors and glass should be screwed or bolted to the wall, not just hanging on a hook or leaning.")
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
    /// The detected object this answer is about. Deliberately not named `objectID`: SwiftData stores
    /// models as `NSManagedObject`s, whose own `objectID` property that name would collide with,
    /// crashing every save.
    var subjectID: UUID = UUID()
    var questionKind: VerificationQuestionKind
    var state: VerificationState
    var updatedAt: Date

    var scannedSpace: ScannedSpace?

    init(subjectID: UUID, questionKind: VerificationQuestionKind, state: VerificationState = .unknown) {
        self.id = UUID()
        self.subjectID = subjectID
        self.questionKind = questionKind
        self.state = state
        self.updatedAt = .now
    }
}

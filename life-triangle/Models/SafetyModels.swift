//
//  SafetyModels.swift
//  life-triangle
//
//  Output types of the Safety/Hazard engines, plus their SwiftData-persisted
//  form. Every recommendation carries an explicit list of reasons and
//  warnings so it stays explainable (spec §16, §23) — never a bare boolean.
//

import Foundation
import SwiftData

/// The category of a recommended protection location. Ordered roughly by how much
/// confidence the app can honestly express — never framed as "guaranteed safe" (spec §2).
nonisolated enum ProtectionZoneType: String, Codable, CaseIterable, Hashable, Sendable {
    case verifiedSturdyTable
    case probableTableNeedsVerification
    case lowHazardInteriorArea
    case secondaryFurnitureAdjacentArea
    case manualProtectionPoint

    var displayName: String {
        switch self {
        case .verifiedSturdyTable: return String(localized: "Recommended Protection Zone")
        case .probableTableNeedsVerification: return String(localized: "Potential Cover")
        case .lowHazardInteriorArea: return String(localized: "Lower-Hazard Area")
        case .secondaryFurnitureAdjacentArea: return String(localized: "Secondary Protection Area")
        case .manualProtectionPoint: return String(localized: "Manually Marked Location")
        }
    }

    /// The tier drives AR/UI color + iconography. Never mapped to a numeric percentage.
    var tier: SafetyTier {
        switch self {
        case .verifiedSturdyTable: return .recommended
        case .probableTableNeedsVerification, .secondaryFurnitureAdjacentArea: return .potential
        case .lowHazardInteriorArea: return .potential
        case .manualProtectionPoint: return .recommended
        }
    }

    var subtitle: String {
        switch self {
        case .verifiedSturdyTable: return String(localized: "Verified sturdy table")
        case .probableTableNeedsVerification: return String(localized: "Verify this location first")
        case .lowHazardInteriorArea: return String(localized: "Based on visible room hazards only")
        case .secondaryFurnitureAdjacentArea: return String(localized: "Secondary protection location based on visible hazards")
        case .manualProtectionPoint: return String(localized: "Manually confirmed by you")
        }
    }

    /// A few words naming the spot — short enough for Earthquake Mode, where nobody reads paragraphs.
    var shortInstruction: String {
        switch self {
        case .verifiedSturdyTable: return String(localized: "Under the sturdy table")
        case .probableTableNeedsVerification: return String(localized: "Under the table (not yet verified)")
        case .lowHazardInteriorArea: return String(localized: "Beside the interior wall, away from windows")
        case .secondaryFurnitureAdjacentArea: return String(localized: "The secondary protection area")
        case .manualProtectionPoint: return String(localized: "The spot you marked")
        }
    }

    /// What to physically do at this spot — always a Drop, Cover, Hold On variant (spec §3).
    var guidance: String {
        switch self {
        case .verifiedSturdyTable, .probableTableNeedsVerification:
            return String(localized: "Drop to your hands and knees, crawl under the table, and hold on to a leg with one hand. Protect your head and neck with the other arm. If the table moves, move with it.")
        case .lowHazardInteriorArea, .secondaryFurnitureAdjacentArea:
            return String(localized: "Drop to your knees beside the wall, away from windows. Bend forward and cover your head and neck with both arms until the shaking stops.")
        case .manualProtectionPoint:
            return String(localized: "Drop, Cover, and Hold On here: get low, protect your head and neck, and hold on until the shaking stops.")
        }
    }

    var symbolName: String {
        switch self {
        case .verifiedSturdyTable, .probableTableNeedsVerification: return "table.furniture"
        case .lowHazardInteriorArea: return "square.split.bottomrightquarter"
        case .secondaryFurnitureAdjacentArea: return "sofa"
        case .manualProtectionPoint: return "mappin.and.ellipse"
        }
    }

    /// Stable display order: most confident recommendations first.
    var sortRank: Int {
        switch self {
        case .verifiedSturdyTable: return 0
        case .manualProtectionPoint: return 1
        case .probableTableNeedsVerification: return 2
        case .lowHazardInteriorArea: return 3
        case .secondaryFurnitureAdjacentArea: return 4
        }
    }
}

/// Coarse categorical confidence shown in the UI — never a fabricated survival percentage (spec §17).
nonisolated enum SafetyTier: String, Codable, CaseIterable, Hashable, Sendable {
    case recommended
    case potential
    case needsReview
    case avoid

    var displayName: String {
        switch self {
        case .recommended: return String(localized: "Recommended")
        case .potential: return String(localized: "Potential")
        case .needsReview: return String(localized: "Needs Review")
        case .avoid: return String(localized: "Avoid")
        }
    }

    var symbolName: String {
        switch self {
        case .recommended: return "checkmark.shield.fill"
        case .potential: return "exclamationmark.shield.fill"
        case .needsReview: return "questionmark.circle.fill"
        case .avoid: return "exclamationmark.triangle.fill"
        }
    }

    /// One-line meaning of the tier, used in legends and the How to Use guide.
    var legendText: String {
        switch self {
        case .recommended: return String(localized: "Best place to Drop, Cover, and Hold On")
        case .potential: return String(localized: "Could work — confirm it first")
        case .needsReview: return String(localized: "The app needs more information")
        case .avoid: return String(localized: "Stay away from here during shaking")
        }
    }
}

/// Positive factors supporting a protection zone recommendation. Always shown to the user (spec §16, §23).
nonisolated enum ProtectionReason: String, Codable, CaseIterable, Hashable, Sendable {
    case verifiedSturdyCover
    case clearOfWindowHazard
    case clearOfTallFurniture
    case clearOfStoveOrFireplace
    case sufficientFloorSpace
    case confirmedInteriorWall
    case overheadCoverProvided
    case manuallyConfirmedByUser

    var displayText: String {
        switch self {
        case .verifiedSturdyCover: return String(localized: "Sturdy table confirmed by you")
        case .clearOfWindowHazard: return String(localized: "No detected window immediately adjacent")
        case .clearOfTallFurniture: return String(localized: "Outside recognized tall-furniture tip zone")
        case .clearOfStoveOrFireplace: return String(localized: "Clear of stove, oven, and fireplace hazard areas")
        case .sufficientFloorSpace: return String(localized: "Clear floor area")
        case .confirmedInteriorWall: return String(localized: "Adjacent to a confirmed interior wall")
        case .overheadCoverProvided: return String(localized: "Provides overhead cover")
        case .manuallyConfirmedByUser: return String(localized: "Manually marked and confirmed by you")
        }
    }
}

/// Caveats attached to a protection zone even when it is still recommended (spec §16).
nonisolated enum ProtectionWarning: String, Codable, CaseIterable, Hashable, Sendable {
    case nearUnknownHangingObject
    case unverifiedFurnitureStrength
    case unknownWallType
    case limitedFloorSpace
    case lowDetectionConfidence

    var displayText: String {
        switch self {
        case .nearUnknownHangingObject: return String(localized: "An unconfirmed hanging object is nearby")
        case .unverifiedFurnitureStrength: return String(localized: "Furniture sturdiness has not been confirmed")
        case .unknownWallType: return String(localized: "Whether this wall is interior or exterior is unknown")
        case .limitedFloorSpace: return String(localized: "Floor space here is limited")
        case .lowDetectionConfidence: return String(localized: "Detection confidence for this area is low")
        }
    }
}

/// The category of a hazard volume (spec §14).
nonisolated enum HazardKind: String, Codable, CaseIterable, Hashable, Sendable {
    case window
    case tallFurnitureTipping
    case storageShelving
    case television
    case stoveOvenFireplace
    case stairs
    case manualGlass
    case manualMirror
    case manualHangingObject
    case manualHeavyDecor
    case manualOther

    var displayName: String {
        switch self {
        case .window: return String(localized: "Window")
        case .tallFurnitureTipping: return String(localized: "Tall Furniture")
        case .storageShelving: return String(localized: "Storage / Shelving")
        case .television: return String(localized: "Television")
        case .stoveOvenFireplace: return String(localized: "Stove, Oven, or Fireplace")
        case .stairs: return String(localized: "Stairs")
        case .manualGlass: return String(localized: "Glass Furniture")
        case .manualMirror: return String(localized: "Mirror")
        case .manualHangingObject: return String(localized: "Hanging Object")
        case .manualHeavyDecor: return String(localized: "Heavy Wall Decoration")
        case .manualOther: return String(localized: "Marked Hazard")
        }
    }

    var explanation: String {
        switch self {
        case .window: return String(localized: "Large window nearby. Possible falling glass.")
        case .tallFurnitureTipping: return String(localized: "Tall furniture may tip during strong shaking.")
        case .storageShelving: return String(localized: "Storage furniture may tip or spill its contents during strong shaking.")
        case .television: return String(localized: "An unsecured television may fall during strong shaking.")
        case .stoveOvenFireplace: return String(localized: "This area is near a stove, oven, or fireplace.")
        case .stairs: return String(localized: "Stairs are never recommended as a protection location.")
        case .manualGlass: return String(localized: "Glass furniture may shatter during strong shaking.")
        case .manualMirror: return String(localized: "This mirror's mounting has not been confirmed.")
        case .manualHangingObject: return String(localized: "A hanging object may fall during strong shaking.")
        case .manualHeavyDecor: return String(localized: "Heavy wall decoration may fall during strong shaking.")
        case .manualOther: return String(localized: "You marked this location as a hazard.")
        }
    }

    /// An established hazard-reduction action for this kind of hazard (spec §26) — never
    /// structural-engineering advice.
    var mitigation: String {
        switch self {
        case .window:
            return String(localized: "Don't shelter near windows. Move beds, sofas, and desks away from them, and keep heavy objects off the windowsill.")
        case .tallFurnitureTipping, .storageShelving:
            return String(localized: "Anchor it to a wall stud with furniture straps or L-brackets, and keep heavy items on the lowest shelves.")
        case .television:
            return String(localized: "Mount it to the wall or secure it to its stand with safety straps.")
        case .stoveOvenFireplace:
            return String(localized: "Don't shelter here. Know how to turn off your gas supply and keep flammable items away.")
        case .stairs:
            return String(localized: "Never try to use stairs while the ground is shaking. Wait until it stops.")
        case .manualGlass:
            return String(localized: "Replace glass tops with safer materials or apply safety film, and don't shelter under or beside them.")
        case .manualMirror:
            return String(localized: "Screw or bolt mirrors to the wall and avoid hanging them above beds or sofas.")
        case .manualHangingObject:
            return String(localized: "Use closed hooks for hanging lamps and plants, and keep them away from where people sit or sleep.")
        case .manualHeavyDecor:
            return String(localized: "Secure frames with closed hooks or earthquake putty, and move heavy pieces away from beds and sofas.")
        case .manualOther:
            return String(localized: "Secure or move this object so it cannot fall on anyone.")
        }
    }

    var symbolName: String {
        switch self {
        case .window: return "window.casement"
        case .tallFurnitureTipping: return "cabinet"
        case .storageShelving: return "books.vertical"
        case .television: return "tv"
        case .stoveOvenFireplace: return "flame"
        case .stairs: return "figure.stairs"
        case .manualGlass: return "cube.transparent"
        case .manualMirror: return "mirror.side.left"
        case .manualHangingObject: return "lamp.ceiling"
        case .manualHeavyDecor: return "photo.artframe"
        case .manualOther: return "exclamationmark.triangle"
        }
    }
}

/// A non-persisted, transient warning surfaced during analysis (e.g. "no cover found").
nonisolated struct SafetyWarning: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable {
        case noProtectionZoneIdentified
        case scanIncomplete
        case relocalizationFailed
    }

    var id: UUID = UUID()
    var kind: Kind
    var message: String
}

/// A persisted, computed protection zone tied to a `ScannedSpace`.
@Model
final class ProtectionZone {
    var id: UUID
    var type: ProtectionZoneType
    var footprint: OrientedRect2D
    var relatedObjectID: UUID?
    var reasonsRaw: [String]
    var warningsRaw: [String]
    var createdAt: Date

    var scannedSpace: ScannedSpace?

    init(type: ProtectionZoneType, footprint: OrientedRect2D, relatedObjectID: UUID?, reasons: [ProtectionReason], warnings: [ProtectionWarning]) {
        self.id = UUID()
        self.type = type
        self.footprint = footprint
        self.relatedObjectID = relatedObjectID
        self.reasonsRaw = reasons.map(\.rawValue)
        self.warningsRaw = warnings.map(\.rawValue)
        self.createdAt = .now
    }

    var reasons: [ProtectionReason] { reasonsRaw.compactMap(ProtectionReason.init(rawValue:)) }
    var warnings: [ProtectionWarning] { warningsRaw.compactMap(ProtectionWarning.init(rawValue:)) }
}

/// A persisted, computed hazard zone tied to a `ScannedSpace`.
@Model
final class HazardZone {
    var id: UUID
    var kind: HazardKind
    var footprint: OrientedRect2D
    var relatedObjectID: UUID?
    var createdAt: Date

    var scannedSpace: ScannedSpace?

    init(kind: HazardKind, footprint: OrientedRect2D, relatedObjectID: UUID?) {
        self.id = UUID()
        self.kind = kind
        self.footprint = footprint
        self.relatedObjectID = relatedObjectID
        self.createdAt = .now
    }
}

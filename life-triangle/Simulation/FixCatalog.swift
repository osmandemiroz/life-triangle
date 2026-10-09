//
//  FixCatalog.swift
//  life-triangle
//
//  Practical ways to make an object safer, drawn from FEMA E-74 (Reducing
//  the Risks of Nonstructural Earthquake Damage), FEMA P-530 (Earthquake
//  Safety at Home), and AFAD's advice to secure furniture before an
//  earthquake. Each fix states what it changes physically, so the simulator
//  can re-run the object with the fix applied and report the honest
//  "after this fix" result instead of a guess.
//

import Foundation

nonisolated enum FixKind: String, Codable, CaseIterable, Hashable, Sendable {
    case anchorToWall
    case antiTipKit
    case heavyItemsLow
    case cabinetLatches
    case glassFilm
    case tvStraps
    case studMount
    case applianceStraps
    case rangeAntiTip
    case waterHeaterStraps
    case quakePutty
    case nonSlipPads
    case lockCastors
    case moveAwayFromBed
    case clearTheExit

    /// Fixes that fasten the object to the building, which the simulator treats as anchored.
    static let anchoringFixes: Set<FixKind> = [.anchorToWall, .antiTipKit, .tvStraps, .studMount, .applianceStraps, .rangeAntiTip, .waterHeaterStraps]

    enum CostTier: Int, Comparable, Sendable {
        case free
        case low
        case medium
        case professional

        static func < (lhs: CostTier, rhs: CostTier) -> Bool { lhs.rawValue < rhs.rawValue }

        var displayName: String {
            switch self {
            case .free: return String(localized: "Free")
            case .low: return String(localized: "Low cost")
            case .medium: return String(localized: "Medium cost")
            case .professional: return String(localized: "Pro install")
            }
        }
    }

    enum Difficulty: Sendable {
        case easy
        case basicTools
        case professional

        var displayName: String {
            switch self {
            case .easy: return String(localized: "No tools")
            case .basicTools: return String(localized: "Basic tools")
            case .professional: return String(localized: "Professional")
            }
        }
    }

    var title: String {
        switch self {
        case .anchorToWall: return String(localized: "Anchor it to the wall")
        case .antiTipKit: return String(localized: "Fit an anti-tip kit")
        case .heavyItemsLow: return String(localized: "Put heavy things on the bottom shelves")
        case .cabinetLatches: return String(localized: "Add latches that stay shut")
        case .glassFilm: return String(localized: "Put safety film on the glass")
        case .tvStraps: return String(localized: "Strap the TV down")
        case .studMount: return String(localized: "Check the wall mount is fixed into the wall")
        case .applianceStraps: return String(localized: "Strap the appliance to the wall")
        case .rangeAntiTip: return String(localized: "Fit the stove's anti-tip bracket")
        case .waterHeaterStraps: return String(localized: "Strap the water heater")
        case .quakePutty: return String(localized: "Use earthquake putty underneath")
        case .nonSlipPads: return String(localized: "Put non-slip pads under the feet")
        case .lockCastors: return String(localized: "Lock the wheels")
        case .moveAwayFromBed: return String(localized: "Move it away from the bed")
        case .clearTheExit: return String(localized: "Keep it clear of the door")
        }
    }

    var instructions: String {
        switch self {
        case .anchorToWall:
            return String(localized: "Fix two L-brackets or furniture straps near the top corners into a wall stud, brick, or concrete — not into plasterboard alone. Use screws or wall plugs rated for your wall.")
        case .antiTipKit:
            return String(localized: "Most chests of drawers come with an anti-tip strap. Screw it into the back of the chest and into the wall, and keep heavy things in the lowest drawers.")
        case .heavyItemsLow:
            return String(localized: "Move books, files, and anything heavy to the lowest shelves and keep light things up high. A lower centre of weight makes it noticeably harder to tip.")
        case .cabinetLatches:
            return String(localized: "Ordinary magnetic catches pop open in shaking. Fit childproof push latches, hook-and-eye latches, or positive-locking catches so doors stay shut.")
        case .glassFilm:
            return String(localized: "Clear safety film holds broken glass together. Apply it to the inside of the glass doors.")
        case .tvStraps:
            return String(localized: "Thread two TV safety straps through the mounting holes on the back of the TV and fix them to the stand or the wall. The stand itself should be anchored too.")
        case .studMount:
            return String(localized: "The mount's screws should go into a stud, brick, or concrete. Check that nothing wobbles and that the bracket is rated for well over the TV's weight.")
        case .applianceStraps:
            return String(localized: "Fix an appliance strap kit around the upper part of the appliance and into the wall behind it. Lock any wheels.")
        case .rangeAntiTip:
            return String(localized: "Freestanding stoves ship with an anti-tip bracket that locks a rear foot to the floor or wall. Fit it, and make sure a gas stove has a flexible gas connector, not a rigid pipe.")
        case .waterHeaterStraps:
            return String(localized: "Wrap two heavy-gauge metal straps around the tank, one in the upper third and one in the lower third, and fix them into a stud or masonry. Use flexible water and gas connectors.")
        case .quakePutty:
            return String(localized: "A pea-sized ball of museum putty or quake gel under each corner keeps small objects from sliding off. It only works for light items.")
        case .nonSlipPads:
            return String(localized: "Rubber or silicone pads under the feet stop it walking across the floor and into the room.")
        case .lockCastors:
            return String(localized: "Lock the wheels, or replace them with fixed feet or cups, so it can't roll across the room.")
        case .moveAwayFromBed:
            return String(localized: "Move it so that if it falls, it can't reach the bed. Nothing heavy should hang or stand over a bed.")
        case .clearTheExit:
            return String(localized: "Move it so that if it falls, it can't block the door — you need a clear way out after the shaking stops.")
        }
    }

    /// Hardware to buy, as shopping-list lines.
    var hardware: [String] {
        switch self {
        case .anchorToWall: return [String(localized: "2 steel L-brackets or furniture straps"), String(localized: "Screws or wall plugs rated for your wall")]
        case .antiTipKit: return [String(localized: "Furniture anti-tip strap kit")]
        case .heavyItemsLow: return []
        case .cabinetLatches: return [String(localized: "Positive-locking cabinet latches")]
        case .glassFilm: return [String(localized: "Clear safety window film")]
        case .tvStraps: return [String(localized: "TV anti-tip safety straps (pair)")]
        case .studMount: return [String(localized: "Screws or anchors rated for your wall")]
        case .applianceStraps: return [String(localized: "Appliance strap kit")]
        case .rangeAntiTip: return [String(localized: "Stove anti-tip bracket")]
        case .waterHeaterStraps: return [String(localized: "Water heater strap kit"), String(localized: "Flexible water connectors")]
        case .quakePutty: return [String(localized: "Museum putty or quake gel")]
        case .nonSlipPads: return [String(localized: "Non-slip furniture pads")]
        case .lockCastors: return [String(localized: "Castor cups")]
        case .moveAwayFromBed, .clearTheExit: return []
        }
    }

    var minutes: Int {
        switch self {
        case .anchorToWall: return 30
        case .antiTipKit: return 20
        case .heavyItemsLow: return 20
        case .cabinetLatches: return 30
        case .glassFilm: return 40
        case .tvStraps: return 15
        case .studMount: return 30
        case .applianceStraps: return 30
        case .rangeAntiTip: return 30
        case .waterHeaterStraps: return 60
        case .quakePutty: return 5
        case .nonSlipPads: return 10
        case .lockCastors: return 5
        case .moveAwayFromBed: return 20
        case .clearTheExit: return 15
        }
    }

    var cost: CostTier {
        switch self {
        case .heavyItemsLow, .moveAwayFromBed, .clearTheExit, .lockCastors: return .free
        case .anchorToWall, .antiTipKit, .cabinetLatches, .tvStraps, .quakePutty, .nonSlipPads, .studMount: return .low
        case .glassFilm, .applianceStraps, .rangeAntiTip: return .medium
        case .waterHeaterStraps: return .professional
        }
    }

    var difficulty: Difficulty {
        switch self {
        case .heavyItemsLow, .quakePutty, .nonSlipPads, .lockCastors, .moveAwayFromBed, .clearTheExit: return .easy
        case .waterHeaterStraps: return .professional
        default: return .basicTools
        }
    }

    var source: String {
        switch self {
        case .waterHeaterStraps: return String(localized: "FEMA E-74 · FEMA P-530 · plumbing codes")
        case .rangeAntiTip: return String(localized: "FEMA P-530 · stove maker's instructions")
        case .antiTipKit: return String(localized: "FEMA P-530 · AFAD")
        default: return String(localized: "FEMA E-74 · FEMA P-530 · AFAD")
        }
    }

    var symbolName: String {
        switch self {
        case .anchorToWall, .antiTipKit, .applianceStraps, .rangeAntiTip, .waterHeaterStraps, .studMount: return "wrench.and.screwdriver"
        case .heavyItemsLow: return "arrow.down.to.line"
        case .cabinetLatches: return "lock"
        case .glassFilm: return "rectangle.on.rectangle"
        case .tvStraps: return "tv"
        case .quakePutty: return "circle.dotted"
        case .nonSlipPads: return "square.grid.3x3.bottomleft.filled"
        case .lockCastors: return "lock.circle"
        case .moveAwayFromBed: return "bed.double"
        case .clearTheExit: return "door.left.hand.open"
        }
    }
}

nonisolated enum FixCatalog {

    /// The fixes that apply to a body in its situation, most effective first. Fixes already done
    /// are included so they can be shown as done.
    static func fixes(for body: QuakeBody, assessment: HazardAssessment) -> [FixKind] {
        guard body.isSimulated else { return [] }
        var result: [FixKind] = []

        switch body.archetype {
        case .bookcase, .lightShelf:
            result += [.anchorToWall, .heavyItemsLow]
        case .displayCabinet:
            result += [.anchorToWall, .cabinetLatches, .glassFilm, .heavyItemsLow]
        case .wardrobe:
            result += [.anchorToWall]
        case .dresser:
            result += [.antiTipKit]
        case .cabinet:
            result += [.anchorToWall, .cabinetLatches, .heavyItemsLow]
        case .tvStand:
            result += [.anchorToWall, .nonSlipPads]
        case .wallCabinet:
            result += [.cabinetLatches]
        case .refrigerator:
            result += [.applianceStraps]
        case .washer:
            result += [.applianceStraps, .nonSlipPads]
        case .range:
            result += [.rangeAntiTip]
        case .waterHeater:
            result += [.waterHeaterStraps]
        case .piano:
            result += [.lockCastors, .anchorToWall]
        case .television:
            result += [.tvStraps]
        case .wallTelevision:
            result += [.studMount]
        case .officeChair:
            result += [.lockCastors]
        case .unknownObject:
            if body.hostID != nil || body.placement == .raised {
                result += body.mass.kg <= 5 ? [.quakePutty] : [.anchorToWall]
            } else if body.slenderness > 2 {
                result += [.anchorToWall]
            }
        case .nightstand, .diningTable, .coffeeTable, .desk, .chair, .sofa, .bed, .crib, .builtIn:
            break
        }

        if assessment.strikesSleepingArea || assessment.floorRule == .aboveBed {
            result.append(.moveAwayFromBed)
        }
        if assessment.blocksExit {
            result.append(.clearTheExit)
        }
        // A fix only belongs on the list if there's something for it to fix.
        if assessment.band == .low && body.appliedFixes.isEmpty && assessment.floorRule == nil {
            return []
        }
        return result
    }
}

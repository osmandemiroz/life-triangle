//
//  ShakingIntensity.swift
//  life-triangle
//
//  How strong the shaking is, and how that translates into ground motion.
//  Intensity ↔ peak ground acceleration/velocity uses Worden et al. (2012),
//  the relation USGS ShakeMap uses, so the numbers match what people can look
//  up after a real earthquake. Magnitude + distance → acceleration uses
//  Joyner & Boore (1981).
//

import Foundation

/// Modified Mercalli Intensity, the scale people experience shaking on. Only the levels where
/// furniture starts to move are offered.
nonisolated enum ShakingIntensity: Int, Codable, CaseIterable, Comparable, Identifiable, Hashable, Sendable {
    case v = 5
    case vi
    case vii
    case viii
    case ix
    case x

    var id: Int { rawValue }

    static func < (lhs: ShakingIntensity, rhs: ShakingIntensity) -> Bool { lhs.rawValue < rhs.rawValue }

    static let `default` = ShakingIntensity.viii

    var romanNumeral: String {
        switch self {
        case .v: return "V"
        case .vi: return "VI"
        case .vii: return "VII"
        case .viii: return "VIII"
        case .ix: return "IX"
        case .x: return "X"
        }
    }

    /// The USGS "perceived shaking" label for this intensity.
    var title: String {
        switch self {
        case .v: return String(localized: "Moderate")
        case .vi: return String(localized: "Strong")
        case .vii: return String(localized: "Very strong")
        // Own key: "Severe" is also a hazard band, and the two translate differently.
        case .viii: return String(localized: "shaking.severe", defaultValue: "Severe",
                                  comment: "USGS perceived-shaking label for Modified Mercalli intensity VIII")
        case .ix: return String(localized: "Violent")
        case .x: return String(localized: "Extreme")
        }
    }

    /// What this level of shaking does to the contents of a home.
    var effectDescription: String {
        switch self {
        case .v: return String(localized: "Felt by nearly everyone. Dishes rattle and unstable objects fall over.")
        case .vi: return String(localized: "Hard to walk. Books fall off shelves and heavy furniture can move.")
        case .vii: return String(localized: "Hard to stand. Unsecured shelves and tall furniture can topple.")
        case .viii: return String(localized: "Heavy furniture overturns. Ordinary buildings can be badly damaged.")
        case .ix: return String(localized: "Violent shaking. Almost anything unsecured falls, and buildings are seriously damaged.")
        case .x: return String(localized: "Extreme shaking. Most buildings are heavily damaged.")
        }
    }

    var mmi: Double { Double(rawValue) }

    /// Representative peak ground acceleration for this intensity, in g.
    var groundPGAInG: Double { IntensityScale.pgaInG(forMMI: mmi) }

    /// Representative peak ground velocity for this intensity, in cm/s.
    var groundPGVInCmPerS: Double { IntensityScale.pgvInCmPerS(forMMI: mmi) }

    /// The offered intensity closest to a continuous MMI value.
    static func nearest(toMMI value: Double) -> ShakingIntensity {
        let rounded = Int(value.rounded())
        return ShakingIntensity(rawValue: min(max(rounded, ShakingIntensity.v.rawValue), ShakingIntensity.x.rawValue)) ?? .default
    }

    /// Roman numeral for any MMI value, including ones below V (shown for distant scenarios).
    static func romanNumeral(forMMI value: Double) -> String {
        let numerals = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
        let index = min(max(Int(value.rounded()), 1), 12) - 1
        return numerals[index]
    }
}

/// Ground-motion relations. All functions are pure and unit-tested against published values.
nonisolated enum IntensityScale {

    /// One leg of the Worden et al. (2012) bilinear relation, `MMI = c1 + c2·log10(Y)` below the
    /// break point `t1` and `MMI = c3 + c4·log10(Y)` above it.
    private struct Relation {
        let c1: Double
        let c2: Double
        let c3: Double
        let c4: Double
        let t1: Double
        /// The MMI at the break point.
        var t2: Double { c1 + c2 * t1 }
    }

    /// Worden et al. (2012), BSSA 102(1), Table 1. PGA in cm/s².
    private static let pgaRelation = Relation(c1: 1.78, c2: 1.55, c3: -1.60, c4: 3.70, t1: 1.57)
    /// Worden et al. (2012), BSSA 102(1), Table 1. PGV in cm/s.
    private static let pgvRelation = Relation(c1: 3.78, c2: 1.47, c3: 2.89, c4: 3.16, t1: 0.53)

    private static func mmi(fromLog value: Double, _ relation: Relation) -> Double {
        value <= relation.t1 ? relation.c1 + relation.c2 * value : relation.c3 + relation.c4 * value
    }

    private static func log(forMMI mmi: Double, _ relation: Relation) -> Double {
        mmi <= relation.t2 ? (mmi - relation.c1) / relation.c2 : (mmi - relation.c3) / relation.c4
    }

    static func mmi(fromPGAInG pga: Double) -> Double {
        mmi(fromLog: log10(max(pga, 1e-6) * Seismic.g * 100), pgaRelation)
    }

    static func mmi(fromPGVInCmPerS pgv: Double) -> Double {
        mmi(fromLog: log10(max(pgv, 1e-6)), pgvRelation)
    }

    static func pgaInG(forMMI mmi: Double) -> Double {
        pow(10, log(forMMI: mmi, pgaRelation)) / 100 / Seismic.g
    }

    static func pgvInCmPerS(forMMI mmi: Double) -> Double {
        pow(10, log(forMMI: mmi, pgvRelation))
    }

    // MARK: Magnitude and distance

    /// Valid range of the Joyner & Boore (1981) data set, which the sliders are limited to.
    static let magnitudeRange: ClosedRange<Double> = 5.0...8.0
    static let distanceRange: ClosedRange<Double> = 1...200

    /// Joyner & Boore (1981): `log10 PGA[g] = −1.02 + 0.249·M − log10 r − 0.00255·r`,
    /// `r = √(d² + 7.3²)`, with `d` the closest distance to the fault's surface projection in km.
    /// The published PGA relation has no site term — the authors found none significant.
    static func pgaInG(magnitude: Double, distanceKm: Double) -> Double {
        let r = (distanceKm * distanceKm + 7.3 * 7.3).squareRoot()
        return pow(10, -1.02 + 0.249 * magnitude - log10(r) - 0.00255 * r)
    }

    /// Joyner & Boore (1981) peak velocity: `log10 PGV[cm/s] = −0.67 + 0.489·M − log10 r − 0.00256·r
    /// + 0.17·S`, `r = √(d² + 4²)`, with `S = 1` on soil.
    static func pgvInCmPerS(magnitude: Double, distanceKm: Double, soil: SoilClass) -> Double {
        let r = (distanceKm * distanceKm + 16).squareRoot()
        let siteTerm = soil == .rock ? 0 : 0.17
        return pow(10, -0.67 + 0.489 * magnitude - log10(r) - 0.00256 * r + siteTerm)
    }
}

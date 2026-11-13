//
//  Theme.swift
//  life-triangle
//
//  Brand and semantic colors. Surfaces are warm and calm; safety orange is the
//  brand accent; green, amber, and red keep their safety meanings only. Each
//  semantic color has a darker light-mode variant so text and icons keep
//  readable contrast on white, and a brighter dark-mode variant for the
//  holographic look over camera and dark surfaces (spec §30, §39).
//

import SwiftUI
import UIKit

extension Color {
    static let safeEmerald = Color(light: UIColor(red: 0.02, green: 0.53, blue: 0.35, alpha: 1), dark: UIColor(red: 0.16, green: 0.78, blue: 0.55, alpha: 1))
    static let safeAmber = Color(light: UIColor(red: 0.70, green: 0.42, blue: 0.00, alpha: 1), dark: UIColor(red: 0.95, green: 0.68, blue: 0.20, alpha: 1))
    static let safeRed = Color(light: UIColor(red: 0.78, green: 0.15, blue: 0.12, alpha: 1), dark: UIColor(red: 0.96, green: 0.36, blue: 0.31, alpha: 1))
    static let safeOrange = Color(light: UIColor(red: 0.80, green: 0.33, blue: 0.00, alpha: 1), dark: UIColor(red: 1.00, green: 0.58, blue: 0.26, alpha: 1))
    static let safeBlue = Color(light: UIColor(red: 0.05, green: 0.42, blue: 0.75, alpha: 1), dark: UIColor(red: 0.35, green: 0.70, blue: 1.00, alpha: 1))
    /// Protective-action pictograms: arrows and marks, and the neutral fill for walls, buildings, and hills.
    static let pictogramInk = Color(light: UIColor(red: 0.11, green: 0.23, blue: 0.40, alpha: 1), dark: UIColor(red: 0.84, green: 0.89, blue: 0.96, alpha: 1))
    static let pictogramStructure = Color(light: UIColor(red: 0.66, green: 0.70, blue: 0.76, alpha: 1), dark: UIColor(red: 0.40, green: 0.44, blue: 0.51, alpha: 1))
    static let appGraphite = Color(red: 0.09, green: 0.11, blue: 0.14)
    static let appNavy = Color(red: 0.05, green: 0.08, blue: 0.14)

    /// Fills for prominent buttons with white labels: dark enough for at least 4.5:1 contrast in
    /// both light and dark appearance, unlike the brighter dark-mode accent variants.
    static let actionGreen = Color(red: 0.02, green: 0.50, blue: 0.33)
    static let actionAmber = Color(red: 0.64, green: 0.37, blue: 0.00)
    static let actionRed = Color(red: 0.72, green: 0.13, blue: 0.10)

    /// The 3D room sits on a soft studio backdrop: warm light in light mode, deep graphite in dark.
    static let stageBackgroundTop = Color(light: UIColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1), dark: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1))
    static let stageBackgroundBottom = Color(light: UIColor(red: 0.87, green: 0.85, blue: 0.81, alpha: 1), dark: UIColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1))

    // MARK: Surfaces (warm, calm, interior-design inspired)

    /// The canvas every screen sits on: a warm off-white, or near-black in dark mode.
    static let screenBackground = Color(light: UIColor(red: 0.957, green: 0.949, blue: 0.933, alpha: 1), dark: UIColor(red: 0.055, green: 0.055, blue: 0.06, alpha: 1))
    /// Cards: white on the warm canvas.
    static let cardBackground = Color(light: .white, dark: UIColor(red: 0.11, green: 0.11, blue: 0.118, alpha: 1))
    /// Insets inside cards: chips, icon wells, unselected options.
    static let surfaceMuted = Color(light: UIColor(red: 0.937, green: 0.925, blue: 0.906, alpha: 1), dark: UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1))
    /// Ink: primary buttons, selected chips, progress. Near-black, or near-white in dark mode.
    static let ink = Color(light: UIColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1), dark: UIColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1))
    /// Text and icons drawn on `ink`.
    static let onInk = Color(light: .white, dark: UIColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1))
    /// Hairline borders on cards.
    static let hairline = Color(light: UIColor(white: 0, alpha: 0.06), dark: UIColor(white: 1, alpha: 0.08))

    // MARK: Brand

    /// Safety orange for decoration: icons, knobs, highlights.
    static let brandOrange = Color(light: UIColor(red: 0.93, green: 0.42, blue: 0.17, alpha: 1), dark: UIColor(red: 1.0, green: 0.56, blue: 0.30, alpha: 1))
    /// Safety orange dark enough for white text at 4.5:1, for filled buttons.
    static let actionOrange = Color(red: 0.76, green: 0.32, blue: 0.10)
    /// Safety orange for words and small marks on the canvas or a card, readable in both appearances.
    static let brandOrangeText = Color(light: UIColor(red: 0.60, green: 0.25, blue: 0.07, alpha: 1), dark: UIColor(red: 1.0, green: 0.56, blue: 0.30, alpha: 1))

    // MARK: Floor plans

    /// The floor of a drawn room plan.
    static let planFloor = Color(light: UIColor(red: 0.984, green: 0.980, blue: 0.969, alpha: 1), dark: UIColor(red: 0.137, green: 0.137, blue: 0.145, alpha: 1))
    /// Tall furniture in a drawn plan — the pieces that can tip.
    static let planTall = Color(light: UIColor(red: 0.886, green: 0.863, blue: 0.827, alpha: 1), dark: UIColor(red: 0.24, green: 0.23, blue: 0.22, alpha: 1))

    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

extension SafetyTier {
    var tintColor: Color {
        switch self {
        case .recommended: return .safeEmerald
        case .potential, .needsReview: return .safeAmber
        case .avoid: return .safeRed
        }
    }
}

extension HazardBand {
    var tintColor: Color {
        switch self {
        case .low: return .safeEmerald
        case .moderate: return .safeAmber
        case .high: return .safeOrange
        case .severe: return .safeRed
        }
    }
}

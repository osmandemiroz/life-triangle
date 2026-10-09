//
//  Theme.swift
//  life-triangle
//
//  Brand colors. Each has a darker light-mode variant so text and icons keep
//  readable contrast on white backgrounds, and a brighter dark-mode variant
//  for the holographic look over camera and dark surfaces (spec §30, §39).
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

    /// The earthquake simulator's 3D stage is always dark, whatever the system appearance.
    static let stageBackgroundTop = Color(red: 0.10, green: 0.12, blue: 0.17)
    static let stageBackgroundBottom = Color(red: 0.03, green: 0.04, blue: 0.07)

    /// Standard grouped-list backgrounds, so custom screens match Settings-style lists.
    static let screenBackground = Color(uiColor: .systemGroupedBackground)
    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)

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

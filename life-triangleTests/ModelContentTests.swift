//
//  ModelContentTests.swift
//  life-triangleTests
//
//  Guards on user-facing model content: every SF Symbol name must exist (a
//  typo renders as a silent blank), and checklist storage keys must never
//  change (a changed key resets that task for every existing user).
//

import Testing
import UIKit
@testable import life_triangle

struct ModelContentTests {

    @Test func everyModelSymbolNameExists() {
        var names: [String] = []
        names += RoomObjectCategory.allCases.map(\.symbolName)
        names += HazardKind.allCases.map(\.symbolName)
        names += ManualHazardKind.allCases.map(\.symbolName)
        names += SafetyTier.allCases.map(\.symbolName)
        names += ProtectionZoneType.allCases.map(\.symbolName)
        names += PreparednessTask.catalog.map(\.symbolName)
        for name in names {
            #expect(UIImage(systemName: name) != nil, "Missing SF Symbol: \(name)")
        }
    }

    @Test func checklistKeysAreUniqueAndKeepOriginalKeys() {
        let keys = PreparednessTask.catalog.map(\.id)
        #expect(Set(keys).count == keys.count)
        // Keys shipped by the first version; renaming any of them would reset users' progress.
        let original = [
            "Secure tall furniture to the wall", "Secure bookshelves to the wall", "Secure or anchor televisions",
            "Move heavy objects off high shelves", "Keep exits clear of obstructions", "Identify sturdy cover in each room",
            "Keep shoes and a flashlight within reach", "Review your family's emergency plan",
        ]
        for key in original {
            #expect(keys.contains(key), "Checklist key was renamed or removed: \(key)")
        }
    }

    @Test func everyVerificationQuestionExplainsHowToAnswer() {
        for question in VerificationQuestionKind.allCases {
            #expect(!question.questionText.isEmpty)
            #expect(!question.helpText.isEmpty)
        }
    }
}

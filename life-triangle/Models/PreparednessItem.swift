//
//  PreparednessItem.swift
//  life-triangle
//
//  Offline "Prepare Home" checklist (spec §26). Practical, established
//  household preparedness actions only — no structural-engineering advice.
//

import Foundation
import SwiftData

@Model
final class PreparednessItem {
    var id: UUID
    var titleKey: String
    var isDone: Bool
    var sortOrder: Int
    var updatedAt: Date

    init(titleKey: String, sortOrder: Int, isDone: Bool = false) {
        self.id = UUID()
        self.titleKey = titleKey
        self.sortOrder = sortOrder
        self.isDone = isDone
        self.updatedAt = .now
    }

    /// Localized checklist titles, seeded once when the app first launches.
    static let defaultTitles: [String] = [
        "Secure tall furniture to the wall",
        "Secure bookshelves to the wall",
        "Secure or anchor televisions",
        "Move heavy objects off high shelves",
        "Keep exits clear of obstructions",
        "Identify sturdy cover in each room",
        "Keep shoes and a flashlight within reach",
        "Review your family's emergency plan",
    ]

    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<PreparednessItem>()
        guard let count = try? context.fetchCount(descriptor), count == 0 else { return }
        for (index, title) in defaultTitles.enumerated() {
            context.insert(PreparednessItem(titleKey: title, sortOrder: index))
        }
    }
}

//
//  PreparednessItem.swift
//  life-triangle
//
//  Offline "Prepare Home" checklist (spec §26). Practical, established
//  household preparedness actions only — no structural-engineering advice.
//

import Foundation
import SwiftData

/// One checklist task's user-facing content. The catalog lives in code (so it is localized and can
/// grow in updates); SwiftData only stores whether each task is done.
nonisolated struct PreparednessTask: Identifiable, Hashable, Sendable {
    enum Group: CaseIterable, Sendable {
        case secureHome
        case getReady

        var title: String {
            switch self {
            case .secureHome: return String(localized: "Secure Your Home")
            case .getReady: return String(localized: "Get Ready")
            }
        }
    }

    /// Stable storage key. Never change an existing key — it would reset that task for every user.
    let id: String
    let title: String
    let detail: String
    let symbolName: String
    let group: Group

    static let catalog: [PreparednessTask] = [
        PreparednessTask(
            id: "Secure tall furniture to the wall",
            title: String(localized: "Secure tall furniture to the wall"),
            detail: String(localized: "Use furniture straps or L-brackets screwed into a wall stud for wardrobes, dressers, and cabinets."),
            symbolName: "cabinet", group: .secureHome
        ),
        PreparednessTask(
            id: "Secure bookshelves to the wall",
            title: String(localized: "Secure bookshelves to the wall"),
            detail: String(localized: "Anchor the top of each bookshelf and add a lip or strap so books can't slide off."),
            symbolName: "books.vertical", group: .secureHome
        ),
        PreparednessTask(
            id: "Secure or anchor televisions",
            title: String(localized: "Secure or anchor televisions"),
            detail: String(localized: "Wall-mount TVs or strap them to their stand. Do the same for computer monitors."),
            symbolName: "tv", group: .secureHome
        ),
        PreparednessTask(
            id: "Move heavy objects off high shelves",
            title: String(localized: "Move heavy objects off high shelves"),
            detail: String(localized: "Keep heavy and breakable items on low shelves, and add latches to kitchen cabinet doors."),
            symbolName: "arrow.down.to.line", group: .secureHome
        ),
        PreparednessTask(
            id: "hang-nothing-heavy-over-beds",
            title: String(localized: "Keep heavy items away from beds and sofas"),
            detail: String(localized: "Don't hang mirrors, frames, or shelves above places where people sit or sleep."),
            symbolName: "bed.double", group: .secureHome
        ),
        PreparednessTask(
            id: "Keep exits clear of obstructions",
            title: String(localized: "Keep exits clear of obstructions"),
            detail: String(localized: "Hallways, doors, and stairs should be free of furniture and clutter so you can leave safely after shaking."),
            symbolName: "door.left.hand.open", group: .secureHome
        ),
        PreparednessTask(
            id: "Identify sturdy cover in each room",
            title: String(localized: "Identify sturdy cover in each room"),
            detail: String(localized: "Scan each room with SafeZone AR so everyone knows where to Drop, Cover, and Hold On."),
            symbolName: "table.furniture", group: .getReady
        ),
        PreparednessTask(
            id: "Keep shoes and a flashlight within reach",
            title: String(localized: "Keep shoes and a flashlight within reach"),
            detail: String(localized: "Keep them next to your bed to protect your feet from broken glass and to see during a power cut."),
            symbolName: "flashlight.on.fill", group: .getReady
        ),
        PreparednessTask(
            id: "prepare-emergency-kit",
            title: String(localized: "Prepare an emergency kit"),
            detail: String(localized: "Water, non-perishable food, a first-aid kit, a whistle, a radio, spare batteries, medications, and copies of documents."),
            symbolName: "cross.case", group: .getReady
        ),
        PreparednessTask(
            id: "Review your family's emergency plan",
            title: String(localized: "Review your family's emergency plan"),
            detail: String(localized: "Agree on a meeting point outside and an out-of-area contact everyone can message."),
            symbolName: "person.3", group: .getReady
        ),
        PreparednessTask(
            id: "know-utility-shutoffs",
            title: String(localized: "Know how to turn off gas, water, and electricity"),
            detail: String(localized: "Find the main shutoffs now and keep any tool you need next to them."),
            symbolName: "wrench.and.screwdriver", group: .getReady
        ),
        PreparednessTask(
            id: "practice-drop-cover-hold-on",
            title: String(localized: "Practice Drop, Cover, Hold On"),
            detail: String(localized: "Run the drill with everyone at home, in different rooms, a few times a year."),
            symbolName: "figure.fall", group: .getReady
        ),
    ]

    static func task(forKey key: String) -> PreparednessTask? {
        catalog.first { $0.id == key }
    }
}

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

    var task: PreparednessTask? { PreparednessTask.task(forKey: titleKey) }

    /// Inserts any catalog task the store doesn't have yet — including tasks added in app updates —
    /// and keeps sort order in sync with the catalog.
    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<PreparednessItem>())) ?? []
        let existingByKey = Dictionary(existing.map { ($0.titleKey, $0) }, uniquingKeysWith: { first, _ in first })

        for (index, task) in PreparednessTask.catalog.enumerated() {
            if let item = existingByKey[task.id] {
                if item.sortOrder != index { item.sortOrder = index }
            } else {
                context.insert(PreparednessItem(titleKey: task.id, sortOrder: index))
            }
        }
        try? context.save()
    }

    @MainActor
    static func resetAll(context: ModelContext) {
        let items = (try? context.fetch(FetchDescriptor<PreparednessItem>())) ?? []
        for item in items where item.isDone {
            item.isDone = false
            item.updatedAt = .now
        }
        try? context.save()
    }
}

//
//  QuakePersistence.swift
//  life-triangle
//
//  Saving what the earthquake simulator needs and produces: the building
//  details, corrected object types, the last result, and the fix-it plan.
//

import Foundation
import SwiftData

@MainActor
extension RoomPersistenceService {

    static func setBuildingProfile(_ profile: BuildingProfile, for space: ScannedSpace, context: ModelContext) {
        space.buildingProfile = profile.normalized()
        save(context)
    }

    static func saveQuakeSummary(_ summary: QuakeSummary, for space: ScannedSpace, context: ModelContext) {
        space.quakeSummary = summary
        save(context)
    }

    /// Records what an object really is; `nil` goes back to the app's own guess.
    static func setArchetype(_ archetype: ObjectArchetype?, for objectID: UUID, in space: ScannedSpace, context: ModelContext) {
        guard let object = space.objects.first(where: { $0.id == objectID }) else { return }
        object.archetypeOverride = archetype
        save(context)
    }

    @discardableResult
    static func addFix(_ fix: FixKind, for objectID: UUID, to space: ScannedSpace, context: ModelContext) -> FixItTask {
        if let existing = space.fixItTask(for: objectID, fix: fix) { return existing }
        let task = FixItTask(subjectID: objectID, fix: fix)
        context.insert(task)
        space.fixItTasks.append(task)
        save(context)
        return task
    }

    static func removeFix(_ task: FixItTask, from space: ScannedSpace, context: ModelContext) {
        if task.isDone { setFixDone(task, done: false, in: space, context: context) }
        space.fixItTasks.removeAll { $0.id == task.id }
        context.delete(task)
        save(context)
    }

    /// Marks a fix done or not. Finishing an anchoring fix also answers the room's "Is this
    /// anchored?" question with Yes — the user has just told us it is — which updates the
    /// protection-spot map too. Un-finishing it takes that answer back, but only if this fix gave it.
    static func setFixDone(_ task: FixItTask, done: Bool, in space: ScannedSpace, context: ModelContext) {
        guard task.isDone != done else { return }
        task.completedAt = done ? .now : nil

        if let fix = task.fix, FixKind.anchoringFixes.contains(fix),
           let object = space.objects.first(where: { $0.id == task.subjectID }),
           let question = space.verificationQuestions(for: object).first(where: { $0 == .furnitureAnchored || $0 == .televisionMounted }) {
            if done, space.answer(for: object.id, question: question) != .confirmed {
                task.didConfirmVerification = true
                setVerification(objectID: object.id, question: question, state: .confirmed, in: space, context: context)
            } else if !done, task.didConfirmVerification {
                task.didConfirmVerification = false
                let otherAnchoringDone = space.fixItTasks.contains { other in
                    other.id != task.id && other.subjectID == task.subjectID && other.isDone && (other.fix.map(FixKind.anchoringFixes.contains) ?? false)
                }
                if !otherAnchoringDone {
                    setVerification(objectID: object.id, question: question, state: .unknown, in: space, context: context)
                }
            }
        }
        save(context)
    }
}

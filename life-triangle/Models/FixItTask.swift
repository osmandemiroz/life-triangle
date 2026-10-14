//
//  FixItTask.swift
//  life-triangle
//
//  One fix the user plans to make to one object — "anchor the bookcase",
//  "strap the TV" — and whether it's done. Done fixes feed back into the
//  earthquake simulator, so the room is re-scored with the fix applied.
//

import Foundation
import SwiftData

@Model
final class FixItTask {
    var id: UUID
    /// The scanned object this fix is for.
    var subjectID: UUID = UUID()
    var fixRaw: String
    var addedAt: Date
    var completedAt: Date?
    /// True when completing this fix also answered "Is this anchored?" with Yes, so un-completing
    /// it can take that answer back.
    var didConfirmVerification: Bool = false

    var scannedSpace: ScannedSpace?

    init(subjectID: UUID, fix: FixKind) {
        self.id = UUID()
        self.subjectID = subjectID
        self.fixRaw = fix.rawValue
        self.addedAt = .now
    }

    var fix: FixKind? { FixKind(rawValue: fixRaw) }
    var isDone: Bool { completedAt != nil }
}

extension ScannedSpace {

    var buildingProfile: BuildingProfile? {
        get {
            guard let buildingProfileData else { return nil }
            return try? JSONDecoder().decode(BuildingProfile.self, from: buildingProfileData)
        }
        set {
            buildingProfileData = newValue.flatMap { try? JSONEncoder().encode($0) }
        }
    }

    /// The building details the simulator uses: the user's answers, or a sensible guess from what
    /// was scanned until they've answered.
    var effectiveBuildingProfile: BuildingProfile {
        if let buildingProfile { return buildingProfile }
        var guess = BuildingProfile.default
        guess.roomUse = BuildingProfile.suggestedRoomUse(for: objects.map(\.category))
        return guess
    }

    var quakeSummary: QuakeSummary? {
        get {
            guard let quakeSummaryData else { return nil }
            return try? JSONDecoder().decode(QuakeSummary.self, from: quakeSummaryData)
        }
        set {
            quakeSummaryData = newValue.flatMap { try? JSONEncoder().encode($0) }
        }
    }

    /// Fix-it tasks in a stable order: unfinished first, then by when they were added.
    var sortedFixItTasks: [FixItTask] {
        fixItTasks.sorted {
            if $0.isDone != $1.isDone { return !$0.isDone }
            return $0.addedAt < $1.addedAt
        }
    }

    func fixItTask(for objectID: UUID, fix: FixKind) -> FixItTask? {
        fixItTasks.first { $0.subjectID == objectID && $0.fixRaw == fix.rawValue }
    }

    func fixes(done: Bool) -> [UUID: Set<FixKind>] {
        var result: [UUID: Set<FixKind>] = [:]
        for task in fixItTasks where task.isDone == done {
            guard let fix = task.fix else { continue }
            result[task.subjectID, default: []].insert(fix)
        }
        return result
    }

    /// Everything the earthquake simulator needs about this room.
    func quakeInput() -> QuakeRoomInput {
        var overrides: [UUID: ObjectArchetype] = [:]
        for object in objects {
            if let archetype = object.archetypeOverride { overrides[object.id] = archetype }
        }
        return QuakeRoomInput(
            name: name,
            objects: runtimeObjects(),
            surfaces: runtimeSurfaces(),
            verifications: verificationMap(),
            archetypeOverrides: overrides,
            building: effectiveBuildingProfile,
            completedFixes: fixes(done: true),
            floorTexture: floorTextureData,
            floorTextureTileSize: Float(floorTextureTileSize ?? 0.8)
        )
    }

    /// Where the cover photo was taken from, for drawing the model from the same viewpoint.
    var coverPhotoPose: CameraPose? {
        get { coverPhotoPoseData.flatMap { try? JSONDecoder().decode(CameraPose.self, from: $0) } }
        set { coverPhotoPoseData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }
}

extension StoredObject {
    var archetypeOverride: ObjectArchetype? {
        get { archetypeOverrideRaw.flatMap(ObjectArchetype.init(rawValue:)) }
        set { archetypeOverrideRaw = newValue?.rawValue }
    }
}

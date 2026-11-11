//
//  PersistenceTests.swift
//  life-triangleTests
//
//  SwiftData behavior of RoomPersistenceService and the checklist seeding,
//  against an in-memory store.
//

import Foundation
import SwiftData
import Testing
@testable import life_triangle

@MainActor
struct PersistenceTests {

    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        let schema = Schema([
            ScannedSpace.self, StoredSurface.self, StoredObject.self, UserVerification.self,
            ProtectionZone.self, HazardZone.self, ManualHazard.self, ManualProtectionPoint.self, PreparednessItem.self, FixItTask.self,
        ])
        container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }

    private func makeRoom(objects: [DetectedRoomObject], surfaces: [DetectedSurface] = []) -> ScannedSpace {
        RoomPersistenceService.insertScannedSpace(name: "Test", surfaces: surfaces, objects: objects, isLidarScan: true, worldMapData: nil, context: context)
    }

    /// Regression: `UserVerification` once stored a property named `objectID`, which collides with
    /// `NSManagedObject.objectID` and crashed SwiftData on every save that included an answer.
    @Test func savingAVerificationAnswerSucceeds() throws {
        let table = Fixtures.table(x: 0, z: 0)
        let space = makeRoom(objects: [table])
        RoomPersistenceService.setVerification(objectID: table.id, question: .sturdyTable, state: .confirmed, in: space, context: context)
        try context.save()
        let stored = try context.fetch(FetchDescriptor<UserVerification>())
        #expect(stored.count == 1)
        #expect(stored.first?.subjectID == table.id)
    }

    /// A SafeZone Pro room slot is freed when its room is gone, and kept while the room exists.
    @Test func proRoomSlotsOfMissingRoomsAreReleased() {
        let saved = (ProRoomSlots.freeRoomID, ProRoomSlots.earnedRoomID)
        defer { (ProRoomSlots.freeRoomID, ProRoomSlots.earnedRoomID) = saved }

        let room = makeRoom(objects: [Fixtures.table(x: 0, z: 0)])
        ProRoomSlots.freeRoomID = room.id
        ProRoomSlots.earnedRoomID = UUID()
        RoomPersistenceService.releaseMissingProRooms(context: context)
        #expect(ProRoomSlots.freeRoomID == room.id)
        #expect(ProRoomSlots.earnedRoomID == nil)

        RoomPersistenceService.deleteScannedSpace(room, context: context)
        #expect(ProRoomSlots.freeRoomID == nil)
    }

    @Test func recomputingNeverLeavesStaleZones() {
        let table = Fixtures.table(x: 0, z: 0)
        let space = makeRoom(objects: [table])
        #expect(space.protectionZones.count == 1)

        RoomPersistenceService.setVerification(objectID: table.id, question: .sturdyTable, state: .confirmed, in: space, context: context)
        RoomPersistenceService.setVerification(objectID: table.id, question: .notGlassOrFolding, state: .confirmed, in: space, context: context)

        #expect(space.protectionZones.count == 1)
        #expect(space.protectionZones.first?.type == .verifiedSturdyTable)
        let storedZones = try? context.fetchCount(FetchDescriptor<ProtectionZone>())
        #expect(storedZones == 1)
    }

    @Test func answeringQuestionsReducesUnansweredCount() {
        let table = Fixtures.table(x: 0, z: 0)
        let cabinet = Fixtures.cabinet(x: 3, z: 0)
        let space = makeRoom(objects: [table, cabinet])
        #expect(space.totalQuestionCount == 3)
        #expect(space.unansweredQuestionCount == 3)

        RoomPersistenceService.setVerification(objectID: table.id, question: .sturdyTable, state: .unknown, in: space, context: context)
        // "Not Sure" still counts as answered — it's a deliberate answer, not a skipped question.
        #expect(space.unansweredQuestionCount == 2)
    }

    @Test func changingAnObjectsTypeClearsItsOldAnswers() {
        let table = Fixtures.table(x: 0, z: 0)
        let space = makeRoom(objects: [table])
        RoomPersistenceService.setVerification(objectID: table.id, question: .sturdyTable, state: .confirmed, in: space, context: context)
        #expect(!space.verifications.isEmpty)

        RoomPersistenceService.setObjectCategory(.storage, for: table.id, in: space, context: context)
        #expect(space.verifications.isEmpty)
        #expect(space.objects.first?.userCorrectedCategory == true)
    }

    @Test func safeSpotInsideHazardAreaIsReportedAsNotShown() {
        let window = Fixtures.window(x: 0, z: 0)
        let space = makeRoom(objects: [], surfaces: [window])
        let isShown = RoomPersistenceService.addManualProtectionPoint(position: Vector3D(x: 0, y: 0, z: 0.3), note: "", to: space, context: context)
        #expect(!isShown)
        #expect(space.manualProtectionPoints.count == 1)
    }

    @Test func safeSpotClearOfHazardsBecomesAProtectionZone() {
        let space = makeRoom(objects: [])
        let isShown = RoomPersistenceService.addManualProtectionPoint(position: Vector3D(x: 0, y: 0, z: 0), note: "", to: space, context: context)
        #expect(isShown)
        #expect(space.protectionZones.contains { $0.type == .manualProtectionPoint })
    }

    @Test func checklistSeedingIsIdempotentAndKeepsProgress() throws {
        // Simulates an install from an earlier version that had one completed item.
        let legacy = PreparednessItem(titleKey: "Secure tall furniture to the wall", sortOrder: 0, isDone: true)
        context.insert(legacy)

        PreparednessItem.seedIfNeeded(context: context)
        PreparednessItem.seedIfNeeded(context: context)

        let items = try context.fetch(FetchDescriptor<PreparednessItem>())
        #expect(items.count == PreparednessTask.catalog.count)
        #expect(items.first { $0.titleKey == "Secure tall furniture to the wall" }?.isDone == true)
        #expect(items.allSatisfy { $0.task != nil })
    }
}

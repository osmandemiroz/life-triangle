//
//  RoomDraftTests.swift
//  life-triangleTests
//
//  Rooms drawn by hand on iPhones without LiDAR: they must become the same
//  geometry a scan does, keep everything inside the walls, and feed the
//  safety engine like any other room.
//

import Foundation
import Testing
@testable import life_triangle

struct RoomDraftTests {

    private func isWall(_ surface: DetectedSurface) -> Bool {
        if case .wall = surface.kind { return true } else { return false }
    }

    @Test func starterRoomHasFourWallsAFloorAWindowAndADoor() {
        let surfaces = RoomDraft.starter.surfaces()
        #expect(surfaces.filter(isWall).count == 4)
        #expect(surfaces.contains { $0.kind == .floor })
        #expect(surfaces.contains { $0.kind == .window })
        #expect(surfaces.contains { if case .door = $0.kind { return true } else { return false } })
    }

    @Test func wallsEncloseTheDrawnSize() {
        var draft = RoomDraft()
        draft.resize(width: 5, length: 3, ceilingHeight: 2.8)
        let walls = draft.surfaces().filter(isWall)
        let lengths = walls.map { $0.footprint.halfWidth * 2 }.sorted()
        #expect(lengths == [3, 3, 5, 5])
        #expect(walls.allSatisfy { $0.footprint.maxY == 2.8 })
    }

    @Test func drawnObjectsAreNeverHighConfidence() {
        var draft = RoomDraft.starter
        draft.addItem(.wardrobe)
        draft.addItem(.diningTable)
        #expect(draft.objects().allSatisfy { $0.confidence == .medium })
        #expect(draft.surfaces().allSatisfy { $0.confidence == .medium })
    }

    @Test func wallFurnitureIsPlacedFlushAgainstAWallAndInsideTheRoom() {
        var draft = RoomDraft.starter
        let id = draft.addItem(.wardrobe)
        let item = try! #require(draft.items.first { $0.id == id })
        let bounds = item.planBounds
        let touchesWall = abs(bounds.minX + draft.width / 2) < 0.001 || abs(bounds.maxX - draft.width / 2) < 0.001
            || abs(bounds.minZ + draft.length / 2) < 0.001 || abs(bounds.maxZ - draft.length / 2) < 0.001
        #expect(touchesWall)
        #expect(bounds.minX >= -draft.width / 2 - 0.001 && bounds.maxX <= draft.width / 2 + 0.001)
        #expect(bounds.minZ >= -draft.length / 2 - 0.001 && bounds.maxZ <= draft.length / 2 + 0.001)
    }

    @Test func newFurnitureDoesNotLandOnTopOfExistingFurniture() {
        var draft = RoomDraft.starter
        for kind in [FurnitureKind.bed, .wardrobe, .bookcase, .dresser, .desk, .diningTable, .chair] {
            draft.addItem(kind)
        }
        for (index, item) in draft.items.enumerated() {
            for other in draft.items[(index + 1)...] {
                #expect(!item.overlaps(other), "\(item.kind) overlaps \(other.kind)")
            }
        }
    }

    @Test func movingKeepsFurnitureInsideTheWalls() {
        var draft = RoomDraft()
        let id = draft.addItem(.sofa)
        draft.moveItem(id, toX: 50, z: -50, snapping: false)
        let bounds = try! #require(draft.items.first { $0.id == id }).planBounds
        #expect(bounds.maxX <= draft.width / 2 + 0.001)
        #expect(bounds.minZ >= -draft.length / 2 - 0.001)
    }

    @Test func droppingNearAWallSnapsFlush() {
        var draft = RoomDraft()
        let id = draft.addItem(.diningTable)
        let item = try! #require(draft.items.first { $0.id == id })
        draft.moveItem(id, toX: draft.width / 2 - item.planSize.x / 2 - 0.1, z: 0, snapping: true)
        let moved = try! #require(draft.items.first { $0.id == id })
        #expect(abs(moved.planBounds.maxX - draft.width / 2) < 0.001)
    }

    @Test func wallFurnitureDroppedOnAWallTurnsItsBackToIt() {
        var draft = RoomDraft()
        let id = draft.addItem(.wardrobe)
        // Dragged to the middle of the right wall, still facing the top wall.
        draft.moveItem(id, toX: draft.width / 2 - 0.3, z: 0, snapping: true)
        let item = try! #require(draft.items.first { $0.id == id })
        #expect(item.quarterTurns == RoomDraft.quarterTurns(facingAwayFrom: .right))
        #expect(abs(item.planBounds.maxX - draft.width / 2) < 0.001)
        #expect(item.planSize.z > item.planSize.x, "its long side runs along the wall")
    }

    @Test func rotatingSwapsTheFootprintOnThePlan() {
        var draft = RoomDraft()
        let id = draft.addItem(.bookcase)
        let before = try! #require(draft.items.first { $0.id == id }).planSize
        draft.rotateItem(id)
        let after = try! #require(draft.items.first { $0.id == id }).planSize
        #expect(before.x == after.z && before.z == after.x)
    }

    @Test func wallPiecesHangOnAWallAboveTheFloor() {
        var draft = RoomDraft()
        let id = draft.addItem(.mirror)
        draft.moveItem(id, toX: 0.2, z: 0.1, snapping: false)
        let object = try! #require(draft.objects().first { $0.id == id })
        #expect(object.footprint.minY > 0.5)
        let item = try! #require(draft.items.first { $0.id == id })
        let bounds = item.planBounds
        let onWall = abs(bounds.minX + draft.width / 2) < 0.001 || abs(bounds.maxX - draft.width / 2) < 0.001
            || abs(bounds.minZ + draft.length / 2) < 0.001 || abs(bounds.maxZ - draft.length / 2) < 0.001
        #expect(onWall)
    }

    @Test func tvOnAStandBecomesAStandWithATVStandingOnIt() {
        var draft = RoomDraft()
        draft.addItem(.tvOnStand)
        let objects = draft.objects()
        let stand = try! #require(objects.first { $0.category == .storage })
        let tv = try! #require(objects.first { $0.category == .television })
        #expect(abs(tv.footprint.minY - stand.footprint.maxY) < 0.01)
        #expect(stand.footprint.containsPoint(x: tv.footprint.centerX, z: tv.footprint.centerZ))
        #expect(QuakeBodyBuilder.support(for: tv, among: objects, floorY: 0)?.id == stand.id)
    }

    @Test func shrinkingTheRoomKeepsOpeningsAndFurnitureInside() {
        var draft = RoomDraft.starter
        let id = draft.addItem(.wardrobe)
        draft.resize(width: 2, length: 2)
        let bounds = try! #require(draft.items.first { $0.id == id }).planBounds
        #expect(bounds.maxX <= 1.001 && bounds.minX >= -1.001)
        for opening in draft.openings {
            #expect(opening.offset - opening.width / 2 >= 0)
            #expect(opening.offset + opening.width / 2 <= draft.wallLength(opening.wall))
        }
    }

    @Test func ceilingFittingsHangBelowTheCeiling() {
        var draft = RoomDraft()
        draft.resize(ceilingHeight: 2.5)
        let id = draft.addItem(.ceilingLight)
        let object = try! #require(draft.objects().first { $0.id == id })
        #expect(object.footprint.maxY < 2.5)
        #expect(object.footprint.minY > 1.8)
    }

    @Test func aDrawnRoomFeedsTheSafetyEngine() {
        var draft = RoomDraft.starter
        let bookcase = draft.addItem(.bookcase)
        let table = draft.addItem(.diningTable)
        // Well away from the bookcase and the window, both on the top wall.
        draft.moveItem(table, toX: 1.0, z: 0.9, snapping: false)
        let input = SafetyAssessmentInput(objects: draft.objects(), surfaces: draft.surfaces())
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.hazardZones.contains { $0.relatedObjectID == bookcase })
        #expect(result.protectionZones.contains { $0.relatedObjectID == table })
    }
}

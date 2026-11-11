//
//  ProAccessTests.swift
//  life-triangleTests
//
//  Who may open the earthquake simulator for a room, with and without
//  SafeZone Pro.
//

import Foundation
import Testing
@testable import life_triangle

struct ProAccessTests {

    private let bedroom = UUID()
    private let kitchen = UUID()
    private let hallway = UUID()

    private func access(
        _ room: UUID,
        isPro: Bool = false,
        free: UUID? = nil,
        earned: UUID? = nil,
        drills: Int = 0,
        fixes: Int = 0
    ) -> QuakeLabAccess {
        ProAccessPolicy.access(roomID: room, isPro: isPro, freeRoomID: free, earnedRoomID: earned, drillCount: drills, doneFixCount: fixes)
    }

    @Test func proOpensEveryRoom() {
        #expect(access(kitchen, isPro: true, free: bedroom) == .open)
        #expect(access(hallway, isPro: true, free: bedroom, earned: kitchen) == .open)
    }

    @Test func theFirstRoomIsOfferedAsTheFreeRoom() {
        #expect(access(bedroom) == .claimFreeRoom)
    }

    @Test func theFreeRoomStaysOpen() {
        #expect(access(bedroom, free: bedroom) == .open)
    }

    @Test func aSecondRoomNeedsProUntilOneIsEarned() {
        #expect(access(kitchen, free: bedroom) == .needsPro)
        #expect(access(kitchen, free: bedroom, drills: 1, fixes: 2) == .needsPro)
        #expect(access(kitchen, free: bedroom, drills: 0, fixes: 5) == .needsPro)
    }

    @Test func aDrillAndThreeFixesEarnASecondRoom() {
        #expect(access(kitchen, free: bedroom, drills: 1, fixes: 3) == .claimEarnedRoom)
    }

    @Test func theEarnedRoomStaysOpenAndOnlyOneIsEarned() {
        #expect(access(kitchen, free: bedroom, earned: kitchen, drills: 1, fixes: 3) == .open)
        #expect(access(hallway, free: bedroom, earned: kitchen, drills: 5, fixes: 20) == .needsPro)
    }

    @Test func fixesAreOnlyCountedWhenTheAnswerDependsOnThem() {
        var counted = 0
        func count() -> Int { counted += 1; return 3 }
        _ = ProAccessPolicy.access(roomID: bedroom, isPro: true, freeRoomID: nil, earnedRoomID: nil, drillCount: 1, doneFixCount: count())
        _ = ProAccessPolicy.access(roomID: bedroom, isPro: false, freeRoomID: bedroom, earnedRoomID: nil, drillCount: 1, doneFixCount: count())
        _ = ProAccessPolicy.access(roomID: kitchen, isPro: false, freeRoomID: nil, earnedRoomID: nil, drillCount: 1, doneFixCount: count())
        #expect(counted == 0)
        _ = ProAccessPolicy.access(roomID: kitchen, isPro: false, freeRoomID: bedroom, earnedRoomID: nil, drillCount: 1, doneFixCount: count())
        #expect(counted == 1)
    }

    /// Deleting a room frees its slot, so a badly scanned room can be scanned again; other slots stay.
    @MainActor
    @Test func releasingARoomFreesOnlyItsSlot() {
        let saved = (ProRoomSlots.freeRoomID, ProRoomSlots.earnedRoomID)
        defer { (ProRoomSlots.freeRoomID, ProRoomSlots.earnedRoomID) = saved }

        ProRoomSlots.freeRoomID = bedroom
        ProRoomSlots.earnedRoomID = kitchen
        ProRoomSlots.release([bedroom, hallway])
        #expect(ProRoomSlots.freeRoomID == nil)
        #expect(ProRoomSlots.earnedRoomID == kitchen)
    }
}

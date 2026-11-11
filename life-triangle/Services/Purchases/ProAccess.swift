//
//  ProAccess.swift
//  life-triangle
//
//  Who may open the earthquake simulator for a room. Safety guidance is never
//  part of this: Earthquake Mode, every room's protection spots and hazards,
//  the drill, and the guides are free for everyone. SafeZone Pro adds the
//  simulator — and with it the fix-it plan and the PDF report, which come
//  from a simulation — to every room.
//
//  Without Pro:
//  - the first room the user chooses to simulate is fully unlocked;
//  - a second room is earned by preparing: one finished drill and three fixes
//    marked done;
//  - the demo rooms are always open.
//

import Foundation

/// What happens when someone asks to open the earthquake simulator for a room.
nonisolated enum QuakeLabAccess: Equatable, Sendable {
    /// Open it.
    case open
    /// No free room is chosen yet: offer this one.
    case claimFreeRoom
    /// The free room is taken but a second room has been earned: offer this one.
    case claimEarnedRoom
    /// Show the SafeZone Pro screen.
    case needsPro
}

nonisolated enum ProAccessPolicy {
    /// Finished practice drills needed to earn a second room.
    static let drillsToEarnRoom = 1
    /// Fixes marked done needed to earn a second room.
    static let fixesToEarnRoom = 3

    static func access(
        roomID: UUID,
        isPro: Bool,
        freeRoomID: UUID?,
        earnedRoomID: UUID?,
        drillCount: Int,
        doneFixCount: @autoclosure () -> Int
    ) -> QuakeLabAccess {
        if isPro || roomID == freeRoomID || roomID == earnedRoomID { return .open }
        if freeRoomID == nil { return .claimFreeRoom }
        // Counting fixes means a fetch, so it only happens when the answer depends on it.
        if earnedRoomID == nil && hasEarnedRoom(drillCount: drillCount, doneFixCount: doneFixCount()) {
            return .claimEarnedRoom
        }
        return .needsPro
    }

    static func hasEarnedRoom(drillCount: Int, doneFixCount: Int) -> Bool {
        drillCount >= drillsToEarnRoom && doneFixCount >= fixesToEarnRoom
    }
}

/// The two rooms that are unlocked without Pro, kept per device. Deleting a room frees its slot,
/// so a room that was scanned badly can be scanned again.
enum ProRoomSlots {
    static let freeRoomKey = "proFreeRoomID"
    static let earnedRoomKey = "proEarnedRoomID"

    static var freeRoomID: UUID? {
        get { uuid(forKey: freeRoomKey) }
        set { set(newValue, forKey: freeRoomKey) }
    }

    static var earnedRoomID: UUID? {
        get { uuid(forKey: earnedRoomKey) }
        set { set(newValue, forKey: earnedRoomKey) }
    }

    /// Frees any slot held by these rooms.
    static func release(_ roomIDs: some Sequence<UUID>) {
        let ids = Set(roomIDs)
        if let free = freeRoomID, ids.contains(free) { freeRoomID = nil }
        if let earned = earnedRoomID, ids.contains(earned) { earnedRoomID = nil }
    }

    private static func uuid(forKey key: String) -> UUID? {
        UserDefaults.standard.string(forKey: key).flatMap(UUID.init(uuidString:))
    }

    private static func set(_ id: UUID?, forKey key: String) {
        UserDefaults.standard.set(id?.uuidString, forKey: key)
    }
}

//
//  QuakeLabAccessGate.swift
//  life-triangle
//
//  Every way into the earthquake simulator for a scanned room goes through
//  here. It opens the simulator, offers the free (or earned) room, or shows
//  SafeZone Pro. After a purchase made from here, the simulator opens on its
//  own. The demo rooms don't come through here: they're always open.
//

import SwiftData
import SwiftUI

/// A request to open the earthquake simulator for one room. `payload` is whatever the caller
/// needs to open it (the room itself, or which panel to start on).
struct QuakeLabRequest<Payload: Equatable>: Identifiable, Equatable {
    let id = UUID()
    let roomID: UUID
    let roomName: String
    let payload: Payload
}

extension View {
    /// Settles `request` whenever it's set: calls `onOpen` once the room may be simulated.
    func quakeLabAccess<Payload: Equatable>(
        _ request: Binding<QuakeLabRequest<Payload>?>,
        onOpen: @escaping (Payload) -> Void
    ) -> some View {
        modifier(QuakeLabAccessGate(request: request, onOpen: onOpen))
    }
}

private struct QuakeLabAccessGate<Payload: Equatable>: ViewModifier {
    @Binding var request: QuakeLabRequest<Payload>?
    let onOpen: (Payload) -> Void

    @Environment(ProStore.self) private var proStore
    @Environment(\.modelContext) private var modelContext
    @AppStorage(StorageKey.drillCount) private var drillCount = 0

    @State private var claim: Claim?
    @State private var paywallRequest: QuakeLabRequest<Payload>?
    /// The room to open if SafeZone Pro is bought before the Pro screen closes.
    @State private var roomAwaitingPro: QuakeLabRequest<Payload>?

    private struct Claim: Equatable {
        enum Kind { case free, earned }
        let kind: Kind
        let request: QuakeLabRequest<Payload>
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { _, newValue in
                guard let newValue else { return }
                request = nil
                settle(newValue)
            }
            .confirmationDialog(
                claimTitle,
                isPresented: Binding(get: { claim != nil }, set: { if !$0 { claim = nil } }),
                titleVisibility: .visible,
                presenting: claim
            ) { claim in
                Button(String(localized: "Use This Room")) { use(claim) }
                Button(String(localized: "Not Now"), role: .cancel) {}
            } message: { claim in
                Text(claimMessage(claim))
            }
            .sheet(item: $paywallRequest, onDismiss: openAfterPurchase) { request in
                ProPaywallView(entry: .lockedRoom(id: request.roomID, name: request.roomName))
            }
    }

    private func settle(_ request: QuakeLabRequest<Payload>) {
        let access = ProAccessPolicy.access(
            roomID: request.roomID,
            isPro: proStore.isPro,
            freeRoomID: ProRoomSlots.freeRoomID,
            earnedRoomID: ProRoomSlots.earnedRoomID,
            drillCount: drillCount,
            doneFixCount: RoomPersistenceService.doneFixCount(context: modelContext)
        )
        switch access {
        case .open:
            onOpen(request.payload)
        case .claimFreeRoom:
            claim = Claim(kind: .free, request: request)
        case .claimEarnedRoom:
            claim = Claim(kind: .earned, request: request)
        case .needsPro:
            roomAwaitingPro = request
            paywallRequest = request
        }
    }

    private func use(_ claim: Claim) {
        switch claim.kind {
        case .free: ProRoomSlots.freeRoomID = claim.request.roomID
        case .earned: ProRoomSlots.earnedRoomID = claim.request.roomID
        }
        // A full-screen cover presented while the dialog is still animating away is dropped
        // (the dialog is a popover on iOS 26), so open the simulator once it has gone.
        let payload = claim.request.payload
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            onOpen(payload)
        }
    }

    private func openAfterPurchase() {
        defer { roomAwaitingPro = nil }
        if proStore.isPro, let roomAwaitingPro {
            onOpen(roomAwaitingPro.payload)
        }
    }

    private var claimTitle: String {
        guard let claim else { return "" }
        switch claim.kind {
        case .free: return String(localized: "Make “\(claim.request.roomName)” your free room?")
        case .earned: return String(localized: "You've earned a second room")
        }
    }

    private func claimMessage(_ claim: Claim) -> String {
        switch claim.kind {
        case .free:
            return String(localized: "The earthquake simulator, fix-it plan, and PDF report are free for one room. Choose the room you spend the most time in, such as where you sleep. Protection spots stay free for every room.")
        case .earned:
            return String(localized: "You practiced the drill and finished \(ProAccessPolicy.fixesToEarnRoom) fixes. Use your earned room for “\(claim.request.roomName)”?")
        }
    }
}

//
//  ProPaywallView.swift
//  life-triangle
//
//  SafeZone Pro: what it adds, what stays free, how to earn a second room
//  without paying, and the one-time purchase. Opened from Settings, or when a
//  room's earthquake test needs Pro. Never shown during Earthquake Mode, the
//  drill, onboarding, or the guides.
//

import SwiftData
import SwiftUI

struct ProPaywallView: View {
    /// The room whose earthquake test led here, if any.
    var lockedRoomName: String?

    @Environment(ProStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(StorageKey.drillCount) private var drillCount = 0
    @State private var doneFixCount = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if store.isPro {
                        unlockedCard
                    } else {
                        benefitsCard
                    }
                    alwaysFreeCard
                    if !store.isPro && ProRoomSlots.earnedRoomID == nil {
                        earnCard
                    }
                    if !store.isPro {
                        purchaseSection
                    }
                }
                .screenContent()
            }
            .scrollIndicators(.hidden)
            .background(Color.screenBackground)
            .screenTitle(String(localized: "SafeZone Pro"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Close")) { dismiss() }
                        .accessibilityIdentifier("pro.close")
                }
            }
        }
        .task {
            store.message = nil
            doneFixCount = RoomPersistenceService.doneFixCount(context: modelContext)
            await store.loadProduct()
        }
        .onChange(of: store.isPro) { _, isPro in
            // Bought from a room's test: go straight back so the simulator can open.
            if isPro && lockedRoomName != nil { dismiss() }
        }
    }

    // MARK: Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            IconWell(symbol: "house.fill", tint: .actionOrange, size: 60)
            Text(String(localized: "Make every room safer"))
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var subtitle: String {
        if let lockedRoomName, !store.isPro {
            return String(localized: "Your free room stays free. SafeZone Pro brings the earthquake simulator to “\(lockedRoomName)” and every other room.")
        }
        return String(localized: "One purchase brings the earthquake simulator to every room in your home.")
    }

    private var benefitsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            IconBulletRow(
                systemImage: "waveform.path",
                title: String(localized: "Earthquake simulator for every room"),
                detail: String(localized: "See what would slide, tip over, or fall, ranked by danger."),
                tint: .actionOrange
            )
            IconBulletRow(
                systemImage: "wrench.and.screwdriver.fill",
                title: String(localized: "A fix-it plan for the whole home"),
                detail: String(localized: "Tick off each fix and watch the room's result improve."),
                tint: .actionOrange
            )
            IconBulletRow(
                systemImage: "doc.richtext",
                title: String(localized: "A PDF report for every room"),
                detail: String(localized: "Share it with your family, landlord, or building manager."),
                tint: .actionOrange
            )
            IconBulletRow(
                systemImage: "person.3.fill",
                title: String(localized: "Shared with your family"),
                detail: String(localized: "One purchase covers everyone in your Apple family."),
                tint: .actionOrange
            )
        }
        .cardSurface()
    }

    private var unlockedCard: some View {
        IconBulletRow(
            systemImage: "checkmark.seal.fill",
            title: String(localized: "SafeZone Pro is unlocked"),
            detail: store.isFamilyShared
                ? String(localized: "Shared with you by a member of your family. Every room can use the earthquake simulator.")
                : String(localized: "Every room can use the earthquake simulator. Thank you for supporting SafeZone AR."),
            tint: .safeEmerald
        )
        .cardSurface()
    }

    private var alwaysFreeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            TagChip(text: String(localized: "Always free"), tint: .safeEmerald)
            Text(String(localized: "Earthquake Mode, the protection spots and hazards for every room, the drill, and the guides are free for everyone."))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    private var earnCard: some View {
        let drillDone = drillCount >= ProAccessPolicy.drillsToEarnRoom
        let fixesDone = min(doneFixCount, ProAccessPolicy.fixesToEarnRoom)
        let earned = ProAccessPolicy.hasEarnedRoom(drillCount: drillCount, doneFixCount: doneFixCount)

        return VStack(alignment: .leading, spacing: 12) {
            Text(earned ? String(localized: "You've earned a second room") : String(localized: "Or earn a second room"))
                .font(.headline)
            Text(earned
                 ? String(localized: "Open the earthquake test on any room to use it.")
                 : String(localized: "Prepare, and a second room unlocks for free."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            EarnStepRow(title: String(localized: "Finish a practice drill"), isDone: drillDone)
            EarnStepRow(
                title: String(localized: "Mark \(ProAccessPolicy.fixesToEarnRoom) fixes as done (\(fixesDone) of \(ProAccessPolicy.fixesToEarnRoom))"),
                isDone: fixesDone >= ProAccessPolicy.fixesToEarnRoom
            )
        }
        .cardSurface()
    }

    private var purchaseSection: some View {
        VStack(spacing: 12) {
            Button {
                Task { await store.purchase() }
            } label: {
                if store.activity == .purchasing {
                    ProgressView()
                } else if let price = store.priceText {
                    Text(String(localized: "Unlock for \(price)"))
                } else {
                    Text(String(localized: "Unlock SafeZone Pro"))
                }
            }
            .buttonStyle(.pill(.brand))
            .disabled(store.package == nil || store.activity != .idle)
            .accessibilityIdentifier("pro.purchase")

            Text(String(localized: "One-time purchase. No subscription."))
                .font(.footnote)
                .foregroundStyle(.secondary)

            if store.package == nil && !store.isLoadingProduct {
                Button(String(localized: "Try Loading Again")) {
                    Task { await store.loadProduct() }
                }
                .font(.footnote.weight(.semibold))
            }

            if let message = store.message {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(Color.safeRed)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task { await store.restore() }
            } label: {
                if store.activity == .restoring {
                    ProgressView()
                } else {
                    Text(String(localized: "Restore Purchases"))
                }
            }
            .buttonStyle(.pill(.tonal))
            .disabled(store.activity != .idle)
            .accessibilityIdentifier("pro.restore")
        }
        .frame(maxWidth: .infinity)
    }
}

/// One step toward earning a second room, ticked once it's done.
private struct EarnStepRow: View {
    let title: String
    let isDone: Bool

    var body: some View {
        Label {
            Text(title)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isDone ? Color.safeEmerald : Color.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done yet"))
    }
}

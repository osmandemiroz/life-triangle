//
//  SettingsView.swift
//  life-triangle
//

import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @AppStorage(HapticsService.enabledKey) private var hapticsEnabled = true
    @AppStorage(StorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = true
    @AppStorage(StorageKey.hideGettingStarted) private var hideGettingStarted = false
    @AppStorage(ScanEngineKind.storageKey) private var scanEngine = ScanEngineKind.roomPlan
    @AppStorage(ScanCapture.enabledKey) private var savesScanCaptures = false
    @Query private var spaces: [ScannedSpace]

    @Environment(ProStore.self) private var proStore

    @State private var isConfirmingChecklistReset = false
    @State private var isConfirmingDeleteAll = false
    @State private var isShowingPro = false

    var body: some View {
        List {
            Section {
                Button { isShowingPro = true } label: {
                    LabeledContent {
                        Text(proStore.isPro ? String(localized: "Unlocked") : String(localized: "One-time purchase"))
                    } label: {
                        Label(String(localized: "SafeZone Pro"), systemImage: "house.fill")
                    }
                }
                .accessibilityIdentifier("settings.pro")
            } footer: {
                Text(String(localized: "Earthquake Mode and every room's protection spots are always free."))
            }

            Section {
                Link(destination: AppLinks.writeReview) {
                    Label(String(localized: "Rate SafeZone AR"), systemImage: "star.bubble")
                }
                ShareLink(
                    item: AppLinks.appStore,
                    subject: Text(String(localized: "SafeZone AR")),
                    message: Text(AppShareMessage.general)
                ) {
                    Label(String(localized: "Share with Family and Friends"), systemImage: "square.and.arrow.up")
                }
            } header: {
                Text(String(localized: "Support SafeZone AR"))
            } footer: {
                Text(String(localized: "A rating helps other people find the app before the next earthquake."))
            }

            Section(String(localized: "Help")) {
                Button { router.push(.howToUse) } label: {
                    Label(String(localized: "How to Use"), systemImage: "questionmark.circle")
                }
                Button { router.push(.lifeTriangleGuide) } label: {
                    Label(String(localized: "Life Triangle or Drop, Cover, Hold On?"), systemImage: "triangle")
                }
                Button {
                    hideGettingStarted = false
                    router.popToRoot()
                    hasCompletedOnboarding = false
                } label: {
                    Label(String(localized: "Show Introduction Again"), systemImage: "sparkles")
                }
            }

            Section {
                Toggle(isOn: $hapticsEnabled) {
                    Label(String(localized: "Haptic Feedback"), systemImage: "iphone.radiowaves.left.and.right")
                }
            } header: {
                Text(String(localized: "Preferences"))
            } footer: {
                Text(String(localized: "Vibrations mark each step of the drill, the start of Earthquake Mode, and the shaking in the earthquake simulator."))
            }

            Section(String(localized: "About")) {
                Button { router.push(.sources) } label: {
                    Label(String(localized: "Safety Guidance & Sources"), systemImage: "book.closed")
                }
                Button { router.push(.quakeMethod) } label: {
                    Label(String(localized: "How the Earthquake Simulator Works"), systemImage: "waveform.path")
                }
                Button { router.push(.privacy) } label: {
                    Label(String(localized: "Privacy"), systemImage: "lock.shield")
                }
                LabeledContent(String(localized: "Version"), value: appVersion)
            }

            Section {
                Button(String(localized: "Reset Prepare Home Checklist")) {
                    isConfirmingChecklistReset = true
                }
                Button(String(localized: "Delete All Rooms"), role: .destructive) {
                    isConfirmingDeleteAll = true
                }
                .disabled(spaces.isEmpty)
            } header: {
                Text(String(localized: "Data"))
            } footer: {
                Text(String(localized: "Everything is stored only on this iPhone. Deleting the app also deletes all of it."))
            }

            #if DEBUG
            Section {
                Button(String(localized: "Spatial Debug Mode")) { router.push(.debugSpatial) }
                Button(String(localized: "Add Sample Room")) {
                    SampleRoomFactory.insertSampleRoom(context: modelContext)
                }
                Picker(String(localized: "Scanner"), selection: $scanEngine) {
                    ForEach(ScanEngineKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                if scanEngine == .safeZone {
                    Toggle(String(localized: "Save Scan Data"), isOn: $savesScanCaptures)
                    if let capture = ScanCapture.latestFile {
                        ShareLink(item: capture) {
                            Label(String(localized: "Share Last Scan Data"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            } header: {
                Text(String(localized: "Developer"))
            } footer: {
                Text(scanEngine.summary)
            }
            #endif

            Section {
                Text(String(localized: "SafeZone AR evaluates visible room geometry and objects. It cannot assess a building's structural integrity or predict earthquake damage."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.primary)
        .scrollContentBackground(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Settings"), subtitle: String(localized: "SafeZone AR"))
        .sheet(isPresented: $isShowingPro) {
            ProPaywallView()
        }
        .confirmationDialog(String(localized: "Reset the checklist?"), isPresented: $isConfirmingChecklistReset, titleVisibility: .visible) {
            Button(String(localized: "Reset Checklist"), role: .destructive) {
                PreparednessItem.resetAll(context: modelContext)
            }
        } message: {
            Text(String(localized: "All steps will be marked as not done."))
        }
        .confirmationDialog(String(localized: "Delete all rooms?"), isPresented: $isConfirmingDeleteAll, titleVisibility: .visible) {
            Button(String(localized: "Delete All Rooms"), role: .destructive) {
                RoomPersistenceService.deleteAllScannedSpaces(context: modelContext)
            }
        } message: {
            Text(String(localized: "Every saved room and its safety map will be removed from this iPhone. This can't be undone."))
        }
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
        return "\(version) (\(build))"
    }
}

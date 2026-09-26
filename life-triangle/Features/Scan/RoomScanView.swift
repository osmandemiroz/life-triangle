//
//  RoomScanView.swift
//  life-triangle
//
//  Spec §22 Screen 3 — live RoomPlan capture, with plain-language coaching,
//  a way out at any time, and a naming step so saved rooms are easy to find.
//

import RoomPlan
import SwiftUI
import UIKit

struct RoomScanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router

    /// Created on appear rather than as a `@State` default: SwiftUI evaluates that default on every
    /// init of this view, and each evaluation would build a new `RoomCaptureView` and AR session.
    @State private var manager: RoomScanManager?
    @State private var isNaming = false
    @State private var isConfirmingCancel = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let manager {
                RoomCaptureRepresentable(captureView: manager.captureView)
                    .ignoresSafeArea()
                overlay(for: manager)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(String(localized: "Cancel")) {
                    if manager?.scanState == .scanning && (manager?.wallCount ?? 0) > 0 {
                        isConfirmingCancel = true
                    } else {
                        cancel()
                    }
                }
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            guard manager == nil else { return }
            let manager = RoomScanManager()
            self.manager = manager
            manager.startSession()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if manager?.scanState == .scanning || manager?.scanState == .processing {
                manager?.cancelSession()
            }
        }
        .onChange(of: manager?.scanState) { _, newValue in
            // Scanning can take a few minutes; don't let the screen lock mid-scan.
            UIApplication.shared.isIdleTimerDisabled = newValue == .scanning
            if newValue == .completed { isNaming = true }
        }
        .sheet(isPresented: $isNaming) {
            NameRoomSheet(onSave: saveScan)
                .interactiveDismissDisabled()
        }
        .confirmationDialog(String(localized: "Stop scanning?"), isPresented: $isConfirmingCancel, titleVisibility: .visible) {
            Button(String(localized: "Discard Scan"), role: .destructive) { cancel() }
            Button(String(localized: "Keep Scanning"), role: .cancel) {}
        } message: {
            Text(String(localized: "This scan won't be saved."))
        }
    }

    @ViewBuilder
    private func overlay(for manager: RoomScanManager) -> some View {
        VStack(spacing: 12) {
            if manager.scanState == .scanning {
                instructionBar(manager)
            }
            Spacer()
            if manager.scanState != .completed && manager.scanState != .idle {
                controls(manager)
            }
        }
        .padding()
    }

    private func instructionBar(_ manager: RoomScanManager) -> some View {
        Label {
            Text(manager.latestInstructionText ?? String(localized: "Move slowly and capture all walls, windows, and furniture"))
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
        } icon: {
            Image(systemName: "viewfinder")
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(.black.opacity(0.55), in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder
    private func controls(_ manager: RoomScanManager) -> some View {
        VStack(spacing: 14) {
            switch manager.scanState {
            case .scanning:
                HStack(spacing: 12) {
                    statPill(String(localized: "Walls"), manager.wallCount, symbol: "square.split.2x1")
                    statPill(String(localized: "Windows"), manager.windowCount, symbol: "window.casement")
                    statPill(String(localized: "Objects"), manager.objectCount, symbol: "sofa")
                }
                if manager.wallCount < 3 {
                    Text(String(localized: "Keep going until all the walls are outlined."))
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Button {
                    manager.finishSession()
                } label: {
                    Label(String(localized: "Finish Scan"), systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.actionGreen)
                .controlSize(.large)
                .disabled(manager.wallCount == 0 && manager.objectCount == 0)

            case .processing:
                ProgressView {
                    Text(String(localized: "Building your room model…"))
                        .foregroundStyle(.white)
                }
                .tint(.white)
                .padding(.vertical, 8)

            case .failed(let message):
                Label(String(localized: "The scan didn't finish"), systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.safeAmber)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                Button {
                    manager.startSession()
                } label: {
                    Label(String(localized: "Try Again"), systemImage: "arrow.clockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.actionGreen)
                .controlSize(.large)

            case .completed, .idle:
                EmptyView()
            }
        }
        .padding(16)
        .background(.black.opacity(0.55), in: .rect(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    private func statPill(_ title: String, _ count: Int, symbol: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.caption)
            Text(count, format: .number).font(.title3.bold().monospacedDigit())
            Text(title).font(.caption2)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func cancel() {
        manager?.cancelSession()
        dismiss()
    }

    private func saveScan(named name: String) {
        guard let manager, let room = manager.capturedRoom else { return }
        let space = RoomPersistenceService.createScannedSpace(
            from: room, name: name, isLidarScan: true, worldMapData: manager.worldMapData, context: modelContext
        )
        isNaming = false
        router.showNewScan(space)
    }
}

/// Asked right after scanning, while the user still knows which room they're in.
private struct NameRoomSheet: View {
    var onSave: (String) -> Void
    @State private var name = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String(localized: "e.g. Living Room"), text: $name)
                        .focused($isFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                } header: {
                    Text(String(localized: "Which room is this?"))
                } footer: {
                    RoomNameSuggestions(name: $name)
                }
            }
            .navigationTitle(String(localized: "Scan Complete"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save"), action: save)
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(trimmed.isEmpty ? String(localized: "New Room") : trimmed)
    }
}

private struct RoomCaptureRepresentable: UIViewRepresentable {
    let captureView: RoomCaptureView
    func makeUIView(context: Context) -> RoomCaptureView { captureView }
    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

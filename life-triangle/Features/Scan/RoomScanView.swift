//
//  RoomScanView.swift
//  life-triangle
//
//  Spec §22 Screen 3 — live room capture, with plain-language coaching,
//  a way out at any time, and a naming step so saved rooms are easy to find.
//  Works with either scanner (Settings → Scanner); the app's own detector
//  is the default, and also names what it recognizes as it goes.
//

import SwiftData
import SwiftUI
import UIKit

struct RoomScanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @AppStorage(ScanEngineKind.storageKey) private var engineKind = ScanEngineKind.safeZone

    /// Created on appear rather than as a `@State` default: SwiftUI evaluates that default on every
    /// init of this view, and each evaluation would build a new camera view and AR session.
    @State private var manager: (any RoomScanEngine)?
    @State private var isNaming = false
    @State private var isConfirmingCancel = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let manager {
                CameraViewRepresentable(view: manager.cameraView)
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
            let manager = engineKind.makeEngine()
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
            NameRoomSheet(suggestedName: manager?.output?.suggestedRoomName, onSave: saveScan)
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
    private func overlay(for manager: any RoomScanEngine) -> some View {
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

    private func instructionBar(_ manager: any RoomScanEngine) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "viewfinder")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.brandOrange, in: .circle)
                    .symbolEffect(.pulse, options: .repeat(.continuous))
                    .accessibilityHidden(true)
                Text(manager.latestInstructionText ?? String(localized: "Move slowly and capture all walls, windows, and furniture"))
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.opacity)
                    .animation(.smooth, value: manager.latestInstructionText)
            }
            .padding(10)
            .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))

            if !manager.recentFinds.isEmpty {
                RecentFindsRow(categories: manager.recentFinds)
                    .transition(.opacity)
            }

            if manager.frameRecorder.keyframeCount > 0 {
                Label(String(localized: "Capturing colors · \(manager.frameRecorder.keyframeCount) views"), systemImage: "eyedropper.halffull")
                    .font(.caption.weight(.semibold))
                    .contentTransition(.numericText())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .glassEffect(.regular, in: .capsule)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.lively, value: manager.frameRecorder.keyframeCount > 0)
        .animation(.lively, value: manager.recentFinds)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder
    private func controls(_ manager: any RoomScanEngine) -> some View {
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
                }
                .buttonStyle(.pill(.brand))
                .disabled(manager.wallCount == 0 && manager.objectCount == 0)

            case .processing:
                VStack(spacing: 10) {
                    SeismographLine(color: .brandOrange, lineWidth: 2)
                        .frame(height: 34)
                    Text(String(localized: "Building your room model…"))
                        .font(.headline)
                    Text(String(localized: "Shapes from the scan, colors from the camera."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)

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
                }
                .buttonStyle(.pill(.brand))

            case .completed, .idle:
                EmptyView()
            }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 30, style: .continuous))
        .environment(\.colorScheme, .dark)
        .animation(.lively, value: manager.scanState)
    }

    private func statPill(_ title: String, _ count: Int, symbol: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.caption).foregroundStyle(Color.brandOrange)
            Text(count, format: .number)
                .font(.title3.bold().monospacedDigit())
                .contentTransition(.numericText(value: Double(count)))
                .animation(.lively, value: count)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func cancel() {
        manager?.cancelSession()
        dismiss()
    }

    private func saveScan(named name: String) async {
        guard let manager, let output = manager.output else { return }
        // Usually done by now: the colors are read while the user names the room.
        let appearance = await manager.appearance()
        let space = RoomPersistenceService.createScannedSpace(
            from: output, name: name, isLidarScan: true, worldMapData: manager.worldMapData, appearance: appearance, context: modelContext
        )
        isNaming = false
        router.showNewScan(space)
    }
}

/// Asked right after scanning, while the user still knows which room they're in.
private struct NameRoomSheet: View {
    var suggestedName: String?
    var onSave: (String) async -> Void
    @State private var name = ""
    @State private var isSaving = false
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
            .scrollContentBackground(.hidden)
            .screenTitle(String(localized: "Scan Complete"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(String(localized: "Save"), action: save)
                    }
                }
            }
            .onAppear {
                if name.isEmpty, let suggestedName { name = suggestedName }
                isFocused = true
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { await onSave(trimmed.isEmpty ? String(localized: "New Room") : trimmed) }
    }
}

/// What the scanner has recognized so far, newest first, so it's clear it is working.
private struct RecentFindsRow: View {
    let categories: [RoomObjectCategory]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(categories, id: \.self) { category in
                Label(category.displayName, systemImage: category.symbolName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "Recognized: \(categories.map(\.displayName).formatted(.list(type: .and)))"))
    }
}

private struct CameraViewRepresentable: UIViewRepresentable {
    let view: UIView
    func makeUIView(context: Context) -> UIView { view }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

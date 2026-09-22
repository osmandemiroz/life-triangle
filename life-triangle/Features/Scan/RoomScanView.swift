//
//  RoomScanView.swift
//  life-triangle
//
//  Spec §22 Screen 3 — live RoomPlan capture.
//

import RoomPlan
import SwiftUI

struct RoomScanView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var manager = RoomScanManager()
    @State private var createdSpace: ScannedSpace?
    @State private var roomName: String = String(localized: "New Room")

    var body: some View {
        ZStack {
            RoomCaptureRepresentable(captureView: manager.captureView)
                .ignoresSafeArea()

            VStack {
                instructionBar
                Spacer()
                controls
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(manager.scanState == .scanning)
        .onAppear { manager.startSession() }
        .onDisappear {
            if manager.scanState == .scanning { manager.cancelSession() }
        }
        .onChange(of: manager.scanState) { _, newValue in
            if newValue == .completed, let room = manager.capturedRoom {
                finalizeScan(room)
            }
        }
        .navigationDestination(item: $createdSpace) { space in
            RoomReviewView(space: space)
        }
    }

    private var instructionBar: some View {
        HStack {
            Image(systemName: "arkit")
            Text(manager.latestInstructionText ?? String(localized: "Move slowly and capture all walls, windows, and furniture"))
                .font(.subheadline)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var controls: some View {
        VStack(spacing: 16) {
            HStack(spacing: 20) {
                statPill(String(localized: "Walls"), manager.wallCount)
                statPill(String(localized: "Objects"), manager.objectCount)
            }

            switch manager.scanState {
            case .scanning:
                Button {
                    manager.finishSession()
                } label: {
                    Text(String(localized: "Finish Scan"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.safeEmerald)
                .controlSize(.large)

            case .processing:
                ProgressView(String(localized: "Processing scan…"))

            case .failed(let message):
                Text(message)
                    .foregroundStyle(Color.safeRed)

            case .completed, .idle:
                EmptyView()
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func statPill(_ title: String, _ count: Int) -> some View {
        VStack {
            Text("\(count)").font(.title3.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func finalizeScan(_ room: CapturedRoom) {
        let space = RoomPersistenceService.createScannedSpace(
            from: room, name: roomName, isLidarScan: true, thumbnail: nil, context: modelContext
        )
        createdSpace = space
    }
}

private struct RoomCaptureRepresentable: UIViewRepresentable {
    let captureView: RoomCaptureView
    func makeUIView(context: Context) -> RoomCaptureView { captureView }
    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

//
//  CompatibilityCheckView.swift
//  life-triangle
//
//  Spec §22 Screen 2. Never fakes automatic high-confidence detection on
//  unsupported hardware (spec §7).
//

import SwiftUI

struct CompatibilityCheckView: View {
    @State private var summary: DeviceCapabilitySummary?
    @State private var isRequestingPermission = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let summary {
                    statusCard(for: summary)
                    if summary.isFullSpatialScanAvailable {
                        NavigationLink {
                            RoomScanView()
                        } label: {
                            Text(String(localized: "Continue"))
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.safeEmerald)
                        .controlSize(.large)
                    } else {
                        limitedModeOptions
                    }
                } else {
                    ProgressView()
                        .padding(.top, 60)
                }
            }
            .padding(24)
        }
        .navigationTitle(String(localized: "Compatibility Check"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
    }

    private func refresh() async {
        summary = await CompatibilityChecker.currentSummary()
    }

    @ViewBuilder
    private func statusCard(for summary: DeviceCapabilitySummary) -> some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 12) {
                Label(
                    summary.isFullSpatialScanAvailable ? String(localized: "Full Spatial Scan Available") : String(localized: "Limited Safety Mode"),
                    systemImage: summary.isFullSpatialScanAvailable ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
                )
                .font(.title3.weight(.semibold))
                .foregroundStyle(summary.isFullSpatialScanAvailable ? Color.safeEmerald : Color.safeAmber)

                checkRow(String(localized: "LiDAR sensor"), summary.isLidarAvailable)
                checkRow(String(localized: "RoomPlan support"), summary.isRoomPlanSupported)
                checkRow(String(localized: "Camera access"), summary.cameraPermission == .authorized)

                if !summary.isFullSpatialScanAvailable {
                    Text(String(localized: "Automatic spatial safety analysis requires a LiDAR-capable device."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if summary.cameraPermission == .notDetermined {
                    Button(String(localized: "Allow Camera Access")) {
                        Task {
                            isRequestingPermission = true
                            _ = await CompatibilityChecker.requestCameraAccess()
                            await refresh()
                            isRequestingPermission = false
                        }
                    }
                    .disabled(isRequestingPermission)
                } else if summary.cameraPermission == .denied {
                    Text(String(localized: "Camera access was denied. Enable it in Settings to scan a room."))
                        .font(.footnote)
                        .foregroundStyle(Color.safeRed)
                }
            }
        }
    }

    private func checkRow(_ title: String, _ isOK: Bool) -> some View {
        HStack {
            Image(systemName: isOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(isOK ? Color.safeEmerald : Color.safeRed)
            Text(title)
            Spacer()
        }
        .font(.subheadline)
    }

    private var limitedModeOptions: some View {
        VStack(spacing: 12) {
            NavigationLink(String(localized: "Open Preparedness Checklist")) {
                PrepareHomeChecklistView()
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)

            NavigationLink(String(localized: "Practice Drop, Cover, Hold On")) {
                PracticeView()
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
        }
    }
}

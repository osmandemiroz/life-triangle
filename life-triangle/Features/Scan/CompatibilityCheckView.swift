//
//  CompatibilityCheckView.swift
//  life-triangle
//
//  Spec §22 Screen 2. Checks the device, teaches first-time users how to
//  scan well, and handles camera permission — before the camera opens. Never
//  fakes automatic high-confidence detection on unsupported hardware (spec §7).
//

import SwiftUI
import UIKit

struct CompatibilityCheckView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var summary: DeviceCapabilitySummary?
    @State private var isRequestingPermission = false
    @State private var demoRoom: DemoRoom?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let summary {
                    if summary.isHardwareCapable {
                        FlowStepHeader(step: .scan, subtitle: String(localized: "A quick walk around the room. Here's how to get a good scan."))
                        tipsCard
                        permissionAndStart(summary)
                        drawInsteadButton
                    } else {
                        limitedMode(summary)
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .screenContent()
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(AddRoomStyle.title, subtitle: CompatibilityChecker.canScanRooms ? String(localized: "About 1–3 minutes") : String(localized: "About 2 minutes"))
        .task { refresh() }
        .onChange(of: scenePhase) { _, phase in
            // The user may have just granted camera access in the Settings app.
            if phase == .active { refresh() }
        }
    }

    private func refresh() {
        summary = CompatibilityChecker.currentSummary()
    }

    // MARK: Full scan

    private var tipsCard: some View {
        SafetyCard(title: String(localized: "Before you start"), systemImage: "checklist") {
            VStack(alignment: .leading, spacing: 16) {
                IconBulletRow(systemImage: "lightbulb.max.fill", title: String(localized: "Turn on the lights"), detail: String(localized: "Open curtains so windows can be recognized."))
                IconBulletRow(systemImage: "iphone.gen3", title: String(localized: "Hold your iPhone upright"), detail: String(localized: "Keep it at chest height with the screen facing you."))
                IconBulletRow(systemImage: "figure.walk", title: String(localized: "Walk slowly along the walls"), detail: String(localized: "Point at every wall, window, and large piece of furniture. The outline fills in as you go."))
                IconBulletRow(systemImage: "timer", title: String(localized: "It takes 1–3 minutes"), detail: String(localized: "Tap Finish when all the walls are outlined."))
                IconBulletRow(systemImage: "paintpalette.fill", title: String(localized: "Look at every piece of furniture"), detail: String(localized: "The camera reads each one's color, so the 3D model looks like your room."), tint: .brandOrange)
            }
        }
    }

    @ViewBuilder
    private func permissionAndStart(_ summary: DeviceCapabilitySummary) -> some View {
        switch summary.cameraPermission {
        case .authorized:
            startButton

        case .notDetermined:
            TipCallout(text: String(localized: "SafeZone AR needs the camera to see your room. Video is processed on your iPhone and never leaves it."), systemImage: "camera.fill")
            Button {
                Task {
                    isRequestingPermission = true
                    let granted = await CompatibilityChecker.requestCameraAccess()
                    refresh()
                    isRequestingPermission = false
                    if granted { router.push(.scan) }
                }
            } label: {
                Label(String(localized: "Allow Camera & Start Scanning"), systemImage: "camera.viewfinder")
            }
            .buttonStyle(.pill(.primary))
            .disabled(isRequestingPermission)

        case .denied:
            SafetyCard {
                VStack(alignment: .leading, spacing: 12) {
                    Label(String(localized: "Camera access is turned off"), systemImage: "camera.badge.ellipsis")
                        .font(.headline)
                        .foregroundStyle(Color.safeRed)
                    Text(String(localized: "To scan a room, allow camera access for SafeZone AR in the Settings app."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button(String(localized: "Open Settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.pill(.secondary))
                }
            }
        }
    }

    private var startButton: some View {
        Button {
            router.push(.scan)
        } label: {
            Label(String(localized: "Start Scanning"), systemImage: "camera.viewfinder")
        }
        .buttonStyle(.pill(.brand))
        .accessibilityIdentifier("scanSetup.start")
    }

    /// For anyone who can't walk the room or would rather not use the camera.
    private var drawInsteadButton: some View {
        Button { router.push(.drawRoom) } label: {
            Label(String(localized: "Draw the Room Instead"), systemImage: "pencil.and.ruler")
        }
        .buttonStyle(.pill(.tonal))
    }

    // MARK: Limited mode

    private func limitedMode(_ summary: DeviceCapabilitySummary) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            SafetyCard {
                VStack(alignment: .leading, spacing: 12) {
                    Label(String(localized: "Draw your room instead"), systemImage: "pencil.and.ruler")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.brandOrangeText)
                    Text(String(localized: "3D scanning needs a LiDAR scanner, which only Pro iPhones and iPads have. On this device, draw the room in about two minutes: set its size, add the windows, doors and furniture. You get the same protection spots, hazard check and earthquake simulator."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button { router.push(.drawRoom) } label: {
                        Label(String(localized: "Draw a Room"), systemImage: "pencil.and.ruler")
                    }
                    .buttonStyle(.pill(.brand))
                    .accessibilityIdentifier("scanSetup.draw")
                    checkRow(String(localized: "LiDAR sensor"), summary.isLidarAvailable)
                    checkRow(String(localized: "RoomPlan support"), summary.isRoomPlanSupported)
                }
            }

            SectionTitle(title: String(localized: "You can still get ready"))

            Button { router.push(.lifeTriangleGuide) } label: {
                DashboardCard(title: String(localized: "Where to take cover"), subtitle: String(localized: "Learn how to pick safe spots yourself"), symbol: "triangle.fill", tint: .safeBlue)
            }
            .buttonStyle(.card)
            Button { router.push(.checklist) } label: {
                DashboardCard(title: String(localized: "Prepare Home"), subtitle: String(localized: "Reduce hazards before an earthquake"), symbol: "checklist.checked", tint: .indigo)
            }
            .buttonStyle(.card)
            Button { router.push(.practice) } label: {
                DashboardCard(title: String(localized: "Practice"), subtitle: String(localized: "Drop · Cover · Hold On drill"), symbol: "figure.fall", tint: .safeAmber)
            }
            .buttonStyle(.card)
            Button { demoRoom = .bedroom } label: {
                DashboardCard(title: String(localized: "Earthquake Simulator Demo"), subtitle: String(localized: "See what falls in a demo bedroom — the physics is real, only the room is made up"), symbol: "waveform.path", tint: .safeRed)
            }
            .buttonStyle(.card)
        }
        .fullScreenCover(item: $demoRoom) { demo in
            QuakeLabView(source: .demo(demo))
        }
    }

    private func checkRow(_ title: String, _ isOK: Bool) -> some View {
        HStack {
            Image(systemName: isOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(isOK ? Color.safeEmerald : Color.safeRed)
            Text(title)
            Spacer()
            Text(isOK ? String(localized: "Available") : String(localized: "Not available"))
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

//
//  RoomModelViews.swift
//  life-triangle
//
//  Seeing how faithfully the 3D room matches the real one: the scan's photo
//  with the model drawn from exactly the same viewpoint behind a draggable
//  divider, and the palette of colors that were read from the camera.
//

import SwiftUI
import UIKit

/// The room photo on the left of a divider and the 3D model, drawn from the same camera, on the
/// right. Drag the knob to compare.
struct RoomPhotoComparisonView: View {
    let input: QuakeRoomInput
    let photo: Data
    let pose: CameraPose

    @State private var image: UIImage?
    @State private var stage: QuakeStage?
    /// Where the divider sits, 0 (all model) … 1 (all photo).
    @State private var split: CGFloat = 0.5
    @State private var dragStart: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Color.surfaceMuted
                if let stage {
                    PosedStageView(stage: stage, pose: pose)
                        .background(Color(white: 0.93))
                }
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: proxy.size.height)
                        .mask(alignment: .leading) {
                            Rectangle().frame(width: width * split)
                        }
                        .transition(.opacity)
                }
                divider(height: proxy.size.height)
                    .offset(x: width * split - 22)
                    // Only the divider drags, so the rest of the picture still scrolls the screen.
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { value in
                                let start = dragStart ?? split
                                if dragStart == nil { dragStart = start }
                                split = min(max(start + value.translation.width / width, 0), 1)
                            }
                            .onEnded { _ in dragStart = nil }
                    )
            }
            .overlay(alignment: .bottomLeading) { label(String(localized: "Photo")) }
            .overlay(alignment: .bottomTrailing) { label(String(localized: "3D model")) }
            .contentShape(.rect)
            .onTapGesture { location in
                withAnimation(reduceMotion ? nil : .lively) { split = min(max(location.x / width, 0), 1) }
            }
        }
        .aspectRatio(CGFloat(pose.portraitAspectRatio), contentMode: .fit)
        .clipShape(.rect(cornerRadius: Metrics.innerRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Photo of the room compared with its 3D model"))
        .accessibilityValue(String(localized: "\(Int((split * 100).rounded())) percent photo"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: split = min(split + 0.1, 1)
            case .decrement: split = max(split - 0.1, 0)
            @unknown default: break
            }
        }
        .task {
            if stage == nil { stage = QuakeStage(input: input, cutsAwayWalls: false) }
            let data = photo
            let decoded = await Task.detached(priority: .userInitiated) { RoomPhoto.image(from: data, maxPixelSize: 1400) }.value
            withAnimation(.smooth) { image = decoded }
            // A short sweep shows that the divider moves.
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.7, dampingFraction: 0.6)) { split = 0.38 }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) { split = 0.5 }
        }
    }

    private func divider(height: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(.white)
                .frame(width: 2.5, height: height)
                .shadow(color: .black.opacity(0.25), radius: 3)
            Image(systemName: "chevron.left.chevron.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Color.brandOrange, in: .circle)
                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
        }
        .frame(width: 44)
        .contentShape(.rect)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .padding(10)
    }
}

/// The colors the camera measured, as swatches: walls, floor, and the most visible furniture.
struct MeasuredColorsCard: View {
    let space: ScannedSpace

    struct Swatch: Identifiable {
        let id: String
        let name: String
        let color: RGBColor
    }

    var swatches: [Swatch] {
        // Only colors that really came from this scan's camera; sample rooms have authored colors.
        guard space.isLidarScan else { return [] }
        var result: [Swatch] = []
        if let wall = space.surfaces.first(where: { if case .wall = $0.kind { return $0.color != nil } else { return false } })?.color {
            result.append(Swatch(id: "wall", name: String(localized: "Walls"), color: wall))
        }
        if let floor = space.surfaces.first(where: { if case .floor = $0.kind { return $0.color != nil } else { return false } })?.color {
            result.append(Swatch(id: "floor", name: String(localized: "Floor"), color: floor))
        }
        let objects = space.objects
            .filter { $0.appearance?.isMeasured == true }
            .sorted { $0.footprint.footprintAreaSquareMeters * $0.footprint.verticalExtent > $1.footprint.footprintAreaSquareMeters * $1.footprint.verticalExtent }
        for object in objects.prefix(6) {
            guard let appearance = object.appearance, let color = appearance.body ?? appearance.top ?? appearance.soft ?? appearance.front else { continue }
            result.append(Swatch(id: object.id.uuidString, name: object.category.displayName, color: color))
        }
        return result
    }

    var body: some View {
        let swatches = swatches
        if !swatches.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Colors from your scan"))
                            .font(.headline)
                        Text(String(localized: "Read from the camera, so the 3D room looks like yours."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "eyedropper.halffull")
                        .foregroundStyle(Color.brandOrange)
                        .accessibilityHidden(true)
                }
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(swatches) { swatch in
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(swatch.color.color)
                                    .frame(width: 44, height: 44)
                                    .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
                                Text(swatch.name)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .frame(width: 64)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
            .cardSurface()
        }
    }
}

extension RGBColor {
    var color: Color { Color(.sRGB, red: Double(r), green: Double(g), blue: Double(b)) }
}

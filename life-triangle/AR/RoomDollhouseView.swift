//
//  RoomDollhouseView.swift
//  life-triangle
//
//  The scanned room as a turnable 3D model for the Review screen (spec §22
//  Screen 4): the same realistic model the earthquake simulator shakes —
//  furniture shaped from RoomPlan's measurements and painted in the colors
//  read from the scan's camera images.
//

import SwiftUI

struct RoomDollhouseView: View {
    let input: QuakeRoomInput

    /// Built on first appearance rather than in `init`, which SwiftUI may call many times.
    @State private var stage: QuakeStage?

    var body: some View {
        ZStack {
            if let stage {
                QuakeStageView(stage: stage, aimBelow: 0.06, margin: 1)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                ProgressView()
            }
        }
        .animation(.smooth(duration: 0.45), value: stage == nil)
        .task {
            if stage == nil { stage = QuakeStage(input: input) }
        }
    }
}

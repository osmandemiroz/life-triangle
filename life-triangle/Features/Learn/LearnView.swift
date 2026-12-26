//
//  LearnView.swift
//  life-triangle
//
//  The Learn tab: try the earthquake simulator on a demo room, and the guides
//  — what to do during shaking, how the app works, and where its guidance
//  comes from.
//

import SwiftUI

struct LearnView: View {
    @Environment(AppRouter.self) private var router
    @State private var demoRoom: DemoRoom?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SimulatorHeroCard()
                    .reveal(0)

                HStack(spacing: 12) {
                    ForEach(DemoRoom.allCases) { demo in
                        Button { demoRoom = demo } label: {
                            ActionTile(title: demo.title, subtitle: demo.subtitle, symbol: demo.symbolName, tint: .brandOrange)
                        }
                        .buttonStyle(.card)
                    }
                }
                .reveal(1)

                SectionTitle(title: String(localized: "Guides"))
                    .reveal(2)

                guide(.lifeTriangleGuide, title: String(localized: "Life Triangle or Drop, Cover, Hold On?"), subtitle: String(localized: "What to do during shaking, and why"), symbol: "triangle.fill", tint: .safeBlue, order: 3)
                guide(.howToUse, title: String(localized: "How to Use SafeZone AR"), subtitle: String(localized: "A step-by-step guide"), symbol: "book.fill", tint: .teal, order: 4)
                guide(.quakeMethod, title: String(localized: "How the simulation works"), subtitle: String(localized: "The physics behind the earthquake test"), symbol: "function", tint: .indigo, order: 5)
                guide(.sources, title: String(localized: "Sources"), subtitle: String(localized: "AFAD, FEMA, the Red Cross, and the Earthquake Country Alliance"), symbol: "text.book.closed.fill", tint: .brown, order: 6)
                guide(.privacy, title: String(localized: "Privacy"), subtitle: String(localized: "Your rooms stay on your iPhone"), symbol: "lock.shield.fill", tint: .safeEmerald, order: 7)
            }
            .screenContent(bottomClearance: Metrics.dockClearance)
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Learn"), subtitle: String(localized: "Know what to do, and why"))
        .fullScreenCover(item: $demoRoom) { demo in
            QuakeLabView(source: .demo(demo), onAddRoom: router.startScan)
        }
    }

    private func guide(_ route: Route, title: String, subtitle: String, symbol: String, tint: Color, order: Int) -> some View {
        Button { router.zoom(to: route) } label: {
            DashboardCard(title: title, subtitle: subtitle, symbol: symbol, tint: tint)
        }
        .buttonStyle(.card)
        .zoomSource(for: route)
        .reveal(order)
    }
}

/// An invitation to the simulator, with a live seismograph across it.
private struct SimulatorHeroCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TagChip(text: String(localized: "Earthquake simulator"), tint: .brandOrange)
            Text(String(localized: "See what falls before it happens"))
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(String(localized: "Shake a room in 3D at the strength you choose. Every object slides, rocks, or topples by real physics — then you get a ranked list of what to secure first."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SeismographLine(color: .brandOrange, lineWidth: 2)
                .frame(height: 46)
                .padding(.top, 4)
        }
        .cardSurface(padding: 20)
        .accessibilityElement(children: .combine)
    }
}

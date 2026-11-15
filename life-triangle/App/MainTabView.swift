//
//  MainTabView.swift
//  life-triangle
//
//  The app's four sections under a floating Liquid Glass dock, with Scan in
//  the middle. Each section keeps its own navigation stack alive, so
//  switching never loses your place; the dock steps out of the way while
//  you're inside a flow.
//

import SwiftUI

struct MainTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var router = router
        let showsDock = (router.paths[router.selectedTab] ?? []).isEmpty

        // A TabView (with its own bar hidden) keeps every section's state, and — unlike views merely
        // hidden in a stack — takes the inactive ones out of touch handling and VoiceOver entirely.
        TabView(selection: $router.selectedTab) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab(value: tab) {
                    TabRoot(tab: tab)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .overlay(alignment: .bottom) {
            if showsDock {
                AppDock()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .lively, value: showsDock)
        .background(Color.screenBackground)
    }
}

/// One section: its navigation stack, and the namespace its cards zoom from. Fades in when chosen.
private struct TabRoot: View {
    let tab: AppTab
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace
    @State private var isShown = true

    var body: some View {
        NavigationStack(path: router.path(for: tab)) {
            content
                .appRouteDestinations()
        }
        .environment(\.zoomNamespace, namespace)
        .opacity(isShown ? 1 : 0)
        .scaleEffect(isShown || reduceMotion ? 1 : 0.985)
        .onChange(of: router.selectedTab) { _, selected in
            guard selected == tab, !reduceMotion else { return }
            isShown = false
            withAnimation(.lively) { isShown = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .home: HomeView()
        case .rooms: MyRoomsView()
        case .learn: LearnView()
        case .prepare: PrepareView()
        }
    }
}

/// The floating dock: four sections and the Scan button, on Liquid Glass. The selected section's
/// ink bubble slides to the next one like a drop of liquid.
struct AppDock: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var bubble

    var body: some View {
        HStack(spacing: 4) {
            tabButton(.home)
            tabButton(.rooms)
            scanButton
                .padding(.horizontal, 4)
            tabButton(.learn)
            tabButton(.prepare)
        }
        .padding(6)
        .glassSurface(interactive: true, in: .capsule)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: router.selectedTab)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = router.selectedTab == tab
        return Button {
            if isSelected {
                withAnimation(.lively) { router.popToRoot() }
            } else {
                withAnimation(reduceMotion ? nil : .liquid) { router.selectedTab = tab }
            }
        } label: {
            Image(systemName: tab.symbolName)
                .symbolVariant(isSelected ? .fill : .none)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isSelected ? Color.onInk : Color.primary)
                .frame(width: 50, height: 50)
                .background {
                    if isSelected {
                        Circle()
                            .fill(Color.ink)
                            .matchedGeometryEffect(id: "selection", in: bubble)
                    }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("dock.\(tab.rawValue)")
    }

    private var scanButton: some View {
        Button {
            withAnimation(.lively) { router.startScan() }
        } label: {
            Image(systemName: CompatibilityChecker.canScanRooms ? "viewfinder" : "pencil.and.ruler")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Color.brandOrange.gradient, in: .circle)
                .shadow(color: Color.brandOrange.opacity(0.4), radius: 10, y: 4)
                .contentShape(.circle)
        }
        .buttonStyle(.card)
        .accessibilityLabel(AddRoomStyle.title)
        .accessibilityIdentifier("dock.scan")
    }
}

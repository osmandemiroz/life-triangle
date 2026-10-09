//
//  QuakeLabView.swift
//  life-triangle
//
//  The earthquake simulator: the room in 3D on top, a panel underneath that
//  moves from "how strong?" to the live playback to the ranked results. It
//  is a preparation tool — it shows what to secure before an earthquake —
//  and never a substitute for Drop, Cover, and Hold On during one.
//

import SwiftData
import SwiftUI

struct QuakeLabView: View {
    enum Source {
        case room(ScannedSpace)
        case demo(DemoRoom)
    }

    let source: Source
    /// Opens the fix-it plan after this screen closes.
    var onOpenPlan: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seeded once from the room when the screen opens; the simulator then owns its own copy.
    @State private var model: QuakeLabModel
    @State private var startsWithResults: Bool
    @State private var detail: HazardSelection?
    @State private var buildingEdit: BuildingEdit?
    @State private var isShowingMethod = false
    @State private var isPanelCollapsed = false

    init(source: Source, startsWithResults: Bool = false, onOpenPlan: (() -> Void)? = nil) {
        self.source = source
        self.onOpenPlan = onOpenPlan
        _startsWithResults = State(initialValue: startsWithResults)
        switch source {
        case .room(let space):
            _model = State(initialValue: QuakeLabModel(
                input: space.quakeInput(),
                isBuildingConfirmed: space.buildingProfile != nil,
                lastScenario: space.quakeSummary?.scenario,
                isDemo: false
            ))
        case .demo(let demo):
            let model = QuakeLabModel(input: demo.input, isBuildingConfirmed: true, lastScenario: nil, isDemo: true)
            model.intensity = .ix
            _model = State(initialValue: model)
        }
    }

    private var space: ScannedSpace? {
        if case .room(let space) = source { return space }
        return nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [.stageBackgroundTop, .stageBackgroundBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            QuakeStageView(stage: model.stage, onFrame: { model.tick($0) }, onSelect: select)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if model.phase == .playing {
                    HStack(alignment: .bottom) {
                        EventTicker(events: model.recentEvents)
                        Spacer(minLength: 12)
                        LiveAccelerationMeter(model: model)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
                panel
            }

            if case .countdown(let count) = model.phase {
                Text(count, format: .number)
                    .font(.system(size: 96, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(radius: 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: count)
                    .sensoryFeedback(.impact(weight: .heavy), trigger: count)
                    .accessibilityLabel(String(localized: "Starting in \(count)"))
            }
        }
        .statusBarHidden(model.phase == .playing)
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { model.reduceMotion = reduceMotion }
        .task {
            model.onReport = { report in save(report) }
            if startsWithResults {
                startsWithResults = false
                await model.showResults()
            }
        }
        .onDisappear { model.stopEverything() }
        .sheet(item: $detail) { selection in
            if let report = model.report, let hazard = report.hazard(id: selection.id) {
                HazardDetailView(hazard: hazard, report: report, space: space) { archetype in
                    changeArchetype(of: selection.id, to: archetype)
                }
            }
        }
        .sheet(item: $buildingEdit) { edit in
            BuildingProfileEditor(
                profile: model.building,
                confirmTitle: edit == .thenShake ? String(localized: "Save and Shake") : String(localized: "Save")
            ) { profile in
                model.building = profile
                model.isBuildingConfirmed = true
                if let space { RoomPersistenceService.setBuildingProfile(profile, for: space, context: modelContext) }
                if edit == .thenShake {
                    Task { await model.shake() }
                } else if model.phase == .results {
                    Task { await model.refresh(with: currentInput()) }
                }
            }
        }
        .sheet(isPresented: $isShowingMethod) {
            NavigationStack {
                QuakeMethodView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(localized: "Done")) { isShowingMethod = false }
                        }
                    }
            }
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack(spacing: 12) {
            Button(String(localized: "Close"), systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.14), in: .circle)
                .accessibilityIdentifier("quake.close")

            VStack(alignment: .leading, spacing: 2) {
                Text(model.input.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(model.isDemo ? String(localized: "Demo room · drag to turn, pinch to zoom") : String(localized: "Drag to turn, pinch to zoom"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)

            Button(String(localized: "How this works"), systemImage: "questionmark") { isShowingMethod = true }
                .labelStyle(.iconOnly)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.14), in: .circle)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var panel: some View {
        VStack(spacing: 0) {
            switch model.phase {
            case .configure:
                QuakeConfigurePanel(model: model, onEditBuilding: { buildingEdit = .edit }, onShake: shake)
            case .simulating, .countdown:
                SimulatingPanel()
            case .playing:
                PlaybackPanel(model: model)
            case .results:
                if let report = model.report {
                    QuakeResultsPanel(
                        report: report,
                        isDemo: model.isDemo,
                        isCollapsed: $isPanelCollapsed,
                        onSelect: { detail = HazardSelection(id: $0) },
                        onReplay: model.replay,
                        onConfigure: model.configureAgain,
                        onMakePlan: space == nil ? nil : { makePlan(from: report) },
                        onEditBuilding: { buildingEdit = .edit },
                        onShowMethod: { isShowingMethod = true }
                    )
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: 700)
        .background(.regularMaterial, in: .rect(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .animation(reduceMotion ? nil : .snappy, value: model.phase)
    }

    // MARK: Actions

    private func select(_ id: UUID?) {
        guard model.phase == .results, let id, model.report?.hazard(id: id) != nil else {
            model.selectedObjectID = nil
            return
        }
        model.selectedObjectID = id
        detail = HazardSelection(id: id)
    }

    private func shake() {
        guard model.isBuildingConfirmed else {
            buildingEdit = .thenShake
            return
        }
        Task { await model.shake() }
    }

    private func save(_ report: QuakeReport) {
        guard let space else { return }
        RoomPersistenceService.saveQuakeSummary(report.summary(), for: space, context: modelContext)
    }

    private func currentInput() -> QuakeRoomInput {
        if let space { return space.quakeInput() }
        return model.input
    }

    private func changeArchetype(of objectID: UUID, to archetype: ObjectArchetype?) {
        if let space {
            RoomPersistenceService.setArchetype(archetype, for: objectID, in: space, context: modelContext)
        }
        var input = currentInput()
        input.archetypeOverrides[objectID] = archetype
        if archetype == nil { input.archetypeOverrides.removeValue(forKey: objectID) }
        Task { await model.refresh(with: input) }
    }

    /// Adds the first useful fix for every hazard to the room's plan, then opens it.
    private func makePlan(from report: QuakeReport) {
        guard let space else { return }
        for hazard in report.listedHazards {
            guard let fix = hazard.fixes.first(where: { space.fixItTask(for: hazard.id, fix: $0) == nil || space.fixItTask(for: hazard.id, fix: $0)?.isDone == false }) else { continue }
            RoomPersistenceService.addFix(fix, for: hazard.id, to: space, context: modelContext)
        }
        dismiss()
        onOpenPlan?()
    }
}

struct HazardSelection: Identifiable {
    let id: UUID
}

/// Why the building questions are open: just to edit them, or as the step before the first shake.
private enum BuildingEdit: String, Identifiable {
    case edit
    case thenShake

    var id: String { rawValue }
}

// MARK: - Overlays

private struct EventTicker: View {
    let events: [PlaybackEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(events) { event in
                Label(event.message, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.55), in: .rect(cornerRadius: 12, style: .continuous))
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: events)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// The floor's acceleration right now, read from the simulated record (never from the renderer).
private struct LiveAccelerationMeter: View {
    let model: QuakeLabModel

    var body: some View {
        let peak = max(Float(model.report?.floorPGAInG ?? 1), 0.05)
        let value = model.currentAccelerationG
        VStack(spacing: 6) {
            Text(QuakeFormat.acceleration(Double(value)))
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
            ZStack(alignment: .bottom) {
                Capsule().fill(.white.opacity(0.18))
                Capsule()
                    .fill(LinearGradient(colors: [.safeAmber, .safeRed], startPoint: .bottom, endPoint: .top))
                    .frame(height: 140 * CGFloat(min(value / peak, 1)))
            }
            .frame(width: 8, height: 140)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Floor acceleration"))
        .accessibilityValue(QuakeFormat.acceleration(Double(value)))
    }
}

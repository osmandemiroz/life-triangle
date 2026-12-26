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
    /// Starts adding one of the user's own rooms after this screen closes; offered after a demo.
    var onAddRoom: (() -> Void)?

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

    init(source: Source, startsWithResults: Bool = false, onOpenPlan: (() -> Void)? = nil, onAddRoom: (() -> Void)? = nil) {
        self.source = source
        self.onOpenPlan = onOpenPlan
        self.onAddRoom = onAddRoom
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

            QuakeStageView(stage: model.stage, aimBelow: framing.aimBelow, margin: framing.margin, onFrame: { model.tick($0) }, onSelect: select)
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
                    .font(.system(size: 84, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText(countsDown: true))
                    .frame(width: 168, height: 168)
                    .glassSurface(in: .circle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(.snappy, value: count)
                    .sensoryFeedback(.impact(weight: .heavy), trigger: count)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                    .accessibilityLabel(String(localized: "Starting in \(count)"))
            }
        }
        .animation(reduceMotion ? nil : .lively, value: model.phase)
        .statusBarHidden(model.phase == .playing)
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { model.reduceMotion = reduceMotion }
        .onChange(of: model.phase) { oldPhase, phase in
            // A run that was watched to the end, not saved results being reopened.
            if oldPhase == .playing && phase == .results && !model.isDemo { ReviewPrompt.count(.simulationFinished) }
        }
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

    /// Keeps the room in the space the panel leaves free: the tall setup and results panels push it
    /// up; the slim playback bar lets it fill the screen.
    private var framing: (aimBelow: Float, margin: Float) {
        switch model.phase {
        case .configure: return (0.36, 1.3)
        case .simulating, .countdown, .playing: return (0.14, 1.12)
        case .results: return isPanelCollapsed ? (0.12, 1.12) : (0.34, 1.3)
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 46, height: 46)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassSurface(interactive: true, in: .circle)
                .accessibilityLabel(String(localized: "Close"))
                .accessibilityIdentifier("quake.close")

                VStack(alignment: .leading, spacing: 1) {
                    Text(model.input.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(model.isDemo ? String(localized: "Demo room · drag to turn, pinch to zoom") : String(localized: "Drag to turn, pinch to zoom"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
                .frame(height: 46)
                .glassSurface(in: .capsule)

                Spacer(minLength: 0)

                Button { isShowingMethod = true } label: {
                    Image(systemName: "questionmark")
                        .font(.headline)
                        .frame(width: 46, height: 46)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassSurface(interactive: true, in: .circle)
                .accessibilityLabel(String(localized: "How this works"))
            }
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
                    .transition(.blurReplace)
            case .simulating, .countdown:
                SimulatingPanel()
                    .transition(.blurReplace)
            case .playing:
                PlaybackPanel(model: model)
                    .transition(.blurReplace)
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
                        onAddRoom: addRoomAction,
                        onEditBuilding: { buildingEdit = .edit },
                        onShowMethod: { isShowingMethod = true }
                    )
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 14)
        .frame(maxWidth: 700)
        // One glass sheet that reshapes itself as the run moves from phase to phase.
        .glassSurface(in: .rect(cornerRadius: 34, style: .continuous))
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .animation(reduceMotion ? nil : .lively, value: model.phase)
    }

    // MARK: Actions

    /// After a demo, the next step is the user's own room.
    private var addRoomAction: (() -> Void)? {
        guard model.isDemo, let onAddRoom else { return nil }
        return {
            dismiss()
            onAddRoom()
        }
    }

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
                    .foregroundStyle(Color.safeRed)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glassSurface(in: .capsule)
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
            ZStack(alignment: .bottom) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(LinearGradient(colors: [.safeAmber, .safeRed], startPoint: .bottom, endPoint: .top))
                    .frame(height: 140 * CGFloat(min(value / peak, 1)))
            }
            .frame(width: 8, height: 140)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .glassSurface(in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Floor acceleration"))
        .accessibilityValue(QuakeFormat.acceleration(Double(value)))
    }
}

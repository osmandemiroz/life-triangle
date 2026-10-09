//
//  QuakeLabModel.swift
//  life-triangle
//
//  State for the earthquake simulator screen: choose how strong, simulate,
//  watch it play back, read the ranked results. One screen, one 3D stage,
//  with the panel underneath changing as the run progresses.
//

import Foundation
import Observation

@MainActor
@Observable
final class QuakeLabModel {
    enum Phase: Equatable {
        case configure
        case simulating
        case countdown(Int)
        case playing
        case results
    }

    enum ScenarioMode: String, CaseIterable, Identifiable {
        case intensity
        case magnitude

        var id: String { rawValue }

        var title: String {
            switch self {
            case .intensity: return String(localized: "By intensity")
            case .magnitude: return String(localized: "By magnitude")
            }
        }
    }

    let isDemo: Bool
    private(set) var input: QuakeRoomInput
    var building: BuildingProfile
    /// Whether the user has answered the building questions (demo rooms come pre-answered).
    var isBuildingConfirmed: Bool

    var mode: ScenarioMode = .intensity
    var intensity: ShakingIntensity = .default
    var magnitude: Double = 7.0
    var distanceKm: Double = 15

    private(set) var phase: Phase = .configure
    private(set) var report: QuakeReport?
    /// Playback time, s. Only the transport views read this, so per-frame updates stay local.
    private(set) var time: Double = 0
    var isPaused = false {
        didSet { isPaused ? haptics.pause() : haptics.resume() }
    }
    var rate: Double = 1
    private(set) var recentEvents: [PlaybackEvent] = []
    var selectedObjectID: UUID? {
        didSet { stage.tint(bands: phase == .results ? bands : nil, selected: selectedObjectID) }
    }
    var reduceMotion = false

    let stage: QuakeStage
    /// Saves the run, for rooms that belong to the user.
    var onReport: ((QuakeReport) -> Void)?

    private var nextEventIndex = 0
    private let haptics = QuakeHaptics()

    init(input: QuakeRoomInput, isBuildingConfirmed: Bool, lastScenario: QuakeScenario?, isDemo: Bool) {
        self.input = input
        self.building = input.building
        self.isBuildingConfirmed = isBuildingConfirmed
        self.isDemo = isDemo
        self.stage = QuakeStage(input: input)
        if let lastScenario { apply(lastScenario) }
    }

    var scenario: QuakeScenario {
        switch mode {
        case .intensity: return QuakeScenario(source: .intensity(intensity))
        case .magnitude: return QuakeScenario(source: .magnitude(magnitude, distanceKm: distanceKm))
        }
    }

    var floorAmplification: Double { FloorAmplification.factor(for: building) }
    var previewGroundPGA: Double { scenario.groundPGAInG }
    var previewFloorPGA: Double { previewGroundPGA * floorAmplification }

    var bands: [UUID: HazardBand] {
        guard let report else { return [:] }
        return Dictionary(uniqueKeysWithValues: report.simulated.map { ($0.id, $0.assessment.band) })
    }

    private func apply(_ scenario: QuakeScenario) {
        switch scenario.source {
        case .intensity(let value):
            mode = .intensity
            intensity = value
        case .magnitude(let value, let distance):
            mode = .magnitude
            magnitude = value
            distanceKm = distance
        }
    }

    // MARK: Running

    /// Simulates, counts down, and plays the earthquake back.
    func shake() async {
        guard phase == .configure || phase == .results else { return }
        selectedObjectID = nil
        input.building = building
        phase = .simulating
        stage.tint(bands: nil, selected: nil)
        stage.resetPose()
        let result = await QuakeEngine.run(input, scenario: scenario)
        report = result
        onReport?(result)

        for count in [3, 2, 1] {
            phase = .countdown(count)
            try? await Task.sleep(for: .milliseconds(700))
        }
        startPlayback()
    }

    /// Simulates without playing it back, straight to the results.
    func showResults() async {
        input.building = building
        phase = .simulating
        let result = await QuakeEngine.run(input, scenario: scenario)
        report = result
        onReport?(result)
        time = result.playback.duration
        stage.apply(result.playback, time: time, shake: false)
        finish(playHaptics: false)
    }

    /// Re-runs after the room changed (an object's type was corrected, a fix was done), keeping
    /// the results on screen.
    func refresh(with newInput: QuakeRoomInput) async {
        input = newInput
        input.building = building
        stage.rebuild(input: input)
        guard report != nil else { return }
        let result = await QuakeEngine.run(input, scenario: report?.scenario ?? scenario)
        report = result
        onReport?(result)
        time = result.playback.duration
        stage.apply(result.playback, time: time, shake: false)
        stage.tint(bands: bands, selected: selectedObjectID)
    }

    func replay() {
        guard report != nil else { return }
        selectedObjectID = nil
        stage.tint(bands: nil, selected: nil)
        startPlayback()
    }

    func configureAgain() {
        haptics.stop()
        selectedObjectID = nil
        stage.tint(bands: nil, selected: nil)
        stage.resetPose()
        phase = .configure
    }

    func skipToEnd() {
        guard let report, phase == .playing else { return }
        time = report.playback.duration
        stage.apply(report.playback, time: time, shake: false)
        finish(playHaptics: false)
    }

    func stopEverything() {
        haptics.stop()
    }

    private func startPlayback() {
        time = 0
        nextEventIndex = 0
        recentEvents = []
        isPaused = false
        phase = .playing
        if let report { haptics.start(duration: report.playback.duration) }
    }

    /// Advances playback by one rendered frame.
    func tick(_ deltaTime: Double) {
        guard phase == .playing, let report else { return }
        let playback = report.playback
        if !isPaused {
            time = min(time + deltaTime * rate, playback.duration)
        }
        stage.apply(playback, time: time, shake: !reduceMotion)

        let (index, _) = playback.position(at: time)
        if !isPaused, let acceleration = playback.floorAccelerationG[safe: index] {
            haptics.update(intensity: min(acceleration / Float(max(report.floorPGAInG, 0.05)), 1), at: time)
        }

        while nextEventIndex < playback.events.count, playback.events[nextEventIndex].time <= time {
            recentEvents.append(playback.events[nextEventIndex])
            if recentEvents.count > 3 { recentEvents.removeFirst() }
            nextEventIndex += 1
            haptics.impact()
        }

        if time >= playback.duration { finish(playHaptics: true) }
    }

    private func finish(playHaptics: Bool) {
        haptics.stop()
        phase = .results
        stage.tint(bands: bands, selected: selectedObjectID)
    }

    /// The floor acceleration at the current playback time, g.
    var currentAccelerationG: Float {
        guard let report else { return 0 }
        let (index, _) = report.playback.position(at: time)
        return report.playback.floorAccelerationG[safe: index] ?? 0
    }

    var progress: Double {
        guard let duration = report?.playback.duration, duration > 0 else { return 0 }
        return time / duration
    }
}

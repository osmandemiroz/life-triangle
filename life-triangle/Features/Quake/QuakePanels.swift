//
//  QuakePanels.swift
//  life-triangle
//
//  The panel under the 3D stage, one view per phase: choosing how strong,
//  simulating, watching, and the ranked results.
//

import SwiftUI

enum QuakeFormat {
    static func acceleration(_ g: Double) -> String {
        String(localized: "\(g.formatted(.number.precision(.fractionLength(2)))) g")
    }

    static func velocity(_ metersPerSecond: Double) -> String {
        Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2))))
    }

    static func mass(_ kg: Double) -> String {
        Measurement(value: kg.rounded(), unit: UnitMass.kilograms)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    static func seconds(_ value: Double) -> String {
        String(localized: "\(value.formatted(.number.precision(.fractionLength(1)))) s")
    }

    static func factor(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1))))×"
    }

    static func runs(_ count: Int, of total: Int) -> String {
        String(localized: "in \(count) of \(total) simulated earthquakes")
    }
}

extension ShakingIntensity {
    var tintColor: Color {
        switch self {
        case .v: return .safeEmerald
        case .vi: return .safeAmber
        case .vii: return .safeOrange
        case .viii: return .safeRed
        case .ix: return Color(red: 0.62, green: 0.08, blue: 0.30)
        case .x: return Color(red: 0.42, green: 0.05, blue: 0.36)
        }
    }
}

// MARK: - Configure

struct QuakeConfigurePanel: View {
    @Bindable var model: QuakeLabModel
    var onEditBuilding: () -> Void
    var onShake: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(String(localized: "How strong?"))
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            ChipPicker(options: QuakeLabModel.ScenarioMode.allCases, selection: $model.mode, style: .segmented) { $0.title }
                .accessibilityLabel(String(localized: "Choose by"))

            switch model.mode {
            case .intensity: intensityPicker
            case .magnitude: magnitudeControls
            }

            readout
            buildingRow

            Button(action: onShake) {
                Label(String(localized: "Shake It"), systemImage: "waveform.path")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.pill(.danger))
            .accessibilityIdentifier("quake.shake")
        }
    }

    private var intensityPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(ShakingIntensity.allCases) { intensity in
                    let isSelected = model.intensity == intensity
                    Button { model.intensity = intensity } label: {
                        VStack(spacing: 2) {
                            Text(intensity.romanNumeral)
                                .font(.title3.weight(.heavy))
                            Text(intensity.title)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(isSelected ? .white : intensity.tintColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(isSelected ? intensity.tintColor : Color.cardBackground, in: .rect(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(isSelected ? Color.clear : intensity.tintColor.opacity(0.25), lineWidth: 1)
                        }
                        .scaleEffect(isSelected ? 1.03 : 1)
                        .animation(.lively, value: isSelected)
                    }
                    .buttonStyle(.card)
                    .accessibilityLabel(String(localized: "Intensity \(intensity.romanNumeral), \(intensity.title)"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .sensoryFeedback(.selection, trigger: model.intensity)
            Text(model.intensity.effectDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var magnitudeControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "Magnitude"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(model.magnitude, format: .number.precision(.fractionLength(1)))
                    .font(.title3.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
            }
            Slider(value: $model.magnitude, in: IntensityScale.magnitudeRange, step: 0.1) {
                Text(String(localized: "Magnitude"))
            }
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "Distance from the fault"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(localized: "\(model.distanceKm.formatted(.number.precision(.fractionLength(0)))) km"))
                    .font(.title3.weight(.bold).monospacedDigit())
            }
            // A log scale, so nearby distances — where most of the change happens — get room.
            Slider(value: Binding(get: { log10(model.distanceKm) }, set: { model.distanceKm = pow(10, $0).rounded() }), in: log10(IntensityScale.distanceRange.lowerBound)...log10(IntensityScale.distanceRange.upperBound)) {
                Text(String(localized: "Distance from the fault"))
            }
            let mmi = model.scenario.groundMMI
            Label(String(localized: "About intensity \(ShakingIntensity.romanNumeral(forMMI: mmi)) at your building"), systemImage: "scope")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var readout: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(QuakeFormat.acceleration(model.previewFloorPGA))
                    .font(.title.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
                Text(String(localized: "at your floor"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .animation(.snappy, value: model.previewFloorPGA)
            Text(String(localized: "\(QuakeFormat.acceleration(model.previewGroundPGA)) at the ground"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if model.floorAmplification > 1.05 {
                Label(String(localized: "Your floor shakes about \(QuakeFormat.factor(model.floorAmplification)) harder than the ground."), systemImage: "building.2")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.safeOrange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var buildingRow: some View {
        Button(action: onEditBuilding) {
            HStack(spacing: 12) {
                IconWell(symbol: model.building.structure.symbolName, tint: .safeBlue, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.building.floorDescription)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: "\(model.building.roomUse.displayName) · \(model.building.floorFinish.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !model.isBuildingConfirmed {
                        Label(String(localized: "Check these first"), systemImage: "exclamationmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.safeAmber)
                    }
                }
                Spacer(minLength: 0)
                Text(String(localized: "Change"))
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.surfaceMuted, in: .capsule)
            }
            .cardSurface(radius: 20, padding: 12)
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityHint(String(localized: "Which floor, what the building is made of, and the floor surface"))
    }
}

// MARK: - Simulating

struct SimulatingPanel: View {
    var body: some View {
        HStack(spacing: 14) {
            SeismographLine(color: .safeRed, lineWidth: 2)
                .frame(width: 64, height: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Simulating \(QuakeEngine.realisations) earthquakes…"))
                    .font(.headline)
                Text(String(localized: "Each one shakes every object with slightly different friction, weight, and timing."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Playback

struct PlaybackPanel: View {
    @Bindable var model: QuakeLabModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.report?.scenario.title ?? "")
                .font(.headline)
            PlaybackProgress(model: model)
            HStack(spacing: 12) {
                Button(model.isPaused ? String(localized: "Play") : String(localized: "Pause"), systemImage: model.isPaused ? "play.fill" : "pause.fill") {
                    model.isPaused.toggle()
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(Color.onInk)
                .frame(width: 46, height: 46)
                .background(Color.ink, in: .circle)
                .contentShape(.circle)
                .contentTransition(.symbolEffect(.replace))

                ChipPicker(options: [0.5, 1.0], selection: $model.rate, style: .segmented) { $0 == 1 ? "1×" : "0.5×" }
                    .accessibilityLabel(String(localized: "Speed"))
                .frame(maxWidth: 140)

                Spacer(minLength: 0)

                Button(String(localized: "Skip"), systemImage: "forward.end.fill", action: model.skipToEnd)
                    .buttonStyle(.pill(.secondary, compact: true))
                    .accessibilityIdentifier("quake.skip")
            }
            Text(String(localized: "Showing 1 of the \(QuakeEngine.realisations) simulated earthquakes — the one most typical of the results."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Reads the playback time, so it is the only part of the panel redrawn every frame.
private struct PlaybackProgress: View {
    let model: QuakeLabModel

    var body: some View {
        VStack(spacing: 4) {
            ThinProgressBar(value: model.progress, tint: .safeRed)
            HStack {
                Text(QuakeFormat.seconds(model.time))
                Spacer()
                Text(QuakeFormat.seconds(model.report?.playback.duration ?? 0))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Playback"))
        .accessibilityValue(String(localized: "\(QuakeFormat.seconds(model.time)) of \(QuakeFormat.seconds(model.report?.playback.duration ?? 0))"))
    }
}

// MARK: - Results

struct QuakeResultsPanel: View {
    let report: QuakeReport
    let isDemo: Bool
    @Binding var isCollapsed: Bool
    var onSelect: (UUID) -> Void
    var onReplay: () -> Void
    var onConfigure: () -> Void
    var onMakePlan: (() -> Void)?
    var onAddRoom: (() -> Void)?
    var onEditBuilding: () -> Void
    var onShowMethod: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Results"))
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(report.scenario.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                ShareLink(item: QuakeReportDocument(report: report), preview: SharePreview(String(localized: "Earthquake test — \(report.roomName)"))) {
                    Label(String(localized: "Share"), systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                        .font(.headline)
                        .frame(width: 40, height: 40)
                        .background(Color.cardBackground, in: .circle)
                }
                Button(isCollapsed ? String(localized: "Show Results") : String(localized: "Hide Results"), systemImage: isCollapsed ? "chevron.up" : "chevron.down") {
                    isCollapsed.toggle()
                }
                .labelStyle(.iconOnly)
                .font(.headline)
                .frame(width: 40, height: 40)
                .background(Color.cardBackground, in: .circle)
            }

            if isCollapsed {
                VerdictSummaryLine(report: report)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        QuakeVerdictCard(report: report)
                        hazardList
                        caveats
                        actions
                    }
                    .padding(.bottom, 8)
                }
                .scrollIndicators(.hidden)
                .containerRelativeFrame(.vertical, alignment: .top) { height, _ in height * 0.55 }
            }
        }
    }

    @ViewBuilder
    private var hazardList: some View {
        let listed = report.listedHazards
        if !listed.isEmpty {
            Text(String(localized: "Worst first"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.top, 4)
            ForEach(listed) { hazard in
                Button { onSelect(hazard.id) } label: {
                    QuakeHazardRow(hazard: hazard, realisations: report.realisations)
                }
                .buttonStyle(.card)
            }
        }
        let safe = report.safeObjects
        if !safe.isEmpty {
            DisclosureGroup {
                VStack(spacing: 8) {
                    ForEach(safe) { hazard in
                        Button { onSelect(hazard.id) } label: {
                            QuakeHazardRow(hazard: hazard, realisations: report.realisations)
                        }
                        .buttonStyle(.card)
                    }
                }
                .padding(.top, 8)
            } label: {
                Text(String(localized: "Everything else (\(safe.count))"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
            }
            .tint(.secondary)
            .cardSurface(radius: 20, padding: 12)
        }
    }

    private var caveats: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "These are estimates from your scan: weights within about ±30 %, friction within ±25 %. A Low result is not a guarantee, and this does not assess the building itself."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(String(localized: "How the simulation works"), action: onShowMethod)
                .font(.caption.weight(.semibold))
            Button(String(localized: "Building: \(report.building.floorDescription)"), action: onEditBuilding)
                .font(.caption.weight(.semibold))
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 10) {
            if let onMakePlan, report.hazardCount > 0 {
                Button(action: onMakePlan) {
                    Label(String(localized: "Make a Fix-it Plan"), systemImage: "wrench.and.screwdriver.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.primary))
                .accessibilityIdentifier("quake.makePlan")
            } else if isDemo {
                Text(String(localized: "This is a demo room. Your own furniture will move differently."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let onAddRoom {
                    Button(action: onAddRoom) {
                        Label(String(localized: "Test Your Own Room"), systemImage: AddRoomStyle.symbol)
                    }
                    .buttonStyle(.pill(.primary))
                    .accessibilityIdentifier("quake.testOwnRoom")
                }
            }
            HStack(spacing: 10) {
                Button(action: onReplay) {
                    Label(String(localized: "Watch Again"), systemImage: "play.circle")
                        .frame(maxWidth: .infinity)
                }
                Button(action: onConfigure) {
                    Label(report.hazardCount == 0 ? String(localized: "Try Stronger") : String(localized: "Change Strength"), systemImage: "slider.horizontal.3")
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("quake.changeStrength")
            }
            .buttonStyle(.pill(.secondary))
        }
        .padding(.top, 4)
    }
}

/// The one-glance answer: how bad is the worst thing in this room, and how many hazards are there.
struct QuakeVerdictCard: View {
    let report: QuakeReport

    var body: some View {
        let band = report.worstBand ?? .low
        let hasHazards = report.hazardCount > 0
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(hasHazards ? String(localized: "\(report.hazardCount) hazards") : String(localized: "Nothing falls"))
                    .font(.largeTitle.bold())
                    .foregroundStyle(hasHazards ? band.tintColor : Color.safeEmerald)
                Spacer()
                if hasHazards { HazardBadge(band: band, prominent: true) }
            }
            Text(hasHazards
                 ? String(localized: "Worst hazard in this room: \(band.displayName). \(band.actionText)")
                 : String(localized: "At this strength, everything in this room stays standing. Try a stronger earthquake to see where its limits are."))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            HazardBandBar(counts: Dictionary(uniqueKeysWithValues: HazardBand.allCases.map { ($0, report.count(in: $0)) }))
            HStack(spacing: 12) {
                ForEach(HazardBand.allCases, id: \.self) { band in
                    Label { Text(report.count(in: band), format: .number) } icon: { Image(systemName: band.symbolName) }
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(band.tintColor)
                        .accessibilityLabel(String(localized: "\(report.count(in: band)) \(band.displayName)"))
                }
            }
            Text(String(localized: "Based on \(report.realisations) simulated earthquakes reaching \(QuakeFormat.acceleration(report.floorPGAInG)) on your floor."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background((hasHazards ? band.tintColor : Color.safeEmerald).opacity(0.12), in: .rect(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct VerdictSummaryLine: View {
    let report: QuakeReport

    var body: some View {
        HStack {
            if let band = report.worstBand, report.hazardCount > 0 {
                HazardBadge(band: band, prominent: true)
                Text(String(localized: "\(report.hazardCount) hazards"))
                    .font(.headline)
            } else {
                Label(String(localized: "Nothing falls"), systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.safeEmerald)
            }
            Spacer()
            Text(String(localized: "Tap an object for details"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct QuakeHazardRow: View {
    let hazard: ObjectHazard
    let realisations: Int

    var body: some View {
        let band = hazard.assessment.band
        HStack(spacing: 12) {
            Image(systemName: hazard.body.archetype.symbolName)
                .font(.title3)
                .foregroundStyle(band.isHazard ? band.tintColor : .secondary)
                .frame(width: 44, height: 44)
                .background((band.isHazard ? band.tintColor : Color.secondary).opacity(0.14), in: .rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(hazard.name)
                    .font(.subheadline.weight(.semibold))
                Text(hazard.assessment.verdict.headline)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if hazard.outcome.failures > 0 && !hazard.body.isAnchored {
                    Text(QuakeFormat.runs(min(hazard.outcome.failures, realisations), of: realisations))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 4)
            if hazard.body.isSimulated {
                HazardBadge(band: band, score: hazard.assessment.score)
            }
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .cardSurface(radius: 20, padding: 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Shows why, and how to fix it"))
    }
}

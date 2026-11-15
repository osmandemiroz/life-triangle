//
//  HazardDetailView.swift
//  life-triangle
//
//  One object, fully explained: the verdict, why (every number with the
//  formula and source behind it), what happened when, how the score was
//  built, and how to fix it — with the honest "after this fix" result from
//  re-running the simulation with the fix applied.
//

import SwiftData
import SwiftUI

struct HazardDetailView: View {
    let hazard: ObjectHazard
    let report: QuakeReport
    let space: ScannedSpace?
    var onArchetypeChange: (ObjectArchetype?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var afterFix: [FixKind: HazardAssessment] = [:]

    private var body_: QuakeBody { hazard.body }
    private var assessment: HazardAssessment { hazard.assessment }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    verdictCard
                    if body_.isSimulated {
                        whySection
                        timelineSection
                        scoringSection
                    }
                    fixSection
                    Text(String(localized: "Weights are estimated within about ±30 % and friction within ±25 %. Overturning is genuinely sensitive to the exact shaking, which is why the simulator runs \(report.realisations) earthquakes and reports how many made it fail."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .screenContent()
            }
            .background(Color.screenBackground)
            .screenTitle(hazard.name)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    typeMenu
                }
            }
            .task(id: hazard.assessment) { await computeAfterFixes() }
        }
    }

    // MARK: Verdict

    private var verdictCard: some View {
        let band = assessment.band
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: body_.archetype.symbolName)
                    .font(.title2)
                    .foregroundStyle(band.isHazard ? band.tintColor : .secondary)
                    .frame(width: 52, height: 52)
                    .background((band.isHazard ? band.tintColor : Color.secondary).opacity(0.14), in: .rect(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    if body_.isSimulated {
                        HazardBadge(band: band, prominent: true)
                    }
                    Text(assessment.verdict.headline)
                        .font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if body_.isSimulated {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(assessment.score, format: .number)
                        .font(.largeTitle.bold().monospacedDigit())
                        .foregroundStyle(band.tintColor)
                    Text(String(localized: "out of 100"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(band.actionText)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if hazard.outcome.failures > 0 {
                    let runs = QuakeFormat.runs(hazard.outcome.failures, of: report.realisations)
                    Text(body_.isAnchored ? String(localized: "Without its anchors it would fail \(runs).") : String(localized: "Failed \(runs)."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(String(localized: "Built-in fixtures are fixed to the building, so the simulator doesn't move them."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((band.isHazard ? band.tintColor : Color.secondary).opacity(0.10), in: .rect(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Why

    @ViewBuilder
    private var whySection: some View {
        SectionTitle(title: String(localized: "Why"))
        SafetyCard {
            VStack(alignment: .leading, spacing: 4) {
                let block = body_.rigidBlock
                let objectPeak = hazard.outcome.peakAccelerationG
                WhyRow(
                    label: String(localized: "Weight"),
                    value: String(localized: "about \(QuakeFormat.mass(body_.mass.kg))"),
                    detail: String(localized: "could be \(QuakeFormat.mass(body_.mass.low))–\(QuakeFormat.mass(body_.mass.high))"),
                    explanation: String(localized: "Estimated from its measured size and what it is, including typical contents — shelves and cabinets are assumed to be in use. If the type is wrong, correct it with the menu at the top.")
                )
                if body_.placement == .wallMounted {
                    let capacity = body_.mountCapacity ?? 0
                    let demand = body_.mass.kg * objectPeak * Seismic.g
                    WhyRow(
                        label: String(localized: "Fixings hold"),
                        value: String(localized: "about \(Int(capacity)) N"),
                        detail: String(localized: "the shaking pulls with about \(Int(demand)) N"),
                        explanation: String(localized: "Wall-hung things fall when the force of the shaking (weight × floor acceleration) is more than their fixings hold. Unless you've confirmed a secure mount, the simulator assumes light-duty fixings, which is the cautious choice.")
                    )
                } else {
                    WhyRow(
                        label: String(localized: "Shape"),
                        value: String(localized: "\(body_.slenderness.formatted(.number.precision(.fractionLength(1)))) × taller than deep"),
                        detail: slendernessText,
                        explanation: String(localized: "Tall, narrow objects tip; low, wide ones slide. Its weight is assumed to sit \(Int((body_.comHeightFraction * 100).rounded())) % of the way up.")
                    )
                    WhyRow(
                        label: String(localized: "Starts to rock at"),
                        value: QuakeFormat.acceleration(block.rockingThresholdInG),
                        detail: String(localized: "this earthquake reaches \(QuakeFormat.acceleration(objectPeak))"),
                        explanation: String(localized: "A block starts rocking when the floor accelerates faster than g × b ÷ h, where b is half its depth and h the height of its centre of weight (Housner, 1963). Rocking alone isn't falling — energy is lost at every bump.")
                    )
                    WhyRow(
                        label: String(localized: "Needs a push of"),
                        value: QuakeFormat.velocity(block.minimumOverturningVelocity),
                        detail: String(localized: "this earthquake delivers \(QuakeFormat.velocity(hazard.outcome.peakVelocity))"),
                        explanation: String(localized: "To go all the way over, the shaking also has to move fast enough to lift its centre of weight past the tipping edge. That's why a short, sharp jolt can leave something standing that a longer pulse knocks over.")
                    )
                    WhyRow(
                        label: String(localized: "Slides at"),
                        value: QuakeFormat.acceleration(body_.staticFriction),
                        detail: frictionText,
                        explanation: String(localized: "Friction from engineering tables for its base on your floor surface. If friction is lower than b ÷ h, it slides before it rocks — heavy, squat things tend to walk across the room instead of falling.")
                    )
                }
                if body_.supportAmplification > 1.01 {
                    WhyRow(
                        label: String(localized: "Standing on furniture"),
                        value: QuakeFormat.factor(body_.supportAmplification),
                        detail: String(localized: "the shaking on top of furniture is stronger"),
                        explanation: String(localized: "Furniture that isn't anchored sways under whatever stands on it, so objects on top feel stronger shaking than the floor does.")
                    )
                }
            }
        }
    }

    private var slendernessText: String {
        switch body_.slenderness {
        case 4...: return String(localized: "tall and narrow")
        case 2.5..<4: return String(localized: "fairly tall")
        default: return String(localized: "low and wide")
        }
    }

    private var frictionText: String {
        switch body_.placement {
        case .onFurniture, .raised: return String(localized: "on the surface it stands on")
        default: return String(localized: "on \(report.building.floorFinish.displayName.lowercased(with: .current))")
        }
    }

    // MARK: Timeline

    @ViewBuilder
    private var timelineSection: some View {
        if let shown = hazard.shown, shown.firstMotionTime != nil || shown.failureTime != nil {
            SectionTitle(title: String(localized: "What happens"))
            SafetyCard {
                VStack(alignment: .leading, spacing: 12) {
                    TimelineRow(time: 0, text: String(localized: "Shaking starts"), tint: .secondary)
                    if let start = shown.firstMotionTime, body_.placement != .wallMounted {
                        TimelineRow(time: start, text: shown.firstRockTime == start ? String(localized: "Starts rocking") : String(localized: "Starts sliding"), tint: .safeAmber)
                    }
                    if let rock = shown.firstRockTime, rock != shown.firstMotionTime {
                        TimelineRow(time: rock, text: String(localized: "Starts rocking"), tint: .safeAmber)
                    }
                    if let failure = shown.failureTime, shown.failed {
                        let energy = body_.failureEnergy.formatted(.number.precision(.fractionLength(0)))
                        TimelineRow(time: failure, text: String(localized: "\(failureText(for: shown)) — about \(energy) J of impact"), tint: .safeRed)
                    } else {
                        TimelineRow(time: report.playback.duration, text: String(localized: "Shaking stops — still standing"), tint: .safeEmerald)
                    }
                    Text(String(localized: "From the earthquake shown in 3D, one of the \(report.realisations) simulated."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func failureText(for response: BlockResponse) -> String {
        if body_.placement == .wallMounted { return String(localized: "Comes off the wall") }
        return response.outcome == .toppled ? String(localized: "Topples") : String(localized: "Falls")
    }

    // MARK: Scoring

    @ViewBuilder
    private var scoringSection: some View {
        SectionTitle(title: String(localized: "How it's scored"))
        SafetyCard {
            VStack(alignment: .leading, spacing: 12) {
                let likelihood = assessment.likelihood.formatted(.number.precision(.fractionLength(2)))
                let consequence = assessment.consequence.formatted(.number.precision(.fractionLength(2)))
                Text(String(localized: "Score = 100 × √likelihood × consequence = 100 × √\(likelihood) × \(consequence)"))
                    .font(.footnote.monospacedDigit())
                    .fixedSize(horizontal: false, vertical: true)
                Text(String(localized: "Likelihood is how often it failed across the simulated earthquakes. Consequence is how bad it would be if it did:"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(assessment.factors) { factor in
                    FactorRow(factor: factor)
                }
                ForEach(assessment.adjustments, id: \.self) { adjustment in
                    Label(adjustment.explanation, systemImage: "slider.horizontal.below.square.filled.and.square")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let rule = assessment.floorRule {
                    Label(String(localized: "Minimum score \(rule.minimumScore): \(rule.explanation)"), systemImage: "exclamationmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(Color.safeOrange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Fixes

    @ViewBuilder
    private var fixSection: some View {
        if !hazard.fixes.isEmpty {
            SectionTitle(title: String(localized: "How to fix it"))
            ForEach(hazard.fixes, id: \.self) { fix in
                FixCard(
                    fix: fix,
                    after: afterFix[fix],
                    anchorageNote: FixKind.anchoringFixes.contains(fix) ? anchorageNote : nil,
                    task: space?.fixItTask(for: hazard.id, fix: fix),
                    canPlan: space != nil,
                    isAlreadyApplied: body_.appliedFixes.contains(fix),
                    onAdd: { add(fix) },
                    onToggleDone: { toggleDone(fix) }
                )
            }
        } else if body_.isSimulated && !assessment.band.isHazard {
            SafetyCard {
                Label(String(localized: "Nothing to fix at this strength."), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.safeEmerald)
            }
        }
    }

    /// How much each of two brackets must hold in this earthquake — demand, not a design value.
    private var anchorageNote: String {
        let newtons = body_.mass.kg * max(hazard.outcome.peakAccelerationG, 0.1) * Seismic.g / 2
        let kilograms = newtons / Seismic.g
        return String(localized: "In this earthquake each of two brackets must hold about \(Int(newtons.rounded())) N (like \(Int(kilograms.rounded())) kg hanging from it). Screws into a stud, brick, or concrete manage that easily; plasterboard plugs alone may not.")
    }

    private var typeMenu: some View {
        Menu {
            Picker(String(localized: "What is this?"), selection: Binding(
                get: { body_.archetype },
                set: { onArchetypeChange($0); dismiss() }
            )) {
                ForEach(ObjectArchetype.choices(for: body_.category), id: \.self) { archetype in
                    Label(archetype.displayName, systemImage: archetype.symbolName).tag(archetype)
                }
            }
            Button(String(localized: "Use the App's Guess"), systemImage: "arrow.uturn.backward") {
                onArchetypeChange(nil)
                dismiss()
            }
        } label: {
            Label(String(localized: "What is this?"), systemImage: "pencil")
        }
        .accessibilityHint(String(localized: "Correct what kind of object this is"))
    }

    // MARK: Actions

    private func computeAfterFixes() async {
        let id = hazard.id
        let report = report
        let fixes = hazard.fixes.filter { !body_.appliedFixes.contains($0) }
        // Each fix shakes the whole room again; they don't depend on each other, so they run side by side.
        afterFix = await withTaskGroup(of: (FixKind, HazardAssessment?).self) { group in
            for fix in fixes {
                group.addTask { (fix, await Self.assessment(of: id, in: report, applying: [fix])) }
            }
            var results: [FixKind: HazardAssessment] = [:]
            for await (fix, after) in group {
                if let after { results[fix] = after }
            }
            return results
        }
    }

    @concurrent
    nonisolated private static func assessment(of id: UUID, in report: QuakeReport, applying fixes: Set<FixKind>) async -> HazardAssessment? {
        QuakeEngine.assessment(of: id, in: report, applying: fixes)
    }

    private func add(_ fix: FixKind) {
        guard let space else { return }
        RoomPersistenceService.addFix(fix, for: hazard.id, to: space, context: modelContext)
    }

    private func toggleDone(_ fix: FixKind) {
        guard let space else { return }
        let task = space.fixItTask(for: hazard.id, fix: fix) ?? RoomPersistenceService.addFix(fix, for: hazard.id, to: space, context: modelContext)
        RoomPersistenceService.setFixDone(task, done: !task.isDone, in: space, context: modelContext)
        if task.isDone { ReviewPrompt.count(.fixCompleted) }
    }
}

// MARK: - Rows

private struct WhyRow: View {
    let label: String
    let value: String
    let detail: String
    let explanation: String

    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            Text(explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
        } label: {
            // Explicit colors: inside a disclosure label, hierarchical styles resolve against the tint.
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(value)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .tint(.secondary)
        .padding(.vertical, 4)
    }
}

private struct TimelineRow: View {
    let time: Double
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(QuakeFormat.seconds(time))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .leading)
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FactorRow: View {
    let factor: ConsequenceFactor

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(factor.kind.title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(String(localized: "\(Int(factor.points.rounded())) of \(Int(factor.weight * 100)) pts"))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(Color.safeOrange).frame(width: proxy.size.width * factor.value)
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
            Text(factor.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FixCard: View {
    let fix: FixKind
    let after: HazardAssessment?
    let anchorageNote: String?
    let task: FixItTask?
    let canPlan: Bool
    let isAlreadyApplied: Bool
    var onAdd: () -> Void
    var onToggleDone: () -> Void

    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 10) {
                Label(fix.title, systemImage: fix.symbolName)
                    .font(.headline)
                HStack(spacing: 6) {
                    FixChip(text: String(localized: "\(fix.minutes) min"))
                    FixChip(text: fix.cost.displayName)
                    FixChip(text: fix.difficulty.displayName)
                }
                Text(fix.instructions)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if let anchorageNote {
                    Text(anchorageNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !fix.hardware.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "You'll need"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ForEach(fix.hardware, id: \.self) { item in
                            Label(item, systemImage: "cart")
                                .font(.caption)
                        }
                    }
                }
                Text(fix.source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                if isAlreadyApplied {
                    Label(String(localized: "Done — already counted in this result"), systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.safeEmerald)
                } else if let after {
                    HStack(spacing: 6) {
                        Text(String(localized: "After this fix:"))
                            .font(.subheadline)
                        HazardBadge(band: after.band, score: after.score)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Re-running the simulation with this fix…"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if canPlan && !isAlreadyApplied {
                    HStack(spacing: 10) {
                        if task == nil {
                            Button(String(localized: "Add to Plan"), systemImage: "plus.circle", action: onAdd)
                                .buttonStyle(.pill(.secondary))
                        } else {
                            Label(String(localized: "In your plan"), systemImage: "checklist")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(task?.isDone == true ? String(localized: "Done") : String(localized: "Mark Done"), systemImage: task?.isDone == true ? "checkmark.circle.fill" : "circle", action: onToggleDone)
                            .buttonStyle(.pill(.secondary))
                            .tint(task?.isDone == true ? .safeEmerald : .accentColor)
                    }
                    .sensoryFeedback(.success, trigger: task?.isDone == true)
                }
            }
        }
    }
}

struct FixChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.safeBlue.opacity(0.12), in: .capsule)
            .foregroundStyle(Color.safeBlue)
    }
}

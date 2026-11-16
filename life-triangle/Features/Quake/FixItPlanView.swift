//
//  FixItPlanView.swift
//  life-triangle
//
//  Every fix the user has planned, grouped by room: what to do, how long it
//  takes, and what to buy. Ticking a fix off re-runs that room's earthquake
//  simulation with the fix applied, so "done" shows up as a real change in
//  the room's result — not just a checkmark.
//

import SwiftData
import StoreKit
import SwiftUI

struct FixItPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    @State private var withPlanDone: [UUID: HazardBand] = [:]
    @State private var rescoring: Set<UUID> = []
    @State private var completedRoomName: String?
    @State private var labRoom: ScannedSpace?
    @State private var labRequest: QuakeLabRequest<ScannedSpace>?

    private var rooms: [ScannedSpace] { spaces.filter { !$0.fixItTasks.isEmpty } }
    private var allTasks: [FixItTask] { rooms.flatMap(\.fixItTasks) }

    var body: some View {
        Group {
            if rooms.isEmpty {
                ContentUnavailableView {
                    Label(String(localized: "Nothing in Your Plan Yet"), systemImage: "wrench.and.screwdriver")
                } description: {
                    Text(String(localized: "Run an earthquake test on one of your rooms, then add the fixes it suggests."))
                } actions: {
                    if let room = spaces.first {
                        Button(String(localized: "Test \(room.name)")) { requestLab(for: room) }
                            .buttonStyle(.pill(.danger))
                    }
                }
            } else {
                List {
                    Section {
                        PlanSummaryCard(tasks: allTasks)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }

                    if let completedRoomName {
                        Section {
                            Label(String(localized: "Every fix in \(completedRoomName) is done. Its earthquake test has been re-run with them."), systemImage: "party.popper.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.safeEmerald)
                        }
                    }

                    ForEach(rooms) { room in
                        Section {
                            RoomPlanStatus(
                                room: room,
                                withPlanDone: withPlanDone[room.id],
                                isRescoring: rescoring.contains(room.id),
                                onTest: { requestLab(for: room) }
                            )
                            ForEach(room.sortedFixItTasks) { task in
                                FixTaskRow(task: task, objectName: room.objectName(for: task.subjectID)) {
                                    toggle(task, in: room)
                                }
                                .swipeActions {
                                    Button(String(localized: "Remove"), systemImage: "trash", role: .destructive) {
                                        RoomPersistenceService.removeFix(task, from: room, context: modelContext)
                                        Task { await rescore(room) }
                                    }
                                }
                            }
                        } header: {
                            Text(room.name)
                        }
                    }

                    ShoppingListSection(tasks: allTasks.filter { !$0.isDone })
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Fix-it Plan"), subtitle: String(localized: "Secure what would fall first"))
        .sensoryFeedback(.success, trigger: completedRoomName)
        .task { await refreshProjections() }
        .quakeLabAccess($labRequest) { room in labRoom = room }
        .fullScreenCover(item: $labRoom) { room in
            QuakeLabView(source: .room(room))
        }
    }

    private func requestLab(for room: ScannedSpace) {
        labRequest = QuakeLabRequest(roomID: room.id, roomName: room.name, payload: room)
    }

    private func toggle(_ task: FixItTask, in room: ScannedSpace) {
        let done = !task.isDone
        RoomPersistenceService.setFixDone(task, done: done, in: room, context: modelContext)
        if done { ReviewPrompt.record(.fixCompleted, using: requestReview) }
        if done && room.fixItTasks.allSatisfy(\.isDone) {
            completedRoomName = room.name
        }
        Task { await rescore(room) }
    }

    /// Re-runs a room with its finished fixes applied, and works out where it lands with all of them.
    private func rescore(_ room: ScannedSpace) async {
        guard let scenario = room.quakeSummary?.scenario else { return }
        rescoring.insert(room.id)
        let input = room.quakeInput()
        let planned = room.fixes(done: false)
        let report = await QuakeEngine.run(input, scenario: scenario)
        RoomPersistenceService.saveQuakeSummary(report.summary(), for: room, context: modelContext)
        withPlanDone[room.id] = await QuakeEngine.worstBand(of: input, scenario: scenario, adding: planned) ?? .low
        rescoring.remove(room.id)
    }

    private func refreshProjections() async {
        for room in rooms where withPlanDone[room.id] == nil {
            guard let scenario = room.quakeSummary?.scenario else { continue }
            rescoring.insert(room.id)
            withPlanDone[room.id] = await QuakeEngine.worstBand(of: room.quakeInput(), scenario: scenario, adding: room.fixes(done: false)) ?? .low
            rescoring.remove(room.id)
        }
    }
}

extension ScannedSpace {
    /// What an object is called in lists: the type the simulator settled on, else its scan category.
    func objectName(for objectID: UUID) -> (name: String, symbol: String) {
        if let entry = quakeSummary?.entries.first(where: { $0.objectID == objectID }) {
            return (entry.archetype.displayName, entry.archetype.symbolName)
        }
        guard let object = objects.first(where: { $0.id == objectID }) else {
            return (String(localized: "Object"), "cube")
        }
        if let archetype = object.archetypeOverride { return (archetype.displayName, archetype.symbolName) }
        return (object.category.displayName, object.category.symbolName)
    }
}

// MARK: - Pieces

private struct PlanSummaryCard: View {
    let tasks: [FixItTask]

    var body: some View {
        let done = tasks.filter(\.isDone).count
        let remainingMinutes = tasks.filter { !$0.isDone }.compactMap(\.fix).reduce(0) { $0 + $1.minutes }
        let progress = tasks.isEmpty ? 0 : Double(done) / Double(tasks.count)
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.safeEmerald, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.weight(.bold).monospacedDigit())
            }
            .frame(width: 72, height: 72)
            .animation(.snappy, value: progress)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "\(done) of \(tasks.count) fixes done"))
                    .font(.headline)
                if remainingMinutes > 0 {
                    Text(String(localized: "About \(Duration.seconds(remainingMinutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))) left"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text(String(localized: "All done. Re-test a room after you move furniture."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct RoomPlanStatus: View {
    let room: ScannedSpace
    let withPlanDone: HazardBand?
    let isRescoring: Bool
    var onTest: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let summary = room.quakeSummary {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Now"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HazardBadge(band: summary.worstBand ?? .low)
                    }
                    Image(systemName: "arrow.forward")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "With the plan done"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let withPlanDone {
                            HazardBadge(band: withPlanDone)
                        } else {
                            ProgressView().controlSize(.small)
                        }
                    }
                    Spacer()
                    if isRescoring {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(String(localized: "Re-scoring"))
                    }
                }
                .accessibilityElement(children: .combine)
                Text(String(localized: "Worst hazard at \(summary.scenario.title)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button(String(localized: "Open Earthquake Test"), systemImage: "waveform.path", action: onTest)
                .font(.subheadline)
        }
        .padding(.vertical, 4)
    }
}

private struct FixTaskRow: View {
    let task: FixItTask
    let objectName: (name: String, symbol: String)
    var onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(task.isDone ? Color.safeEmerald : .secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.fix?.title ?? String(localized: "Fix"))
                        .font(.subheadline.weight(.semibold))
                        .strikethrough(task.isDone)
                        .foregroundStyle(task.isDone ? .secondary : .primary)
                    Label(objectName.name, systemImage: objectName.symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let fix = task.fix, !task.isDone {
                        HStack(spacing: 6) {
                            FixChip(text: String(localized: "\(fix.minutes) min"))
                            FixChip(text: fix.cost.displayName)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(task.fix?.title ?? ""), \(objectName.name)")
        .accessibilityValue(task.isDone ? String(localized: "Done") : String(localized: "Not done"))
        .accessibilityHint(String(localized: "Double-tap to mark it done or not done"))
    }
}

private struct ShoppingListSection: View {
    let tasks: [FixItTask]

    var body: some View {
        let items = shoppingItems
        if !items.isEmpty {
            Section {
                ForEach(items, id: \.name) { item in
                    HStack {
                        Label(item.name, systemImage: "cart")
                        Spacer()
                        if item.count > 1 {
                            Text(String(localized: "×\(item.count)"))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .font(.subheadline)
                }
                ShareLink(item: listText) {
                    Label(String(localized: "Share Shopping List"), systemImage: "square.and.arrow.up")
                }
            } header: {
                Text(String(localized: "Shopping list"))
            } footer: {
                Text(String(localized: "Choose screws and wall plugs rated for your wall — stud, brick, or concrete. Plasterboard plugs alone often aren't enough."))
            }
        }
    }

    private var shoppingItems: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for item in tasks.compactMap(\.fix).flatMap(\.hardware) {
            if counts[item] == nil { order.append(item) }
            counts[item, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 1) }
    }

    private var listText: String {
        let list = shoppingItems.map { $0.count > 1 ? "• \($0.name) ×\($0.count)" : "• \($0.name)" }.joined(separator: "\n")
        return list + "\n\n" + String(localized: "Earthquake fix-it list from SafeZone AR: \(AppLinks.appStore.absoluteString)")
    }
}

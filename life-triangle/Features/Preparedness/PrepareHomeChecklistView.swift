//
//  PrepareHomeChecklistView.swift
//  life-triangle
//
//  Offline hazard-reduction checklist (spec §26). No structural-engineering
//  advice — established household preparedness actions only.
//

import SwiftData
import SwiftUI

struct PrepareHomeChecklistView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PreparednessItem.sortOrder) private var items: [PreparednessItem]

    var body: some View {
        List {
            Section {
                progressHeader
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            }

            ForEach(PreparednessTask.Group.allCases, id: \.self) { group in
                let groupItems = items.filter { $0.task?.group == group }
                if !groupItems.isEmpty {
                    Section(group.title) {
                        ForEach(groupItems) { item in
                            if let task = item.task {
                                ChecklistRow(task: task, isDone: item.isDone) { toggle(item) }
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Prepare Home"), subtitle: String(localized: "Reduce hazards before an earthquake"))
        .sensoryFeedback(.success, trigger: completedCount) { old, new in new > old && new == items.count }
        .task { PreparednessItem.seedIfNeeded(context: modelContext) }
    }

    private var completedCount: Int { items.filter(\.isDone).count }

    private var progressHeader: some View {
        HStack(spacing: 16) {
            Gauge(value: Double(completedCount), in: 0...Double(max(items.count, 1))) {
                EmptyView()
            } currentValueLabel: {
                Text(completedCount, format: .number)
                    .font(.headline)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(Color.brandOrange)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "\(completedCount) of \(items.count) steps done"))
                    .font(.headline)
                Text(completedCount == items.count && !items.isEmpty
                     ? String(localized: "Great work. Review this list once a year.")
                     : String(localized: "Each step removes a hazard or gets you ready. Tap a step when it's done."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func toggle(_ item: PreparednessItem) {
        item.isDone.toggle()
        item.updatedAt = .now
        RoomPersistenceService.save(modelContext)
    }
}

private struct ChecklistRow: View {
    let task: PreparednessTask
    let isDone: Bool
    var onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isDone ? Color.safeEmerald : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Label(task.title, systemImage: task.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .strikethrough(isDone)
                        .foregroundStyle(isDone ? .secondary : .primary)
                    Text(task.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .accessibilityHint(isDone ? String(localized: "Marks this step as not done") : String(localized: "Marks this step as done"))
    }
}

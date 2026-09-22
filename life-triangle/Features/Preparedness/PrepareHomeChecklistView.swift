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
            ForEach(items) { item in
                Button {
                    toggle(item)
                } label: {
                    HStack {
                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.isDone ? Color.safeEmerald : Color.secondary)
                        Text(LocalizedStringKey(item.titleKey))
                            .strikethrough(item.isDone)
                            .foregroundStyle(item.isDone ? .secondary : .primary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(String(localized: "Prepare Home"))
        .task { PreparednessItem.seedIfNeeded(context: modelContext) }
    }

    private func toggle(_ item: PreparednessItem) {
        item.isDone.toggle()
        item.updatedAt = .now
    }
}

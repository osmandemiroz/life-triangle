//
//  WorldRelocalizationManager.swift
//  life-triangle
//
//  Serializes/deserializes `ARWorldMap` so a scanned room's AR safety overlay
//  can be reattached to the physical space on a later visit. If reliable
//  relocalization cannot be achieved, overlays must stay hidden rather than
//  be placed at uncertain coordinates (spec §28).
//

import ARKit

nonisolated enum RelocalizationState: Equatable, Sendable {
    case noSavedMap
    case notStarted
    case relocalizing
    case succeeded
    case failed
}

nonisolated enum WorldRelocalizationManager {
    static func archive(worldMap: ARWorldMap) -> Data? {
        try? NSKeyedArchiver.archivedData(withRootObject: worldMap, requiringSecureCoding: true)
    }

    static func unarchive(_ data: Data) -> ARWorldMap? {
        try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: data)
    }
}

//
//  SampleRoomFactory.swift
//  life-triangle
//
//  DEBUG-only synthetic room so the review → verify → results flow, the floor
//  plan, and screenshots can be exercised in the Simulator, which cannot run
//  RoomPlan. Never compiled into release builds, and never presented as a
//  real scan.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum SampleRoomFactory {

    /// Adds the sample room only when the store is empty (used by the `-sampleRoom` launch argument).
    static func insertSampleRoomIfNeeded(context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<ScannedSpace>())) ?? 0
        guard count == 0 else { return }
        insertSampleRoom(context: context)
    }

    /// A 5 m × 4 m living room, deliberately rotated so the floor plan's auto-alignment is exercised.
    static func insertSampleRoom(context: ModelContext) {
        let surfaces: [DetectedSurface] = [
            DetectedSurface(kind: .floor, confidence: .high, footprint: rect(x: 0, z: 0, w: 5, d: 4, minY: -0.01, maxY: 0), color: RGBColor(hex: 0xB08D68)),
            wall(x: 0, z: -2, length: 5, yaw: 0),
            wall(x: 0, z: 2, length: 5, yaw: 0),
            wall(x: -2.5, z: 0, length: 4, yaw: .pi / 2),
            wall(x: 2.5, z: 0, length: 4, yaw: .pi / 2),
            DetectedSurface(kind: .window, confidence: .high, footprint: rect(x: -1.2, z: 2, w: 1.2, d: 0.12, minY: 0.9, maxY: 2.1)),
            DetectedSurface(kind: .window, confidence: .high, footprint: rect(x: 1.3, z: 2, w: 1.2, d: 0.12, minY: 0.9, maxY: 2.1)),
            DetectedSurface(kind: .door(isOpen: false), confidence: .high, footprint: rect(x: -2.5, z: 1.1, w: 0.9, d: 0.12, minY: 0, maxY: 2.1, yaw: .pi / 2)),
        ]
        let objects: [DetectedRoomObject] = [
            DetectedRoomObject(category: .table, confidence: .high, footprint: rect(x: 0.5, z: -0.7, w: 1.4, d: 0.8, minY: 0, maxY: 0.75),
                               shapeHints: ObjectShapeHints(tableShape: .rectangular, tableKind: .dining),
                               appearance: ObjectAppearance(top: RGBColor(hex: 0xC8A27A), accent: RGBColor(hex: 0x3A2C22))),
            DetectedRoomObject(category: .table, confidence: .medium, footprint: rect(x: -1.1, z: 0.35, w: 1.0, d: 0.5, minY: 0, maxY: 0.45),
                               shapeHints: ObjectShapeHints(tableKind: .coffee),
                               appearance: ObjectAppearance(top: RGBColor(hex: 0x5E4330), accent: RGBColor(hex: 0x2B2B2B))),
            DetectedRoomObject(category: .sofa, confidence: .high, footprint: rect(x: -1.1, z: 1.45, w: 2.0, d: 0.9, minY: 0, maxY: 0.8),
                               shapeHints: ObjectShapeHints(sofaKind: .rectangular),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xB9AE9C), accent: RGBColor(hex: 0x3B2E25), soft: RGBColor(hex: 0xC7BDAC))),
            DetectedRoomObject(category: .storage, confidence: .high, footprint: rect(x: 2.2, z: -1.3, w: 0.4, d: 0.9, minY: 0, maxY: 1.9),
                               shapeHints: ObjectShapeHints(storageKind: .shelf),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0x6E5240), palette: [RGBColor(hex: 0x23395B), RGBColor(hex: 0xA4442F), RGBColor(hex: 0xE2C38B), RGBColor(hex: 0x4F6D4A)])),
            DetectedRoomObject(category: .television, confidence: .high, footprint: rect(x: -1.4, z: -1.93, w: 1.1, d: 0.1, minY: 1.0, maxY: 1.6)),
            DetectedRoomObject(category: .chair, confidence: .low, footprint: rect(x: 0.5, z: 0.1, w: 0.5, d: 0.5, minY: 0, maxY: 0.9),
                               shapeHints: ObjectShapeHints(chairKind: .dining, chairHasBack: true),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0x3A3F45), top: RGBColor(hex: 0x3A3F45), accent: RGBColor(hex: 0xB08A62))),
        ]
        RoomPersistenceService.insertScannedSpace(
            name: String(localized: "Living Room"), surfaces: surfaces, objects: objects,
            isLidarScan: ProcessInfo.processInfo.arguments.contains(LaunchArgument.assumeLiDAR),
            worldMapData: nil, context: context
        )
    }

    private static let roomRotation: Float = 0.42

    private static func wall(x: Float, z: Float, length: Float, yaw: Float) -> DetectedSurface {
        DetectedSurface(kind: .wall, confidence: .high, footprint: rect(x: x, z: z, w: length, d: 0.12, minY: 0, maxY: 2.5, yaw: yaw), color: RGBColor(hex: 0xE6E1D8))
    }

    /// Builds a footprint in the room's own frame, then rotates the whole room by `roomRotation`
    /// (matching `OrientedRect2D`'s yaw convention) as a real scan's arbitrary heading would.
    private static func rect(x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0) -> OrientedRect2D {
        let c = cos(roomRotation)
        let s = sin(roomRotation)
        return OrientedRect2D(
            centerX: x * c + z * s, centerZ: -x * s + z * c,
            halfWidth: w / 2, halfDepth: d / 2,
            yaw: yaw + roomRotation, minY: minY, maxY: maxY
        )
    }
}
#endif

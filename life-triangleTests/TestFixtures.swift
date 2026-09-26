//
//  TestFixtures.swift
//  life-triangleTests
//
//  Small factory helpers for building plain engine-facing value types
//  without needing SwiftData or RoomPlan.
//

import Foundation
@testable import life_triangle

enum Fixtures {
    static func rect(x: Float = 0, z: Float = 0, w: Float = 1, d: Float = 1, minY: Float = 0, maxY: Float = 0.75, yaw: Float = 0) -> OrientedRect2D {
        OrientedRect2D(centerX: x, centerZ: z, halfWidth: w / 2, halfDepth: d / 2, yaw: yaw, minY: minY, maxY: maxY)
    }

    static func table(x: Float = 0, z: Float = 0, w: Float = 1.2, d: Float = 0.8, confidence: ScanConfidence = .high) -> DetectedRoomObject {
        DetectedRoomObject(category: .table, confidence: confidence, footprint: rect(x: x, z: z, w: w, d: d, minY: 0, maxY: 0.75))
    }

    static func window(x: Float, z: Float, w: Float = 1.2, yaw: Float = 0) -> DetectedSurface {
        DetectedSurface(kind: .window, confidence: .high, footprint: rect(x: x, z: z, w: w, d: 0.1, minY: 0.9, maxY: 2.1, yaw: yaw))
    }

    static func cabinet(x: Float, z: Float, w: Float = 0.9, d: Float = 0.5, height: Float = 1.9) -> DetectedRoomObject {
        DetectedRoomObject(category: .storage, confidence: .high, footprint: rect(x: x, z: z, w: w, d: d, minY: 0, maxY: height))
    }

    static func television(x: Float, z: Float) -> DetectedRoomObject {
        DetectedRoomObject(category: .television, confidence: .high, footprint: rect(x: x, z: z, w: 1.1, d: 0.1, minY: 1.0, maxY: 1.6))
    }

    static func stairs(x: Float, z: Float) -> DetectedRoomObject {
        DetectedRoomObject(category: .stairs, confidence: .high, footprint: rect(x: x, z: z, w: 1.0, d: 3.0, minY: 0, maxY: 2.5))
    }

    static func interiorWall(x: Float, z: Float, length: Float = 4.0, yaw: Float = 0) -> DetectedSurface {
        DetectedSurface(
            kind: .wall, confidence: .high,
            footprint: rect(x: x, z: z, w: length, d: 0.12, minY: 0, maxY: 2.4, yaw: yaw),
            interiorState: .confirmedInterior
        )
    }
}

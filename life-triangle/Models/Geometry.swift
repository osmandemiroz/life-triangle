//
//  Geometry.swift
//  life-triangle
//
//  Lightweight, Codable, SwiftData-friendly geometry primitives used across the
//  Safety engine, persistence layer, and AR renderers. Rooms are treated as
//  level (no roll/pitch), so full 4x4 transforms are reduced to a 2D oriented
//  footprint (ground plane) plus a vertical extent. This is an explicit,
//  documented simplification — see SafetyHeuristics.swift.
//

import simd

/// A plain 3D point/vector, Codable so it can be stored directly as a SwiftData attribute.
nonisolated struct Vector3D: Codable, Hashable, Sendable {
    var x: Float
    var y: Float
    var z: Float

    init(x: Float = 0, y: Float = 0, z: Float = 0) {
        self.x = x
        self.y = y
        self.z = z
    }

    init(_ v: SIMD3<Float>) {
        self.init(x: v.x, y: v.y, z: v.z)
    }

    var simd: SIMD3<Float> { SIMD3(x, y, z) }

    static let zero = Vector3D()

    func distance(to other: Vector3D) -> Float {
        simd_distance(simd, other.simd)
    }

    /// Horizontal-only distance (ignores height difference) — the relevant metric for most indoor hazard reasoning.
    func horizontalDistance(to other: Vector3D) -> Float {
        let dx = x - other.x
        let dz = z - other.z
        return (dx * dx + dz * dz).squareRoot()
    }
}

/// Full 3D bounding dimensions (width = local X, height = local Y, depth = local Z).
nonisolated struct Dimensions3D: Codable, Hashable, Sendable {
    var width: Float
    var height: Float
    var depth: Float

    init(width: Float, height: Float, depth: Float) {
        self.width = width
        self.height = height
        self.depth = depth
    }

    init(_ v: SIMD3<Float>) {
        self.init(width: v.x, height: v.y, depth: v.z)
    }

    static let zero = Dimensions3D(width: 0, height: 0, depth: 0)
}

/// A Codable mirror of `simd_float4x4`, stored column-major to match simd's own memory layout.
nonisolated struct Transform3D: Codable, Hashable, Sendable {
    /// 16 values: columns.0.xyzw, columns.1.xyzw, columns.2.xyzw, columns.3.xyzw
    var values: [Float]

    init(_ m: simd_float4x4) {
        values = [
            m.columns.0.x, m.columns.0.y, m.columns.0.z, m.columns.0.w,
            m.columns.1.x, m.columns.1.y, m.columns.1.z, m.columns.1.w,
            m.columns.2.x, m.columns.2.y, m.columns.2.z, m.columns.2.w,
            m.columns.3.x, m.columns.3.y, m.columns.3.z, m.columns.3.w,
        ]
    }

    private init(values: [Float]) {
        self.values = values
    }

    static let identity = Transform3D(matrix_identity_float4x4)

    var matrix: simd_float4x4 {
        guard values.count == 16 else { return matrix_identity_float4x4 }
        return simd_float4x4(
            SIMD4(values[0], values[1], values[2], values[3]),
            SIMD4(values[4], values[5], values[6], values[7]),
            SIMD4(values[8], values[9], values[10], values[11]),
            SIMD4(values[12], values[13], values[14], values[15])
        )
    }

    var translation: Vector3D {
        guard values.count == 16 else { return .zero }
        return Vector3D(x: values[12], y: values[13], z: values[14])
    }

    /// Rotation about the vertical (Y) axis, assuming a level transform (no roll/pitch).
    /// This holds for RoomPlan wall/object transforms and ARKit anchors placed against a scanned floor.
    var yaw: Float {
        guard values.count == 16 else { return 0 }
        // Local forward (Z) axis expressed in world space is column 2.
        let forwardX = values[8]
        let forwardZ = values[10]
        return atan2(forwardX, forwardZ)
    }
}

/// A rectangle in the room's horizontal (X/Z) ground plane, rotated by `yaw`, plus a vertical extent.
/// This is the single geometric currency the Safety engine reasons about.
nonisolated struct OrientedRect2D: Codable, Hashable, Sendable {
    var centerX: Float
    var centerZ: Float
    var halfWidth: Float   // half-extent along the rect's local X axis
    var halfDepth: Float   // half-extent along the rect's local Z axis
    var yaw: Float         // radians
    var minY: Float
    var maxY: Float

    init(centerX: Float, centerZ: Float, halfWidth: Float, halfDepth: Float, yaw: Float, minY: Float, maxY: Float) {
        self.centerX = centerX
        self.centerZ = centerZ
        self.halfWidth = max(0, halfWidth)
        self.halfDepth = max(0, halfDepth)
        self.yaw = yaw
        self.minY = minY
        self.maxY = max(minY, maxY)
    }

    init(center: Vector3D, dimensions: Dimensions3D, yaw: Float) {
        self.init(
            centerX: center.x,
            centerZ: center.z,
            halfWidth: dimensions.width / 2,
            halfDepth: dimensions.depth / 2,
            yaw: yaw,
            minY: center.y - dimensions.height / 2,
            maxY: center.y + dimensions.height / 2
        )
    }

    var center: Vector3D { Vector3D(x: centerX, y: (minY + maxY) / 2, z: centerZ) }
    var verticalExtent: Float { maxY - minY }
    var footprintAreaSquareMeters: Float { (halfWidth * 2) * (halfDepth * 2) }

    /// The rect's local X and Z axes, expressed as unit vectors in world (ground plane) space.
    var axes: (x: SIMD2<Float>, z: SIMD2<Float>) {
        let c = cos(yaw)
        let s = sin(yaw)
        // Matches the yaw convention used by Transform3D.yaw (forward = local Z).
        return (x: SIMD2(c, -s), z: SIMD2(s, c))
    }

    var corners: [SIMD2<Float>] {
        let (ax, az) = axes
        let center = SIMD2(centerX, centerZ)
        let wx = ax * halfWidth
        let wz = az * halfDepth
        return [
            center - wx - wz,
            center + wx - wz,
            center + wx + wz,
            center - wx + wz,
        ]
    }

    /// Returns a copy expanded outward by `margin` on every side (an approximate, axis-aligned-in-local-space
    /// Minkowski expansion — sufficient for the conservative clearance heuristics this app uses).
    func expanded(by margin: Float) -> OrientedRect2D {
        OrientedRect2D(
            centerX: centerX, centerZ: centerZ,
            halfWidth: halfWidth + margin, halfDepth: halfDepth + margin,
            yaw: yaw, minY: minY - margin, maxY: maxY + margin
        )
    }

    /// Returns a copy inset inward by `margin`, clamped so it never inverts.
    func inset(by margin: Float) -> OrientedRect2D {
        OrientedRect2D(
            centerX: centerX, centerZ: centerZ,
            halfWidth: max(0.01, halfWidth - margin), halfDepth: max(0.01, halfDepth - margin),
            yaw: yaw, minY: minY, maxY: maxY
        )
    }

    func verticalOverlaps(_ other: OrientedRect2D) -> Bool {
        minY <= other.maxY && maxY >= other.minY
    }

    func containsPoint(x: Float, z: Float) -> Bool {
        let (ax, az) = axes
        let dx = x - centerX
        let dz = z - centerZ
        let localX = dx * ax.x + dz * ax.y
        let localZ = dx * az.x + dz * az.y
        return abs(localX) <= halfWidth && abs(localZ) <= halfDepth
    }
}

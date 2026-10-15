//
//  FurnitureLayout.swift
//  life-triangle
//
//  Turns a scanned object's measured box into recognizable furniture: a table
//  gets a top and legs, a sofa arms, a back, and cushions, a bookcase shelves
//  and books, a fridge doors and handles. Every part stays inside the scanned
//  box, so the model never shows an object bigger or smaller than it was
//  measured. Plain values only — the same parts are used to read the object's
//  real colors from the scan's camera images and to draw it in 3D.
//

import Foundation
import simd

/// One solid piece of a furniture model.
nonisolated struct FurniturePart: Hashable, Sendable {
    enum Shape: Hashable, Sendable {
        case box(cornerRadius: Float)
        /// A cylinder (elliptic when the two cross-section sizes differ) running along `axis`.
        case cylinder(axis: Axis)
    }

    enum Axis: Hashable, Sendable {
        case x, y, z
    }

    /// What a part is made of, which decides its color and finish.
    enum Finish: Hashable, Sendable {
        // Colors measured from the camera, per role.
        case body
        case top
        case front
        case accent
        case soft
        case book(Int)
        // Fixed materials.
        case linen
        case metal
        case chrome
        case darkGlass
        case screen
        case glass
        case porcelain
        case rubber
        case soot

        /// The measured color this part takes, or nil for a fixed material.
        var role: AppearanceRole? {
            switch self {
            case .body: return .body
            case .top: return .top
            case .front: return .front
            case .accent: return .accent
            case .soft: return .soft
            case .book: return .books
            default: return nil
            }
        }
    }

    var shape: Shape
    /// Centre in the object's canonical frame: origin at the centre of its box, front facing +Z.
    var center: SIMD3<Float>
    var size: SIMD3<Float>
    var finish: Finish
    /// Rotation about the vertical axis, rad (the spokes of a swivel chair's base).
    var yaw: Float = 0

    var minCorner: SIMD3<Float> { center - size / 2 }
    var maxCorner: SIMD3<Float> { center + size / 2 }

    func contains(_ point: SIMD3<Float>, tolerance: Float = 0) -> Bool {
        guard yaw == 0 else { return false }
        let low = minCorner - tolerance
        let high = maxCorner + tolerance
        return point.x > low.x && point.x < high.x && point.y > low.y && point.y < high.y && point.z > low.z && point.z < high.z
    }
}

/// The parts of an object whose colors are measured separately.
nonisolated enum AppearanceRole: Hashable, Sendable, CaseIterable {
    case body
    case top
    case front
    case accent
    case soft
    case books
}

/// Which of an object's own horizontal axes its front faces.
nonisolated enum ObjectFacing: String, Codable, Hashable, Sendable, CaseIterable {
    case positiveZ
    case negativeZ
    case positiveX
    case negativeX

    /// Rotation about the vertical axis that turns the canonical model (front toward +Z) to face
    /// this way in the object's own frame.
    var yaw: Float {
        switch self {
        case .positiveZ: return 0
        case .negativeZ: return .pi
        case .positiveX: return .pi / 2
        case .negativeX: return -.pi / 2
        }
    }

    /// True when the model's width runs along the object's local Z axis.
    var swapsAxes: Bool { self == .positiveX || self == .negativeX }

    var opposite: ObjectFacing {
        switch self {
        case .positiveZ: return .negativeZ
        case .negativeZ: return .positiveZ
        case .positiveX: return .negativeX
        case .negativeX: return .positiveX
        }
    }

    /// The facing direction on the floor plan, in world X/Z.
    func direction(in footprint: OrientedRect2D) -> SIMD2<Float> {
        let axes = footprint.axes
        switch self {
        case .positiveZ: return axes.z
        case .negativeZ: return -axes.z
        case .positiveX: return axes.x
        case .negativeX: return -axes.x
        }
    }

    /// How far the object's face on this side is from its centre.
    func halfExtent(in footprint: OrientedRect2D) -> Float {
        swapsAxes ? footprint.halfWidth : footprint.halfDepth
    }

    /// The model's width, height, and depth for a footprint, once turned to face this way.
    func canonicalSize(of footprint: OrientedRect2D) -> SIMD3<Float> {
        let width = (swapsAxes ? footprint.halfDepth : footprint.halfWidth) * 2
        let depth = (swapsAxes ? footprint.halfWidth : footprint.halfDepth) * 2
        return SIMD3(max(width, 0.02), max(footprint.verticalExtent, 0.02), max(depth, 0.02))
    }
}

/// Where a model's canonical frame sits in the world.
nonisolated struct ModelPlacement: Hashable, Sendable {
    var center: SIMD3<Float>
    /// The footprint's yaw plus the facing's, rad.
    var yaw: Float

    init(footprint: OrientedRect2D, facing: ObjectFacing) {
        center = SIMD3(footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ)
        yaw = footprint.yaw + facing.yaw
    }

    /// Rotates a canonical-frame direction about the vertical axis into the world.
    func rotate(_ v: SIMD3<Float>) -> SIMD3<Float> {
        let c = cos(yaw)
        let s = sin(yaw)
        return SIMD3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)
    }

    func worldPoint(_ local: SIMD3<Float>) -> SIMD3<Float> { center + rotate(local) }
}

// MARK: - Layout

nonisolated struct FurnitureLayout: Sendable {
    /// Width (X), height (Y), and depth (Z) of the canonical box.
    let size: SIMD3<Float>
    let parts: [FurniturePart]

    /// Builds the parts for an object of this kind and measured size. `cornerSide` (−1 at the
    /// model's −X end, +1 at its +X end) is where an L-shaped sofa's corner sits; `seed` keeps
    /// details like book widths the same every time the room is drawn.
    static func make(archetype: ObjectArchetype, category: RoomObjectCategory, hints: ObjectShapeHints?, size: SIMD3<Float>, cornerSide: Float = -1, seed: UInt64 = 0) -> FurnitureLayout {
        var builder = PartBuilder(size: size, seed: seed)
        switch archetype {
        case .diningTable, .coffeeTable, .desk:
            builder.table(archetype: archetype, hints: hints)
        case .chair, .officeChair:
            builder.chair(isSwivel: archetype == .officeChair, hints: hints)
        case .sofa:
            builder.sofa(kind: hints?.sofaKind, cornerSide: cornerSide)
        case .bed:
            builder.bed()
        case .crib:
            builder.crib()
        case .bookcase:
            builder.shelving(light: false, withBooks: true)
        case .lightShelf:
            builder.shelving(light: true, withBooks: true)
        case .displayCabinet:
            builder.displayCabinet()
        case .wardrobe:
            builder.wardrobe()
        case .dresser, .nightstand, .tvStand, .cabinet, .wallCabinet:
            if hints?.storageKind == .shelf && archetype != .wallCabinet {
                builder.shelving(light: false, withBooks: size.y > 0.6)
            } else {
                builder.cabinetry(archetype: archetype)
            }
        case .refrigerator:
            builder.refrigerator()
        case .range:
            builder.range()
        case .washer:
            builder.washer()
        case .waterHeater:
            builder.waterHeater()
        case .piano:
            builder.piano()
        case .television, .wallTelevision:
            builder.television(onStand: archetype == .television)
        case .builtIn:
            builder.builtIn(category: category)
        case .unknownObject:
            if category == .lamp {
                builder.lamp()
            } else {
                builder.plainBlock()
            }
        }
        return FurnitureLayout(size: size, parts: builder.parts)
    }

    /// Points spread over the parts' visible faces (not their undersides, and not faces pressed
    /// against another part), with their outward normals, in the canonical frame. Used to read
    /// each part's real color from the camera images.
    func samplePoints(spacing: Float = 0.1, limit: Int = 220) -> [(point: SIMD3<Float>, normal: SIMD3<Float>, role: AppearanceRole)] {
        var result: [(SIMD3<Float>, SIMD3<Float>, AppearanceRole)] = []
        let normals: [SIMD3<Float>] = [[0, 1, 0], [1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]]
        for (index, part) in parts.enumerated() {
            guard let role = part.finish.role, part.yaw == 0 else { continue }
            for normal in normals {
                // The face's two in-plane axes.
                let axes: (SIMD3<Float>, SIMD3<Float>) = normal.y != 0 ? ([1, 0, 0], [0, 0, 1]) : (normal.x != 0 ? ([0, 1, 0], [0, 0, 1]) : ([1, 0, 0], [0, 1, 0]))
                let extentA = simd_dot(part.size, axes.0)
                let extentB = simd_dot(part.size, axes.1)
                let countA = min(max(Int((extentA / spacing).rounded()), 1), 6)
                let countB = min(max(Int((extentB / spacing).rounded()), 1), 6)
                let faceCenter = part.center + normal * (simd_dot(part.size, simd_abs(normal)) / 2)
                for a in 0..<countA {
                    for b in 0..<countB {
                        // Inset from the edges, where the measured box is least reliable.
                        let fa = (Float(a) + 0.5) / Float(countA) - 0.5
                        let fb = (Float(b) + 0.5) / Float(countB) - 0.5
                        let point = faceCenter + axes.0 * extentA * fa * 0.7 + axes.1 * extentB * fb * 0.7
                        let probe = point + normal * 0.012
                        let covered = parts.indices.contains { $0 != index && parts[$0].contains(probe) }
                        if !covered { result.append((point, normal, role)) }
                    }
                }
            }
        }
        guard result.count > limit else { return result }
        let stride = Float(result.count) / Float(limit)
        return (0..<limit).map { result[Int(Float($0) * stride)] }
    }
}

// MARK: - Part builder

/// Adds parts in a floor-based frame (y from 0 at the floor to the box height, front toward +Z),
/// clipping every part to the box.
nonisolated private struct PartBuilder {
    let w: Float
    let h: Float
    let d: Float
    var parts: [FurniturePart] = []
    private var random: SeededRandom

    init(size: SIMD3<Float>, seed: UInt64) {
        w = size.x
        h = size.y
        d = size.z
        random = SeededRandom(seed: seed)
    }

    mutating func box(_ x0: Float, _ x1: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float, _ finish: FurniturePart.Finish, radius: Float = 0) {
        add(.box(cornerRadius: radius), x0, x1, y0, y1, z0, z1, finish)
    }

    mutating func cylinder(_ axis: FurniturePart.Axis, _ x0: Float, _ x1: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float, _ finish: FurniturePart.Finish) {
        add(.cylinder(axis: axis), x0, x1, y0, y1, z0, z1, finish)
    }

    private mutating func add(_ shape: FurniturePart.Shape, _ x0: Float, _ x1: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float, _ finish: FurniturePart.Finish) {
        let lowX = max(min(x0, x1), -w / 2), highX = min(max(x0, x1), w / 2)
        let lowY = max(min(y0, y1), 0), highY = min(max(y0, y1), h)
        let lowZ = max(min(z0, z1), -d / 2), highZ = min(max(z0, z1), d / 2)
        guard highX - lowX > 0.003, highY - lowY > 0.003, highZ - lowZ > 0.003 else { return }
        let size = SIMD3(highX - lowX, highY - lowY, highZ - lowZ)
        var shape = shape
        if case .box(let radius) = shape { shape = .box(cornerRadius: min(radius, size.min() * 0.45)) }
        let center = SIMD3((lowX + highX) / 2, (lowY + highY) / 2 - h / 2, (lowZ + highZ) / 2)
        parts.append(FurniturePart(shape: shape, center: center, size: size, finish: finish))
    }

    /// A box rotated about its own vertical axis, centred at `x`/`z` in the floor-based frame.
    private mutating func rotatedBox(x: Float, y0: Float, y1: Float, z: Float, length: Float, thickness: Float, yaw: Float, _ finish: FurniturePart.Finish) {
        guard y1 > y0 else { return }
        parts.append(FurniturePart(shape: .box(cornerRadius: thickness * 0.3), center: SIMD3(x, (y0 + y1) / 2 - h / 2, z), size: SIMD3(length, y1 - y0, thickness), finish: finish, yaw: yaw))
    }

    // MARK: Tables

    mutating func table(archetype: ObjectArchetype, hints: ObjectShapeHints?) {
        let isCoffee = archetype == .coffeeTable
        let topThickness = clamp(h * (isCoffee ? 0.09 : 0.05), 0.025, 0.06)
        let underTop = h - topThickness
        let legSize = clamp(min(w, d) * 0.07, 0.035, 0.07)
        let inset = legSize * 0.5

        if hints?.tableShape == .round {
            cylinder(.y, -w / 2, w / 2, underTop, h, -d / 2, d / 2, .top)
            if min(w, d) > 1.15 {
                // A large round table stands on four legs set in from its rim.
                let rx = w * 0.3, rz = d * 0.3
                for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
                    box(sx * rx - legSize / 2, sx * rx + legSize / 2, 0, underTop, sz * rz - legSize / 2, sz * rz + legSize / 2, .accent, radius: 0.006)
                }
            } else {
                let column = clamp(min(w, d) * 0.12, 0.06, 0.14)
                let foot = min(w, d) * 0.5
                cylinder(.y, -column / 2, column / 2, 0.04, underTop, -column / 2, column / 2, .accent)
                cylinder(.y, -foot / 2, foot / 2, 0, 0.04, -foot / 2, foot / 2, .accent)
            }
            return
        }

        if hints?.tableShape == .lShaped {
            let rearDepth = d * 0.45
            let sideWidth = w * 0.4
            box(-w / 2, w / 2, underTop, h, -d / 2, -d / 2 + rearDepth, .top, radius: 0.005)
            box(-w / 2, -w / 2 + sideWidth, underTop, h, -d / 2 + rearDepth, d / 2, .top, radius: 0.005)
            let legs: [(Float, Float)] = [
                (-w / 2 + inset, -d / 2 + inset), (w / 2 - inset - legSize, -d / 2 + inset),
                (w / 2 - inset - legSize, -d / 2 + rearDepth - inset - legSize),
                (-w / 2 + inset, d / 2 - inset - legSize), (-w / 2 + sideWidth - inset - legSize, d / 2 - inset - legSize),
            ]
            for (x, z) in legs { box(x, x + legSize, 0, underTop, z, z + legSize, .accent) }
            return
        }

        box(-w / 2, w / 2, underTop, h, -d / 2, d / 2, .top, radius: 0.006)

        if archetype == .desk && w > 0.9 {
            // Two legs on the left, a drawer pedestal on the right, a modesty panel behind.
            let pedestal = min(0.42, w * 0.35)
            for z in [-d / 2 + inset, d / 2 - inset - legSize] {
                box(-w / 2 + inset, -w / 2 + inset + legSize, 0, underTop, z, z + legSize, .accent)
            }
            box(w / 2 - pedestal, w / 2 - 0.01, 0.01, underTop, -d / 2 + 0.02, d / 2 - 0.025, .body)
            let drawers = 3
            let drawerHeight = (underTop - 0.04) / Float(drawers)
            for row in 0..<drawers {
                let y0 = 0.03 + Float(row) * drawerHeight
                box(w / 2 - pedestal + 0.006, w / 2 - 0.016, y0 + 0.004, y0 + drawerHeight - 0.004, d / 2 - 0.025, d / 2 - 0.01, .front, radius: 0.003)
                box(w / 2 - pedestal / 2 - 0.05, w / 2 - pedestal / 2 + 0.05, y0 + drawerHeight * 0.7 - 0.007, y0 + drawerHeight * 0.7 + 0.007, d / 2 - 0.01, d / 2, .metal)
            }
            box(-w / 2 + inset + legSize, w / 2 - pedestal, underTop * 0.35, underTop, -d / 2 + 0.03, -d / 2 + 0.048, .body)
            return
        }

        for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
            let x = sx < 0 ? -w / 2 + inset : w / 2 - inset - legSize
            let z = sz < 0 ? -d / 2 + inset : d / 2 - inset - legSize
            box(x, x + legSize, 0, underTop, z, z + legSize, .accent, radius: 0.004)
        }
        if !isCoffee && h > 0.6 {
            // Aprons tie the legs together under the top.
            let apron: Float = 0.07
            let edge = inset + legSize * 0.3
            box(-w / 2 + edge, w / 2 - edge, underTop - apron, underTop, -d / 2 + edge, -d / 2 + edge + 0.02, .accent)
            box(-w / 2 + edge, w / 2 - edge, underTop - apron, underTop, d / 2 - edge - 0.02, d / 2 - edge, .accent)
            box(-w / 2 + edge, -w / 2 + edge + 0.02, underTop - apron, underTop, -d / 2 + edge, d / 2 - edge, .accent)
            box(w / 2 - edge - 0.02, w / 2 - edge, underTop - apron, underTop, -d / 2 + edge, d / 2 - edge, .accent)
        }
        if isCoffee && w > 0.6 && h > 0.3 {
            let shelfY = h * 0.2
            box(-w / 2 + inset + legSize, w / 2 - inset - legSize, shelfY, shelfY + 0.02, -d / 2 + inset + legSize, d / 2 - inset - legSize, .top)
        }
    }

    // MARK: Seating

    mutating func chair(isSwivel: Bool, hints: ObjectShapeHints?) {
        let isStool = hints?.chairKind == .stool || hints?.chairHasBack == false || (!isSwivel && h < 0.62)
        let seatTop = isStool ? h : min(clamp(h * 0.5, 0.38, 0.52), h - 0.12)
        let seatThickness: Float = isSwivel ? 0.08 : 0.05
        let seatBottom = seatTop - seatThickness
        let hasArms = hints?.chairHasArms ?? isSwivel
        let backDepth: Float = isSwivel ? 0.07 : 0.04
        let seatRear = isStool ? -d / 2 + 0.01 : -d / 2 + backDepth + 0.005

        if isStool && abs(w - d) < 0.12 * max(w, d) {
            cylinder(.y, -w / 2, w / 2, seatBottom, seatTop, -d / 2, d / 2, .top)
        } else {
            box(-w / 2 + 0.01, w / 2 - 0.01, seatBottom, seatTop, seatRear, d / 2 - 0.01, .top, radius: isSwivel ? 0.035 : 0.012)
        }

        if isSwivel {
            let radius = min(w, d) / 2 - 0.03
            cylinder(.y, -0.025, 0.025, 0.09, seatBottom, -0.025, 0.025, .chrome)
            for spoke in 0..<5 {
                let angle = Float(spoke) * 2 * .pi / 5 + .pi / 2
                let direction = SIMD2(cos(angle), sin(angle))
                rotatedBox(x: direction.x * radius / 2, y0: 0.045, y1: 0.08, z: direction.y * radius / 2, length: radius, thickness: 0.04, yaw: -angle, .metal)
                let wheel = direction * (radius - 0.02)
                cylinder(.y, wheel.x - 0.024, wheel.x + 0.024, 0, 0.045, wheel.y - 0.024, wheel.y + 0.024, .rubber)
            }
            if !isStool {
                box(-w * 0.38, w * 0.38, seatTop + 0.06, h, -d / 2 + 0.005, -d / 2 + backDepth, .body, radius: 0.04)
                box(-0.025, 0.025, seatBottom, seatTop + 0.1, -d / 2 + 0.02, -d / 2 + backDepth + 0.04, .metal)
            }
        } else {
            let leg: Float = 0.035
            for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
                let x = sx < 0 ? -w / 2 + 0.02 : w / 2 - 0.02 - leg
                let z = sz < 0 ? -d / 2 + 0.02 : d / 2 - 0.02 - leg
                box(x, x + leg, 0, seatBottom, z, z + leg, .accent, radius: 0.005)
            }
            if !isStool {
                box(-w / 2 + 0.02, w / 2 - 0.02, seatBottom, h, -d / 2 + 0.01, -d / 2 + backDepth + 0.005, .body, radius: 0.012)
            }
        }

        if hasArms && !isStool {
            let armTop = min(seatTop + 0.24, h - 0.02)
            for side in [-1, 1] as [Float] {
                let x0 = side < 0 ? -w / 2 : w / 2 - 0.05
                box(x0, x0 + 0.05, armTop - 0.035, armTop, -d / 2 + backDepth, d / 2 - 0.05, .accent, radius: 0.012)
                box(x0 + 0.012, x0 + 0.038, seatTop, armTop - 0.03, d / 2 - 0.12, d / 2 - 0.08, .accent)
            }
        }
    }

    mutating func sofa(kind: ObjectShapeHints.SofaKind?, cornerSide: Float) {
        let feet: Float = 0.05
        let seatTop = min(clamp(h * 0.52, 0.36, 0.5), h - 0.12)
        let baseTop = seatTop - 0.13
        let backDepth = clamp(d * 0.22, 0.14, 0.26)
        let armWidth = kind == .singleSeat ? clamp(w * 0.15, 0.1, 0.2) : clamp(w * 0.08, 0.1, 0.22)
        let armTop = min(h * 0.8, seatTop + 0.22)

        for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
            let x = sx < 0 ? -w / 2 + 0.04 : w / 2 - 0.08
            let z = sz < 0 ? -d / 2 + 0.04 : d / 2 - 0.08
            box(x, x + 0.04, 0, feet, z, z + 0.04, .accent)
        }

        if kind == .lShapedExtension {
            box(-w / 2, w / 2, feet, baseTop, -d / 2, d / 2, .body, radius: 0.03)
            box(-w / 2 + 0.015, w / 2 - 0.015, baseTop, min(seatTop, h), -d / 2 + 0.015, d / 2 - 0.015, .soft, radius: 0.05)
            return
        }

        box(-w / 2, w / 2, feet, baseTop, -d / 2, d / 2, .body, radius: 0.03)

        if kind == .lShaped {
            let side: Float = cornerSide < 0 ? -1 : 1
            box(-w / 2, w / 2, baseTop, h, -d / 2, -d / 2 + backDepth, .body, radius: 0.04)
            let sideBack = side < 0 ? -w / 2 : w / 2 - backDepth
            box(sideBack, sideBack + backDepth, baseTop, h, -d / 2, d / 2, .body, radius: 0.04)
            let arm = side < 0 ? w / 2 - armWidth : -w / 2
            box(arm, arm + armWidth, feet, armTop, -d / 2 + backDepth, d / 2, .body, radius: 0.05)

            let seatLeft = side < 0 ? -w / 2 + backDepth : -w / 2 + armWidth
            let seatRight = side < 0 ? w / 2 - armWidth : w / 2 - backDepth
            for (x0, x1) in segments(from: seatLeft, to: seatRight, target: 0.7) {
                box(x0 + 0.006, x1 - 0.006, baseTop, seatTop, -d / 2 + backDepth + 0.005, d / 2 - 0.015, .soft, radius: 0.05)
                box(x0 + 0.006, x1 - 0.006, seatTop, min(h - 0.03, armTop + 0.2), -d / 2 + backDepth, -d / 2 + backDepth + 0.15, .soft, radius: 0.06)
            }
            let cushionX0 = side < 0 ? -w / 2 + backDepth : w / 2 - backDepth - 0.15
            for (z0, z1) in segments(from: -d / 2 + backDepth + 0.15, to: d / 2 - 0.02, target: 0.7) {
                box(cushionX0, cushionX0 + 0.15, seatTop, min(h - 0.03, armTop + 0.2), z0 + 0.006, z1 - 0.006, .soft, radius: 0.06)
            }
            return
        }

        for x0 in [-w / 2, w / 2 - armWidth] {
            box(x0, x0 + armWidth, feet, armTop, -d / 2, d / 2, .body, radius: 0.05)
        }
        box(-w / 2 + armWidth, w / 2 - armWidth, baseTop, h, -d / 2, -d / 2 + backDepth, .body, radius: 0.04)
        let seatCount = kind == .singleSeat ? 1 : max(1, Int(((w - 2 * armWidth) / 0.68).rounded()))
        for (x0, x1) in segments(from: -w / 2 + armWidth, to: w / 2 - armWidth, count: seatCount) {
            box(x0 + 0.006, x1 - 0.006, baseTop, seatTop, -d / 2 + backDepth + 0.005, d / 2 - 0.015, .soft, radius: 0.05)
            box(x0 + 0.006, x1 - 0.006, seatTop, min(h - 0.03, armTop + 0.2), -d / 2 + backDepth, -d / 2 + backDepth + 0.16, .soft, radius: 0.06)
        }
    }

    // MARK: Beds

    mutating func bed() {
        let legHeight: Float = 0.1
        let hasHeadboard = h > 0.78
        let mattressTop = hasHeadboard ? clamp(h * 0.55, 0.42, 0.65) : h
        let headboard = clamp(d * 0.03, 0.04, 0.08)

        for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
            let x = sx < 0 ? -w / 2 + 0.03 : w / 2 - 0.09
            let z = sz < 0 ? -d / 2 + headboard : d / 2 - 0.09
            box(x, x + 0.06, 0, legHeight, z, z + 0.06, .accent)
        }
        box(-w / 2, w / 2, legHeight, max(mattressTop - 0.2, legHeight + 0.06), -d / 2 + headboard, d / 2, .body, radius: 0.015)
        box(-w / 2, w / 2, legHeight * 0.5, h, -d / 2, -d / 2 + headboard, .body, radius: 0.02)
        box(-w / 2 + 0.03, w / 2 - 0.03, mattressTop - 0.21, mattressTop - 0.025, -d / 2 + headboard + 0.01, d / 2 - 0.02, .linen, radius: 0.05)
        // The duvet covers the lower two-thirds and hangs a little over the sides.
        box(-w / 2 + 0.008, w / 2 - 0.008, mattressTop - 0.15, mattressTop, -d / 2 + headboard + min(0.5, d * 0.25), d / 2 - 0.005, .top, radius: 0.05)
        let pillowCount: Float = w >= 1.2 ? 2 : 1
        let gap: Float = 0.06
        let pillowWidth = (w - 0.16 - gap * (pillowCount - 1)) / pillowCount
        for index in 0..<Int(pillowCount) {
            let x0 = -w / 2 + 0.08 + Float(index) * (pillowWidth + gap)
            box(x0, x0 + pillowWidth, mattressTop - 0.06, min(mattressTop + 0.1, h), -d / 2 + headboard + 0.05, -d / 2 + headboard + 0.05 + min(0.38, d * 0.2), .soft, radius: 0.06)
        }
    }

    mutating func crib() {
        let post: Float = 0.045
        let base = min(0.3, h * 0.35)
        box(-w / 2 + post, w / 2 - post, base - 0.05, base, -d / 2 + post, d / 2 - post, .body)
        box(-w / 2 + post, w / 2 - post, base, base + 0.1, -d / 2 + post, d / 2 - post, .linen, radius: 0.03)
        for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
            let x = sx < 0 ? -w / 2 : w / 2 - post
            let z = sz < 0 ? -d / 2 : d / 2 - post
            box(x, x + post, 0, h, z, z + post, .body, radius: 0.008)
        }
        box(-w / 2, w / 2, h - 0.04, h, -d / 2, -d / 2 + 0.03, .body)
        box(-w / 2, w / 2, h - 0.04, h, d / 2 - 0.03, d / 2, .body)
        box(-w / 2, -w / 2 + 0.03, h - 0.04, h, -d / 2, d / 2, .body)
        box(w / 2 - 0.03, w / 2, h - 0.04, h, -d / 2, d / 2, .body)
        let slat: Float = 0.022
        for x in stride(from: -w / 2 + post + 0.06, to: w / 2 - post - 0.03, by: 0.085) {
            box(x, x + slat, base, h - 0.04, -d / 2 + 0.005, -d / 2 + 0.025, .body)
            box(x, x + slat, base, h - 0.04, d / 2 - 0.025, d / 2 - 0.005, .body)
        }
        for z in stride(from: -d / 2 + post + 0.06, to: d / 2 - post - 0.03, by: 0.085) {
            box(-w / 2 + 0.005, -w / 2 + 0.025, base, h - 0.04, z, z + slat, .body)
            box(w / 2 - 0.025, w / 2 - 0.005, base, h - 0.04, z, z + slat, .body)
        }
    }

    // MARK: Storage

    mutating func shelving(light: Bool, withBooks: Bool) {
        let t: Float = light ? 0.025 : 0.02
        let plinth: Float = light ? 0 : 0.06
        box(-w / 2, -w / 2 + t, 0, h, -d / 2, d / 2, .body)
        box(w / 2 - t, w / 2, 0, h, -d / 2, d / 2, .body)
        box(-w / 2, w / 2, h - t, h, -d / 2, d / 2, .body)
        if light {
            box(-w / 2 + t, w / 2 - t, 0.04, 0.04 + t, -d / 2, d / 2, .body)
        } else {
            box(-w / 2 + t, w / 2 - t, 0, plinth + t, -d / 2, d / 2 - 0.012, .body)
            box(-w / 2 + t, w / 2 - t, plinth, h - t, -d / 2, -d / 2 + 0.012, .body)
        }
        let bottom = light ? 0.04 + t : plinth + t
        let inner = h - t - bottom
        guard inner > 0.12 else { return }
        let levels = max(1, Int((inner / 0.34).rounded()))
        let gap = inner / Float(levels)
        for level in 1..<max(levels, 1) {
            let y = bottom + Float(level) * gap
            box(-w / 2 + t, w / 2 - t, y - 0.01, y + 0.01, -d / 2 + 0.012, d / 2, .body)
        }
        guard withBooks else { return }
        for level in 0..<levels {
            let y0 = bottom + Float(level) * gap + (level > 0 ? 0.01 : 0)
            let space = gap - (level > 0 ? 0.02 : 0.01)
            guard space > 0.1 else { continue }
            // Some shelves are half empty, as real ones are.
            let fill = random.next() < (light ? 0.5 : 0.25) ? Float(0.45) : Float(1)
            var x = -w / 2 + t + 0.008 + random.next(0, 0.04)
            let end = -w / 2 + t + (w - 2 * t) * fill - 0.02
            var booksOnShelf = 0
            while x < end, booksOnShelf < 40 {
                if random.next() < 0.08 {
                    x += random.next(0.04, 0.1)
                    continue
                }
                let thickness = random.next(0.018, 0.045)
                let bookHeight = min(space * random.next(0.62, 0.9), 0.36)
                let bookDepth = min(d - 0.03, random.next(0.15, 0.24))
                box(x, min(x + thickness, w / 2 - t), y0, y0 + bookHeight, d / 2 - 0.01 - bookDepth, d / 2 - 0.01, .book(Int(random.next() * 5)))
                x += thickness + 0.002
                booksOnShelf += 1
            }
        }
    }

    mutating func displayCabinet() {
        let t: Float = 0.02
        let plinth: Float = 0.06
        box(-w / 2, -w / 2 + t, 0, h, -d / 2, d / 2 - 0.015, .body)
        box(w / 2 - t, w / 2, 0, h, -d / 2, d / 2 - 0.015, .body)
        box(-w / 2, w / 2, h - t, h, -d / 2, d / 2 - 0.015, .body)
        box(-w / 2 + t, w / 2 - t, 0, plinth + t, -d / 2, d / 2 - 0.015, .body)
        box(-w / 2 + t, w / 2 - t, plinth, h - t, -d / 2, -d / 2 + 0.012, .body)
        let inner = h - t - plinth - t
        let levels = max(1, Int((inner / 0.36).rounded()))
        for level in 1..<max(levels, 1) {
            let y = plinth + t + Float(level) * inner / Float(levels)
            box(-w / 2 + t, w / 2 - t, y - 0.006, y + 0.006, -d / 2 + 0.012, d / 2 - 0.02, .glass)
        }
        for (x0, x1) in segments(from: -w / 2 + t, to: w / 2 - t, count: w > 0.6 ? 2 : 1) {
            box(x0 + 0.003, x1 - 0.003, plinth + t, h - t, d / 2 - 0.015, d / 2 - 0.008, .glass)
            box(x0 + 0.003, x1 - 0.003, plinth + t, plinth + t + 0.03, d / 2 - 0.015, d / 2 - 0.006, .front)
            box(x0 + 0.003, x1 - 0.003, h - t - 0.03, h - t, d / 2 - 0.015, d / 2 - 0.006, .front)
        }
    }

    mutating func wardrobe() {
        let plinth: Float = 0.06
        box(-w / 2, w / 2, plinth, h, -d / 2, d / 2 - 0.025, .body, radius: 0.004)
        box(-w / 2 + 0.01, w / 2 - 0.01, 0, plinth, -d / 2 + 0.02, d / 2 - 0.045, .accent)
        let doors = w > 1.4 ? 3 : (w > 0.55 ? 2 : 1)
        for (index, (x0, x1)) in segments(from: -w / 2, to: w / 2, count: doors).enumerated() {
            box(x0 + 0.002, x1 - 0.002, plinth + 0.004, h - 0.004, d / 2 - 0.025, d / 2 - 0.012, .front, radius: 0.004)
            let handleX = index % 2 == 0 ? x1 - 0.045 : x0 + 0.03
            box(handleX, handleX + 0.015, h * 0.45, h * 0.45 + 0.22, d / 2 - 0.012, d / 2, .metal, radius: 0.004)
        }
    }

    mutating func cabinetry(archetype: ObjectArchetype) {
        let legs: Float = (archetype == .nightstand || archetype == .tvStand) && h < 0.8 ? 0.08 : (archetype == .wallCabinet ? 0 : 0.04)
        let topThickness: Float = archetype == .wallCabinet ? 0.018 : 0.025
        box(-w / 2, w / 2, h - topThickness, h, -d / 2, d / 2, .top, radius: 0.004)
        box(-w / 2 + 0.005, w / 2 - 0.005, legs, h - topThickness, -d / 2, d / 2 - 0.022, .body)
        if legs > 0 {
            let leg: Float = legs >= 0.08 ? 0.035 : 0.05
            for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
                let x = sx < 0 ? -w / 2 + 0.02 : w / 2 - 0.02 - leg
                let z = sz < 0 ? -d / 2 + 0.02 : d / 2 - 0.04 - leg
                box(x, x + leg, 0, legs, z, z + leg, .accent)
            }
        }

        let bodyBottom = legs
        let bodyTop = h - topThickness
        let rows: Int
        let columns: Int
        let drawers: Bool
        switch archetype {
        case .dresser:
            rows = Int(clamp(((bodyTop - bodyBottom) / 0.2).rounded(), 2, 6))
            columns = w > 1.0 ? 2 : 1
            drawers = true
        case .nightstand:
            rows = bodyTop - bodyBottom > 0.42 ? 2 : 1
            columns = 1
            drawers = true
        case .tvStand:
            rows = 1
            columns = Int(clamp((w / 0.45).rounded(), 2, 5))
            drawers = h < 0.5
        default:
            rows = 1
            columns = w > 0.6 ? 2 : 1
            drawers = false
        }
        let rowHeight = (bodyTop - bodyBottom) / Float(rows)
        for row in 0..<rows {
            let y0 = bodyBottom + Float(row) * rowHeight
            let y1 = y0 + rowHeight
            for (column, (x0, x1)) in segments(from: -w / 2 + 0.005, to: w / 2 - 0.005, count: columns).enumerated() {
                box(x0 + 0.003, x1 - 0.003, y0 + 0.004, y1 - 0.004, d / 2 - 0.022, d / 2 - 0.01, .front, radius: 0.003)
                if drawers {
                    let centerX = (x0 + x1) / 2
                    let handleY = y0 + rowHeight * 0.62
                    box(centerX - min(0.06, (x1 - x0) * 0.2), centerX + min(0.06, (x1 - x0) * 0.2), handleY - 0.007, handleY + 0.007, d / 2 - 0.01, d / 2, .metal, radius: 0.003)
                } else {
                    let handleX = column % 2 == 0 ? x1 - 0.035 : x0 + 0.02
                    let handleY = archetype == .wallCabinet ? y0 + 0.04 : y1 - rowHeight * 0.25
                    box(handleX, handleX + 0.015, handleY - 0.05, handleY + 0.05, d / 2 - 0.01, d / 2, .metal, radius: 0.003)
                }
            }
        }
    }

    // MARK: Appliances

    mutating func refrigerator() {
        box(-w / 2, w / 2, 0.03, h, -d / 2, d / 2 - 0.03, .body, radius: 0.02)
        box(-w / 2 + 0.03, w / 2 - 0.03, 0, 0.03, -d / 2 + 0.03, d / 2 - 0.06, .rubber)
        let split = h > 1.4 ? h * 0.38 : 0
        if split > 0 {
            box(-w / 2 + 0.004, w / 2 - 0.004, 0.035, split - 0.004, d / 2 - 0.03, d / 2 - 0.013, .front, radius: 0.015)
            box(-w / 2 + 0.004, w / 2 - 0.004, split + 0.004, h - 0.004, d / 2 - 0.03, d / 2 - 0.013, .front, radius: 0.015)
            box(w / 2 - 0.08, w / 2 - 0.055, split + 0.08, min(split + 0.6, h - 0.1), d / 2 - 0.013, d / 2, .chrome, radius: 0.008)
            box(w / 2 - 0.08, w / 2 - 0.055, max(split - 0.35, 0.1), split - 0.06, d / 2 - 0.013, d / 2, .chrome, radius: 0.008)
        } else {
            box(-w / 2 + 0.004, w / 2 - 0.004, 0.035, h - 0.004, d / 2 - 0.03, d / 2 - 0.013, .front, radius: 0.015)
            box(w / 2 - 0.08, w / 2 - 0.055, h * 0.45, h * 0.85, d / 2 - 0.013, d / 2, .chrome, radius: 0.008)
        }
    }

    mutating func range() {
        box(-w / 2, w / 2, 0, h - 0.02, -d / 2, d / 2 - 0.02, .body, radius: 0.01)
        box(-w / 2 + 0.01, w / 2 - 0.01, h - 0.02, h - 0.006, -d / 2 + 0.01, d / 2 - 0.03, .darkGlass, radius: 0.004)
        let burner = min(w, d) * 0.26
        for (sx, sz) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] as [(Float, Float)] {
            let cx = sx * w / 4
            let cz = sz * d / 4 - 0.01
            cylinder(.y, cx - burner / 2, cx + burner / 2, h - 0.007, h, cz - burner / 2, cz + burner / 2, .soot)
        }
        let doorTop = h * 0.74
        box(-w / 2 + 0.015, w / 2 - 0.015, 0.08, doorTop, d / 2 - 0.02, d / 2 - 0.008, .front, radius: 0.008)
        box(-w / 2 + 0.07, w / 2 - 0.07, 0.18, doorTop - 0.12, d / 2 - 0.008, d / 2 - 0.003, .darkGlass, radius: 0.006)
        box(-w / 2 + 0.07, w / 2 - 0.07, doorTop - 0.07, doorTop - 0.05, d / 2 - 0.004, d / 2, .chrome, radius: 0.006)
        box(-w / 2 + 0.015, w / 2 - 0.015, doorTop + 0.02, h - 0.03, d / 2 - 0.02, d / 2 - 0.008, .accent)
        let knobY = (doorTop + 0.02 + h - 0.03) / 2
        for index in 0..<4 {
            let x = -w * 0.3 + Float(index) * w * 0.2
            cylinder(.z, x - 0.018, x + 0.018, knobY - 0.018, knobY + 0.018, d / 2 - 0.008, d / 2, .chrome)
        }
    }

    mutating func washer() {
        box(-w / 2, w / 2, 0.02, h, -d / 2, d / 2 - 0.01, .body, radius: 0.02)
        box(-w / 2 + 0.03, w / 2 - 0.03, 0, 0.02, -d / 2 + 0.03, d / 2 - 0.05, .rubber)
        box(-w / 2 + 0.01, w / 2 - 0.01, h - 0.12, h - 0.01, d / 2 - 0.01, d / 2 - 0.004, .accent, radius: 0.006)
        let ring = min(w, h) * 0.62
        let center = h * 0.42
        cylinder(.z, -ring / 2, ring / 2, center - ring / 2, center + ring / 2, d / 2 - 0.01, d / 2 - 0.002, .chrome)
        let glass = ring * 0.74
        cylinder(.z, -glass / 2, glass / 2, center - glass / 2, center + glass / 2, d / 2 - 0.002, d / 2, .darkGlass)
    }

    mutating func waterHeater() {
        let diameter = min(w, d) * 0.96
        cylinder(.y, -diameter / 2, diameter / 2, 0.04, h - 0.04, -diameter / 2, diameter / 2, .body)
        cylinder(.y, -diameter * 0.45, diameter * 0.45, h - 0.04, h, -diameter * 0.45, diameter * 0.45, .metal)
        for x in [-diameter * 0.2, diameter * 0.2] {
            cylinder(.y, x - 0.015, x + 0.015, 0, 0.04, -0.015, 0.015, .metal)
        }
    }

    mutating func piano() {
        let cabinetDepth = d * 0.45
        let keyBed: Float = min(0.72, h - 0.05)
        box(-w / 2, w / 2, 0, h, -d / 2, -d / 2 + cabinetDepth, .body, radius: 0.01)
        box(-w / 2 + 0.05, w / 2 - 0.05, keyBed - 0.1, keyBed, -d / 2 + cabinetDepth, d / 2 - 0.01, .body)
        box(-w / 2 + 0.06, w / 2 - 0.06, keyBed, keyBed + 0.02, d / 2 - 0.17, d / 2 - 0.02, .porcelain)
        box(-w / 2 + 0.06, w / 2 - 0.06, keyBed + 0.02, keyBed + 0.035, d / 2 - 0.17, d / 2 - 0.1, .soot)
        for x in [-w / 2, w / 2 - 0.05] {
            box(x, x + 0.05, 0, keyBed + 0.06, -d / 2 + cabinetDepth, d / 2, .body)
        }
    }

    mutating func television(onStand: Bool) {
        let panelThickness = min(0.05, d)
        let screenHeight = min(h, w * 0.6)
        let hasStand = onStand && h > screenHeight + 0.06
        let z0 = onStand ? -panelThickness / 2 : -d / 2
        box(-w / 2, w / 2, h - screenHeight, h, z0, z0 + panelThickness - 0.003, .body, radius: 0.008)
        box(-w / 2 + 0.012, w / 2 - 0.012, h - screenHeight + 0.012, h - 0.012, z0 + panelThickness - 0.003, z0 + panelThickness, .screen)
        if hasStand {
            box(-0.03, 0.03, 0.02, h - screenHeight + 0.05, -0.02, 0.02, .metal)
            box(-w * 0.2, w * 0.2, 0, 0.02, -min(d / 2, 0.12), min(d / 2, 0.12), .metal, radius: 0.006)
        }
    }

    mutating func builtIn(category: RoomObjectCategory) {
        switch category {
        case .sink:
            box(-w / 2, w / 2, 0.06, h - 0.04, -d / 2, d / 2 - 0.022, .body)
            box(-w / 2 + 0.02, w / 2 - 0.02, 0, 0.06, -d / 2 + 0.02, d / 2 - 0.06, .accent)
            box(-w / 2, w / 2, h - 0.04, h, -d / 2, d / 2, .top, radius: 0.004)
            box(-w * 0.32, w * 0.32, h - 0.004, h, -d * 0.22, d * 0.3, .metal, radius: 0.02)
            for (x0, x1) in segments(from: -w / 2, to: w / 2, count: w > 0.6 ? 2 : 1) {
                box(x0 + 0.004, x1 - 0.004, 0.065, h - 0.045, d / 2 - 0.022, d / 2 - 0.008, .front, radius: 0.003)
            }
        case .toilet:
            let tankHeight = min(0.38, h * 0.45)
            let bowlTop = max(h - tankHeight - 0.02, min(0.38, h * 0.6))
            box(-w * 0.45, w * 0.45, bowlTop - 0.02, h, -d / 2, -d / 2 + min(0.2, d * 0.3), .body, radius: 0.025)
            box(-w * 0.18, w * 0.18, 0, bowlTop * 0.7, -d / 2 + 0.12, d * 0.12, .body, radius: 0.05)
            cylinder(.y, -w * 0.42, w * 0.42, bowlTop - 0.2, bowlTop - 0.02, -d / 2 + 0.16, d / 2 - 0.01, .body)
            cylinder(.y, -w * 0.44, w * 0.44, bowlTop - 0.02, bowlTop + 0.01, -d / 2 + 0.16, d / 2, .accent)
        case .bathtub:
            let wall: Float = 0.07
            box(-w / 2, w / 2, 0, h, -d / 2, -d / 2 + wall, .body, radius: 0.02)
            box(-w / 2, w / 2, 0, h, d / 2 - wall, d / 2, .body, radius: 0.02)
            box(-w / 2, -w / 2 + wall, 0, h, -d / 2, d / 2, .body, radius: 0.02)
            box(w / 2 - wall, w / 2, 0, h, -d / 2, d / 2, .body, radius: 0.02)
            box(-w / 2 + wall, w / 2 - wall, 0, 0.12, -d / 2 + wall, d / 2 - wall, .body)
        case .dishwasher:
            box(-w / 2, w / 2, 0.06, h, -d / 2, d / 2 - 0.02, .body)
            box(-w / 2 + 0.02, w / 2 - 0.02, 0, 0.06, -d / 2 + 0.02, d / 2 - 0.06, .accent)
            box(-w / 2 + 0.004, w / 2 - 0.004, 0.065, h - 0.1, d / 2 - 0.02, d / 2 - 0.008, .front, radius: 0.006)
            box(-w / 2 + 0.004, w / 2 - 0.004, h - 0.095, h - 0.005, d / 2 - 0.02, d / 2 - 0.008, .accent, radius: 0.004)
            box(-w * 0.35, w * 0.35, h - 0.13, h - 0.11, d / 2 - 0.008, d / 2, .chrome, radius: 0.006)
        case .fireplace:
            box(-w / 2, w / 2, 0, h - 0.06, -d / 2, d / 2 - 0.02, .body, radius: 0.005)
            box(-w / 2, w / 2, h - 0.06, h, -d / 2, d / 2, .top, radius: 0.005)
            box(-w * 0.3, w * 0.3, 0.08, max(min(h * 0.6, h - 0.15), 0.2), d / 2 - 0.02, d / 2 - 0.005, .soot)
            box(-w / 2 + 0.02, w / 2 - 0.02, 0, 0.06, d / 2 - 0.02, d / 2, .accent)
        case .stairs:
            let steps = max(2, Int((h / 0.18).rounded()))
            let run = d / Float(steps)
            let rise = h / Float(steps)
            for step in 0..<steps {
                box(-w / 2, w / 2, 0, Float(step + 1) * rise, d / 2 - Float(step + 1) * run, d / 2 - Float(step) * run, .body)
            }
        case .stove, .oven:
            box(-w / 2, w / 2, 0, h, -d / 2, d / 2 - 0.02, .body, radius: 0.008)
            box(-w / 2 + 0.02, w / 2 - 0.02, 0.04, h - 0.04, d / 2 - 0.02, d / 2 - 0.008, .front, radius: 0.006)
            box(-w / 2 + 0.07, w / 2 - 0.07, 0.1, h - 0.16, d / 2 - 0.008, d / 2 - 0.003, .darkGlass)
            box(-w / 2 + 0.07, w / 2 - 0.07, h - 0.12, h - 0.1, d / 2 - 0.004, d / 2, .chrome)
        case .washerDryer:
            washer()
        case .mirror:
            let frame = min(0.04, min(w, h) * 0.08)
            box(-w / 2, w / 2, 0, h, -d / 2, d / 2 - 0.004, .body, radius: 0.004)
            box(-w / 2 + frame, w / 2 - frame, frame, h - frame, d / 2 - 0.004, d / 2, .glass)
        case .wallMounted:
            let frame = min(0.035, min(w, h) * 0.08)
            box(-w / 2, w / 2, 0, h, -d / 2, d / 2 - 0.003, .body, radius: 0.003)
            box(-w / 2 + frame, w / 2 - frame, frame, h - frame, d / 2 - 0.003, d / 2, .front)
        case .ceilingFixture:
            // A canopy at the ceiling, a drop rod, and a shade or fan body at the bottom of the box.
            let shadeHeight = min(h * 0.45, 0.35)
            let canopy = min(w, d) * 0.25
            box(-canopy / 2, canopy / 2, h - 0.03, h, -canopy / 2, canopy / 2, .metal, radius: 0.01)
            box(-0.008, 0.008, shadeHeight, h - 0.03, -0.008, 0.008, .metal)
            cylinder(.y, -w / 2, w / 2, 0, shadeHeight, -d / 2, d / 2, .body)
        default:
            plainBlock()
        }
    }

    /// A floor lamp (tall: weighted base, pole, shade) or a table lamp (short: base and shade).
    mutating func lamp() {
        let shadeHeight = min(h * (h > 0.9 ? 0.25 : 0.45), 0.4)
        let shadeWidth = min(w, d)
        let baseWidth = shadeWidth * (h > 0.9 ? 0.7 : 0.55)
        let baseHeight = min(0.04, h * 0.1)
        cylinder(.y, -baseWidth / 2, baseWidth / 2, 0, baseHeight, -baseWidth / 2, baseWidth / 2, .accent)
        box(-0.012, 0.012, baseHeight, h - shadeHeight * 0.6, -0.012, 0.012, .metal)
        cylinder(.y, -shadeWidth / 2, shadeWidth / 2, h - shadeHeight, h, -shadeWidth / 2, shadeWidth / 2, .linen)
    }

    mutating func plainBlock() {
        box(-w / 2, w / 2, 0, h, -d / 2, d / 2, .body, radius: min(0.03, min(w, h, d) * 0.2))
    }

    // MARK: Helpers

    /// Splits a span into `count` equal segments.
    private func segments(from start: Float, to end: Float, count: Int) -> [(Float, Float)] {
        guard end > start, count > 0 else { return [] }
        let step = (end - start) / Float(count)
        return (0..<count).map { (start + Float($0) * step, start + Float($0 + 1) * step) }
    }

    /// Splits a span into segments close to `target` long.
    private func segments(from start: Float, to end: Float, target: Float) -> [(Float, Float)] {
        segments(from: start, to: end, count: max(1, Int(((end - start) / target).rounded())))
    }

    private func clamp(_ value: Float, _ low: Float, _ high: Float) -> Float { min(max(value, low), high) }
}

/// A small deterministic generator, so a room's books look the same every time it's drawn.
nonisolated struct SeededRandom: Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> Float {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Float(state >> 40) / Float(1 << 24)
    }

    mutating func next(_ low: Float, _ high: Float) -> Float { low + (high - low) * next() }
}

extension UUID {
    /// A stable 64-bit seed from the identifier's bytes.
    nonisolated var seed: UInt64 {
        withUnsafeBytes(of: uuid) { buffer in
            buffer.prefix(8).enumerated().reduce(UInt64(0)) { $0 | UInt64($1.element) << (UInt64($1.offset) * 8) }
        }
    }
}

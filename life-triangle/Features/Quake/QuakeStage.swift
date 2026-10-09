//
//  QuakeStage.swift
//  life-triangle
//
//  The 3D earthquake stage: the scanned room as a dollhouse, shaken by the
//  simulated floor motion. Nothing here decides anything — every object's
//  slide, tilt, and fall is played back from the analytic simulation's own
//  record, so what people watch is the result they're told about. The whole
//  room moves with the floor's real displacement (unless Reduce Motion is on).
//

import RealityKit
import SwiftUI
import UIKit

@MainActor
final class QuakeStage {
    /// Added to the RealityView once; never moves.
    let root = Entity()
    /// The room itself, which shakes with the floor.
    private let room = Entity()
    let camera = PerspectiveCamera()

    private(set) var bodies: [QuakeBody] = []
    private var entities: [UUID: ModelEntity] = [:]
    private var restTransforms: [UUID: simd_float4x4] = [:]
    private var playOrder: [QuakeBody] = []
    private(set) var center: SIMD3<Float> = .zero
    private(set) var radius: Float = 2.5
    /// Half the diagonal of the room's footprint, m.
    private(set) var diagonalRadius: Float = 3
    static let verticalFieldOfView: Float = 60
    private(set) var roomYaw: Float = 0

    init(input: QuakeRoomInput) {
        root.addChild(room)
        camera.camera = PerspectiveCameraComponent(near: 0.05, far: 200, fieldOfViewInDegrees: Self.verticalFieldOfView)
        addLights()
        rebuild(input: input)
    }

    // MARK: Building

    func rebuild(input: QuakeRoomInput) {
        room.children.removeAll()
        entities.removeAll()
        restTransforms.removeAll()

        bodies = QuakeBodyBuilder.bodies(for: input)
        let ids = Set(bodies.map(\.id))
        playOrder = bodies.filter { $0.hostID == nil || !ids.contains($0.hostID!) } + bodies.filter { $0.hostID != nil && ids.contains($0.hostID!) }
        let floorY = QuakeBodyBuilder.floorHeight(objects: input.objects, surfaces: input.surfaces)

        let walls = input.surfaces.filter { if case .wall = $0.kind { return true } else { return false } }
        computeBounds(input: input, floorY: floorY)
        roomYaw = walls.max { $0.footprint.halfWidth < $1.footprint.halfWidth }?.footprint.yaw ?? 0

        addFloor(input: input, floorY: floorY)
        for surface in input.surfaces {
            switch surface.kind {
            case .wall:
                room.addChild(box(surface.footprint, thickness: 0.06, color: UIColor(red: 0.80, green: 0.83, blue: 0.90, alpha: 0.30)))
            case .window:
                room.addChild(box(surface.footprint, thickness: 0.09, color: UIColor(red: 0.45, green: 0.80, blue: 1.0, alpha: 0.45)))
            case .door, .opening:
                room.addChild(box(surface.footprint, thickness: 0.08, color: UIColor(red: 0.55, green: 0.40, blue: 0.28, alpha: 0.85)))
            case .floor, .other:
                break
            }
        }

        for body in bodies {
            let footprint = body.footprint
            let size = SIMD3<Float>(max(footprint.halfWidth * 2, 0.03), max(footprint.verticalExtent, 0.03), max(footprint.halfDepth * 2, 0.03))
            let entity = ModelEntity(
                mesh: .generateBox(size: size, cornerRadius: min(0.015, size.min() * 0.2)),
                materials: [Self.material(for: body.archetype, band: nil, selected: false)]
            )
            entity.name = body.id.uuidString
            let rest = Transform(
                rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]),
                translation: [footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ]
            ).matrix
            entity.transform = Transform(matrix: rest)
            entity.generateCollisionShapes(recursive: false)
            entity.components.set(InputTargetComponent())
            if body.isSimulated && body.placement == .floor {
                entity.components.set(GroundingShadowComponent(castsShadow: true))
            }
            entities[body.id] = entity
            restTransforms[body.id] = rest
            room.addChild(entity)
        }
    }

    private func computeBounds(input: QuakeRoomInput, floorY: Float) {
        let footprints = input.surfaces.map(\.footprint) + input.objects.map(\.footprint)
        let corners = footprints.flatMap(\.corners)
        guard let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
              let minZ = corners.map(\.y).min(), let maxZ = corners.map(\.y).max() else { return }
        center = [(minX + maxX) / 2, floorY, (minZ + maxZ) / 2]
        radius = max(max(maxX - minX, maxZ - minZ) / 2, 1.5)
        diagonalRadius = max(((maxX - minX) * (maxX - minX) + (maxZ - minZ) * (maxZ - minZ)).squareRoot() / 2, 2)
    }

    private func addFloor(input: QuakeRoomInput, floorY: Float) {
        let floors = input.surfaces.filter { if case .floor = $0.kind { return true } else { return false } }
        let color = UIColor(red: 0.30, green: 0.32, blue: 0.38, alpha: 1)
        if floors.isEmpty {
            let floor = ModelEntity(
                mesh: .generateBox(size: [radius * 2, 0.04, radius * 2]),
                materials: [SimpleMaterial(color: color, roughness: 0.9, isMetallic: false)]
            )
            floor.transform = Transform(rotation: simd_quatf(angle: roomYaw, axis: [0, 1, 0]), translation: [center.x, floorY - 0.02, center.z])
            room.addChild(floor)
        } else {
            for surface in floors {
                let footprint = surface.footprint
                let floor = ModelEntity(
                    mesh: .generateBox(size: [footprint.halfWidth * 2, 0.04, footprint.halfDepth * 2]),
                    materials: [SimpleMaterial(color: color, roughness: 0.9, isMetallic: false)]
                )
                floor.transform = Transform(rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]), translation: [footprint.centerX, floorY - 0.02, footprint.centerZ])
                room.addChild(floor)
            }
        }
    }

    private func box(_ footprint: OrientedRect2D, thickness: Float, color: UIColor) -> ModelEntity {
        let entity = ModelEntity(
            mesh: .generateBox(size: [max(footprint.halfWidth * 2, 0.02), max(footprint.verticalExtent, 0.02), thickness]),
            materials: [SimpleMaterial(color: color, roughness: 0.8, isMetallic: false)]
        )
        entity.transform = Transform(
            rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]),
            translation: [footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ]
        )
        return entity
    }

    private func addLights() {
        let key = DirectionalLight()
        key.light.intensity = 2600
        key.shadow = DirectionalLightComponent.Shadow(maximumDistance: 12, depthBias: 2)
        key.look(at: .zero, from: [2.5, 6, 3.5], relativeTo: nil)
        root.addChild(key)

        let fill = DirectionalLight()
        fill.light.intensity = 900
        fill.look(at: .zero, from: [-4, 3, -2], relativeTo: nil)
        root.addChild(fill)
    }

    // MARK: Appearance

    static func material(for archetype: ObjectArchetype, band: HazardBand?, selected: Bool) -> SimpleMaterial {
        if let band, band.isHazard || selected {
            let base = UIColor(band.tintColor).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            return SimpleMaterial(color: selected ? base : base.withAlphaComponent(0.92), roughness: 0.55, isMetallic: false)
        }
        let color: UIColor
        switch archetype {
        case .bookcase, .lightShelf, .wardrobe, .dresser, .nightstand, .tvStand, .cabinet, .wallCabinet, .desk, .diningTable, .coffeeTable, .chair, .crib, .piano:
            color = UIColor(red: 0.66, green: 0.49, blue: 0.34, alpha: 1)
        case .displayCabinet:
            color = UIColor(red: 0.62, green: 0.70, blue: 0.76, alpha: 1)
        case .refrigerator, .range, .washer, .waterHeater:
            color = UIColor(red: 0.88, green: 0.89, blue: 0.91, alpha: 1)
        case .television, .wallTelevision:
            color = UIColor(red: 0.10, green: 0.11, blue: 0.13, alpha: 1)
        case .sofa, .officeChair:
            color = UIColor(red: 0.42, green: 0.50, blue: 0.62, alpha: 1)
        case .bed:
            color = UIColor(red: 0.86, green: 0.84, blue: 0.80, alpha: 1)
        case .builtIn:
            color = UIColor(red: 0.62, green: 0.64, blue: 0.68, alpha: 1)
        case .unknownObject:
            color = UIColor(red: 0.30, green: 0.62, blue: 0.64, alpha: 1)
        }
        return SimpleMaterial(color: selected ? color.withAlphaComponent(1) : color, roughness: 0.7, isMetallic: false)
    }

    /// Colors hazards by band (after a run), or shows everything in its natural color.
    func tint(bands: [UUID: HazardBand]?, selected: UUID?) {
        selectedID = selected
        for body in bodies {
            guard let entity = entities[body.id] else { continue }
            entity.model?.materials = [Self.material(for: body.archetype, band: bands?[body.id], selected: body.id == selected)]
            entity.scale = body.id == selected ? [1.04, 1.04, 1.04] : [1, 1, 1]
        }
    }

    func bodyID(for entity: Entity) -> UUID? {
        var current: Entity? = entity
        while let candidate = current {
            if let id = UUID(uuidString: candidate.name), entities[id] != nil { return id }
            current = candidate.parent
        }
        return nil
    }

    // MARK: Playback

    /// Poses the room and every object for a moment in the simulation's record.
    func apply(_ playback: QuakePlayback, time: Double, shake: Bool) {
        let (index, fraction) = playback.position(at: time)

        if shake, index + 1 < playback.roomOffset.count {
            let offset = mix(playback.roomOffset[index], playback.roomOffset[index + 1], t: fraction)
            room.position = [offset.x, 0, offset.y]
        } else {
            room.position = .zero
        }

        var current: [UUID: simd_float4x4] = [:]
        for body in playOrder {
            guard let entity = entities[body.id], let rest = restTransforms[body.id] else { continue }
            var matrix = rest
            if let track = playback.tracks[body.id], index + 1 < track.tilt.count {
                let slide = mix(track.slide[index], track.slide[index + 1], t: fraction)
                let tilt = track.tilt[index] + (track.tilt[index + 1] - track.tilt[index]) * fraction
                let drop = track.drop[index] + (track.drop[index + 1] - track.drop[index]) * fraction
                matrix = rest * localMotion(for: body, slide: slide, tilt: tilt, drop: drop)
            }
            // Whatever stands on another object rides along with it.
            if let hostID = body.hostID, let hostNow = current[hostID], let hostRest = restTransforms[hostID] {
                matrix = hostNow * hostRest.inverse * matrix
            }
            current[body.id] = matrix
            entity.transform = Transform(matrix: matrix)
            if body.id == selectedID { entity.scale = [1.04, 1.04, 1.04] }
        }
    }

    private var selectedID: UUID?

    /// Back to how the room was scanned.
    func resetPose() {
        room.position = .zero
        for body in bodies {
            if let entity = entities[body.id], let rest = restTransforms[body.id] {
                entity.transform = Transform(matrix: rest)
            }
        }
    }

    /// Slide, then rock about whichever bottom edge it is pivoting on, then drop.
    private func localMotion(for body: QuakeBody, slide: SIMD2<Float>, tilt: Float, drop: Float) -> simd_float4x4 {
        let footprint = body.footprint
        let halfHeight = footprint.verticalExtent / 2
        let side: Float = tilt >= 0 ? 1 : -1
        let translation: SIMD3<Float>
        let pivot: SIMD3<Float>
        let rotation: simd_quatf
        if body.tipsAlongLocalX {
            translation = [slide.x, -drop, slide.y]
            pivot = [side * footprint.halfWidth, -halfHeight, 0]
            rotation = simd_quatf(angle: -tilt, axis: [0, 0, 1])
        } else {
            translation = [slide.y, -drop, slide.x]
            pivot = [0, -halfHeight, side * footprint.halfDepth]
            rotation = simd_quatf(angle: tilt, axis: [1, 0, 0])
        }
        return Self.translation(translation) * Self.translation(pivot) * simd_float4x4(rotation) * Self.translation(-pivot)
    }

    private static func translation(_ v: SIMD3<Float>) -> simd_float4x4 {
        var matrix = matrix_identity_float4x4
        matrix.columns.3 = SIMD4(v.x, v.y, v.z, 1)
        return matrix
    }

    private func mix(_ a: SIMD2<Float>, _ b: SIMD2<Float>, t: Float) -> SIMD2<Float> { a + (b - a) * t }

    // MARK: Camera

    func pointCamera(_ orbit: OrbitCamera) {
        camera.look(at: orbit.lookTarget, from: orbit.position, relativeTo: nil)
    }

    /// A three-quarter view that fits the whole room across the screen's width (`aspect` = width ÷
    /// height), sitting in the upper part of the screen, clear of the panel.
    func defaultCamera(aspect: Float) -> OrbitCamera {
        let halfVertical = Self.verticalFieldOfView / 2 * .pi / 180
        let halfHorizontal = atan(tan(halfVertical) * max(aspect, 0.3))
        let distance = diagonalRadius * 1.12 / tan(halfHorizontal)
        return OrbitCamera(pivot: center + [0, 0.8, 0], yaw: roomYaw + .pi / 4, pitch: 0.8, distance: distance, aimBelow: 0.3)
    }
}

/// A camera circling the room's centre. It aims a little below the centre, so the room sits in
/// the top part of the screen, clear of the panel.
struct OrbitCamera: Equatable {
    var pivot: SIMD3<Float>
    var yaw: Float
    var pitch: Float
    var distance: Float
    /// How far below the pivot the camera aims, as an angle, rad.
    var aimBelow: Float = 0.5

    var position: SIMD3<Float> {
        pivot + SIMD3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
    }

    var lookTarget: SIMD3<Float> {
        let up = SIMD3(-sin(pitch) * sin(yaw), cos(pitch), -sin(pitch) * cos(yaw))
        return pivot - up * distance * tan(aimBelow)
    }
}

/// The RealityView that shows a `QuakeStage`, with drag-to-orbit, pinch-to-zoom, and tap-to-select.
struct QuakeStageView: View {
    let stage: QuakeStage
    /// Called once per rendered frame with the elapsed time, to drive playback.
    var onFrame: (Double) -> Void
    var onSelect: (UUID?) -> Void

    @State private var orbit: OrbitCamera?
    @State private var aspect: Float = 0.46
    @State private var hasUserMovedCamera = false
    @State private var dragStart: OrbitCamera?
    @State private var zoomStart: Float?
    @State private var frameSubscription: EventSubscription?

    var body: some View {
        RealityView { content in
            // The camera must be a top-level entity for RealityView to render through it.
            content.add(stage.camera)
            content.add(stage.root)
            let start = stage.defaultCamera(aspect: aspect)
            stage.pointCamera(start)
            orbit = start
            frameSubscription = content.subscribe(to: SceneEvents.Update.self, on: nil, componentType: nil) { event in
                onFrame(event.deltaTime)
            }
        } update: { _ in
            if let orbit { stage.pointCamera(orbit) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            aspect = Float(size.width / max(size.height, 1))
            if !hasUserMovedCamera { orbit = stage.defaultCamera(aspect: aspect) }
        }
        .gesture(orbitGesture)
        .simultaneousGesture(zoomGesture)
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in onSelect(stage.bodyID(for: value.entity)) }
        )
        .onDisappear {
            frameSubscription?.cancel()
            frameSubscription = nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "3D view of the room"))
        .accessibilityHint(String(localized: "Drag to turn the room, pinch to zoom."))
    }

    private var orbitGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard let current = orbit else { return }
                let start = dragStart ?? current
                if dragStart == nil { dragStart = start }
                hasUserMovedCamera = true
                var next = start
                next.yaw = start.yaw - Float(value.translation.width) / 200
                next.pitch = min(max(start.pitch + Float(value.translation.height) / 260, 0.15), 1.45)
                orbit = next
            }
            .onEnded { _ in dragStart = nil }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                guard let current = orbit else { return }
                let start = zoomStart ?? current.distance
                if zoomStart == nil { zoomStart = start }
                hasUserMovedCamera = true
                var next = current
                next.distance = min(max(start / Float(value.magnification), stage.radius * 0.8), stage.radius * 12)
                orbit = next
            }
            .onEnded { _ in zoomStart = nil }
    }
}

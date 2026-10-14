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
    private var entities: [UUID: Entity] = [:]
    private var paintedParts: [UUID: [RoomModelBuilder.PaintedPart]] = [:]
    private var hazardGlows: [UUID: ModelEntity] = [:]
    private var restTransforms: [UUID: simd_float4x4] = [:]
    private var playOrder: [QuakeBody] = []
    /// Walls with the horizontal direction they face away from the room, for the cutaway view.
    private var walls: [(entity: Entity, outward: SIMD2<Float>, isFaded: Bool)] = []
    private(set) var center: SIMD3<Float> = .zero
    private(set) var radius: Float = 2.5
    /// Half the diagonal of the room's footprint, m.
    private(set) var diagonalRadius: Float = 3
    static let verticalFieldOfView: Float = 60
    private(set) var roomYaw: Float = 0
    /// Fades the walls between the camera and the room, like a dollhouse. Off when the model is
    /// drawn from a photo's own viewpoint inside the room.
    var cutsAwayWalls = true

    init(input: QuakeRoomInput, cutsAwayWalls: Bool = true) {
        self.cutsAwayWalls = cutsAwayWalls
        root.addChild(room)
        camera.camera = PerspectiveCameraComponent(near: 0.05, far: 200, fieldOfViewInDegrees: Self.verticalFieldOfView)
        addLights()
        rebuild(input: input)
    }

    // MARK: Building

    func rebuild(input: QuakeRoomInput) {
        room.children.removeAll()
        entities.removeAll()
        paintedParts.removeAll()
        hazardGlows.removeAll()
        restTransforms.removeAll()
        walls.removeAll()

        bodies = QuakeBodyBuilder.bodies(for: input)
        let ids = Set(bodies.map(\.id))
        playOrder = bodies.filter { $0.hostID == nil || !ids.contains($0.hostID!) } + bodies.filter { $0.hostID != nil && ids.contains($0.hostID!) }
        let floorY = QuakeBodyBuilder.floorHeight(objects: input.objects, surfaces: input.surfaces)

        let wallSurfaces = input.surfaces.filter { if case .wall = $0.kind { return true } else { return false } }
        computeBounds(input: input, floorY: floorY)
        roomYaw = wallSurfaces.max { $0.footprint.halfWidth < $1.footprint.halfWidth }?.footprint.yaw ?? 0

        addFloor(input: input, floorY: floorY)

        var placedHoles = Set<UUID>()
        for wall in wallSurfaces {
            let holes = RoomModelBuilder.holes(in: wall, among: input.surfaces).filter { !placedHoles.contains($0.id) }
            placedHoles.formUnion(holes.map(\.id))
            let entity = RoomModelBuilder.wall(wall, holes: holes)
            room.addChild(entity)
            let outward = -RoomAppearanceAnalyzer.inwardNormal(of: wall.footprint, roomCenter: SIMD2(center.x, center.z))
            walls.append((entity, outward, false))
        }
        // Windows and doors RoomPlan didn't place in a wall.
        for surface in input.surfaces where !placedHoles.contains(surface.id) {
            switch surface.kind {
            case .window: room.addChild(RoomModelBuilder.window(surface))
            case .door(let isOpen) where !isOpen: room.addChild(RoomModelBuilder.door(surface))
            default: break
            }
        }

        let objects = Dictionary(uniqueKeysWithValues: input.objects.map { ($0.id, $0) })
        let archetypes = Dictionary(uniqueKeysWithValues: bodies.map { ($0.id, $0.archetype) })
        let arrangements = FurnitureOrientation.arrangements(objects: input.objects, surfaces: input.surfaces, archetypes: archetypes)
        for body in bodies {
            guard let object = objects[body.id] else { continue }
            let furniture = RoomModelBuilder.furniture(
                for: object, archetype: body.archetype,
                arrangement: arrangements[body.id] ?? .init(facing: .positiveZ, cornerSide: -1)
            )
            if body.isSimulated && body.placement == .floor {
                for part in furniture.parts { part.entity.components.set(GroundingShadowComponent(castsShadow: true)) }
            }
            entities[body.id] = furniture.root
            paintedParts[body.id] = furniture.parts
            restTransforms[body.id] = furniture.root.transform.matrix
            room.addChild(furniture.root)

            // A glow on the floor where the object stands, shown when it's rated a hazard.
            let footprint = body.footprint
            let glow = ModelEntity(
                mesh: .generatePlane(width: footprint.halfWidth * 2 + 0.16, depth: footprint.halfDepth * 2 + 0.16, cornerRadius: 0.08),
                materials: [UnlitMaterial(color: .clear)]
            )
            glow.transform = Transform(rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]), translation: [footprint.centerX, floorY + 0.006, footprint.centerZ])
            glow.isEnabled = false
            hazardGlows[body.id] = glow
            room.addChild(glow)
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
        if floors.isEmpty {
            let footprint = OrientedRect2D(centerX: center.x, centerZ: center.z, halfWidth: radius, halfDepth: radius, yaw: roomYaw, minY: floorY - 0.01, maxY: floorY)
            room.addChild(RoomModelBuilder.floor(footprint, color: nil, texture: input.floorTexture, tileSize: input.floorTextureTileSize))
        } else {
            for surface in floors {
                var footprint = surface.footprint
                footprint.maxY = floorY
                room.addChild(RoomModelBuilder.floor(footprint, color: surface.color, texture: input.floorTexture, tileSize: input.floorTextureTileSize))
            }
        }
    }

    private func addLights() {
        let key = DirectionalLight()
        key.light.intensity = 3200
        key.light.color = UIColor(red: 1, green: 0.97, blue: 0.92, alpha: 1)
        key.shadow = DirectionalLightComponent.Shadow(maximumDistance: 14, depthBias: 2)
        key.look(at: .zero, from: [2.5, 6, 3.5], relativeTo: nil)
        root.addChild(key)

        let fill = DirectionalLight()
        fill.light.intensity = 1300
        fill.light.color = UIColor(red: 0.9, green: 0.94, blue: 1, alpha: 1)
        fill.look(at: .zero, from: [-4, 3, -2], relativeTo: nil)
        root.addChild(fill)

        let bounce = DirectionalLight()
        bounce.light.intensity = 500
        bounce.look(at: .zero, from: [1, -2, -4], relativeTo: nil)
        root.addChild(bounce)
    }

    // MARK: Appearance

    /// Colors hazards by band (after a run) — keeping each object's own materials recognizable
    /// underneath — or shows everything in its natural color.
    func tint(bands: [UUID: HazardBand]?, selected: UUID?) {
        selectedID = selected
        for body in bodies {
            guard let entity = entities[body.id], let parts = paintedParts[body.id] else { continue }
            let band = bands?[body.id]
            let isSelected = body.id == selected
            let showsBand = band.map { $0.isHazard || isSelected } ?? false
            let bandColor = band.map { RGBColor(UIColor($0.tintColor).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))) }
            for part in parts {
                part.entity.model?.materials = [RoomModelBuilder.material(
                    part.finish, color: part.color, roughness: part.roughness,
                    tint: showsBand ? bandColor : nil, tintAmount: isSelected ? 0.7 : 0.5
                )]
            }
            if let glow = hazardGlows[body.id] {
                glow.isEnabled = showsBand
                if showsBand, let bandColor {
                    glow.model?.materials = [UnlitMaterial(color: bandColor.uiColor.withAlphaComponent(isSelected ? 0.7 : 0.45))]
                }
            }
            entity.scale = isSelected ? [1.04, 1.04, 1.04] : [1, 1, 1]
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
        updateCutaway(cameraPosition: orbit.position)
    }

    /// Fades the walls standing between the camera and the middle of the room.
    private func updateCutaway(cameraPosition: SIMD3<Float>) {
        let toCamera = SIMD2(cameraPosition.x - center.x, cameraPosition.z - center.z)
        let direction = simd_length(toCamera) > 0.01 ? simd_normalize(toCamera) : SIMD2<Float>(0, 1)
        for index in walls.indices {
            let shouldFade = cutsAwayWalls && simd_dot(walls[index].outward, direction) > 0.2
            guard shouldFade != walls[index].isFaded else { continue }
            walls[index].isFaded = shouldFade
            walls[index].entity.components.set(OpacityComponent(opacity: shouldFade ? 0.1 : 1))
        }
    }

    /// Places the camera exactly where a photo was taken, so the model lines up with it.
    func pointCamera(at pose: CameraPose) {
        camera.camera.fieldOfViewInDegrees = pose.portraitVerticalFieldOfViewDegrees
        camera.transform = Transform(matrix: pose.portraitTransform)
        updateCutaway(cameraPosition: pose.position)
    }

    /// A three-quarter view that fits the whole room across the screen's width (`aspect` = width ÷
    /// height), sitting in the upper part of the screen, clear of the panel.
    func defaultCamera(aspect: Float, aimBelow: Float = 0.3, margin: Float = 1) -> OrbitCamera {
        let halfVertical = Self.verticalFieldOfView / 2 * .pi / 180
        let halfHorizontal = atan(tan(halfVertical) * max(aspect, 0.3))
        // Wide views are limited by height instead.
        let fitsWidth = diagonalRadius * 1.12 / tan(halfHorizontal)
        let fitsHeight = diagonalRadius * 0.95 / tan(halfVertical)
        let distance = (aspect > 1 ? max(fitsWidth, fitsHeight) : fitsWidth) * margin
        return OrbitCamera(pivot: center + [0, 0.8, 0], yaw: roomYaw + .pi / 4, pitch: 0.8, distance: distance, aimBelow: aimBelow)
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

    /// Part of the way from this camera to another.
    func interpolated(to other: OrbitCamera, _ t: Float) -> OrbitCamera {
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * t }
        return OrbitCamera(
            pivot: pivot + (other.pivot - pivot) * t,
            yaw: mix(yaw, other.yaw), pitch: mix(pitch, other.pitch),
            distance: mix(distance, other.distance), aimBelow: mix(aimBelow, other.aimBelow)
        )
    }
}

/// The RealityView that shows a `QuakeStage`, with drag-to-orbit, pinch-to-zoom, and tap-to-select.
struct QuakeStageView: View {
    let stage: QuakeStage
    /// How far below the room's centre the camera aims, rad: more leaves room for a panel underneath.
    var aimBelow: Float = 0.36
    /// Extra distance beyond a snug fit, so the room clears overlaid controls.
    var margin: Float = 1.3
    /// Called once per rendered frame with the elapsed time, to drive playback.
    var onFrame: (Double) -> Void = { _ in }
    var onSelect: (UUID?) -> Void = { _ in }

    @State private var orbit: OrbitCamera?
    @State private var aspect: Float = 0.46
    @State private var hasUserMovedCamera = false
    @State private var dragStart: OrbitCamera?
    @State private var zoomStart: Float?
    @State private var frameSubscription: EventSubscription?
    @State private var cameraGlide: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RealityView { content in
            // The camera must be a top-level entity for RealityView to render through it.
            content.add(stage.camera)
            content.add(stage.root)
            let start = stage.defaultCamera(aspect: aspect, aimBelow: aimBelow, margin: margin)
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
            if !hasUserMovedCamera { orbit = stage.defaultCamera(aspect: aspect, aimBelow: aimBelow, margin: margin) }
        }
        .gesture(orbitGesture)
        .simultaneousGesture(zoomGesture)
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in onSelect(stage.bodyID(for: value.entity)) }
        )
        .onChange(of: aimBelow) { reframe() }
        .onChange(of: margin) { reframe() }
        .onDisappear {
            frameSubscription?.cancel()
            frameSubscription = nil
            cameraGlide?.cancel()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "3D view of the room"))
        .accessibilityHint(String(localized: "Drag to turn the room, pinch to zoom."))
    }

    /// Glides to the framing for the current panel, unless the user has placed the camera themselves.
    private func reframe() {
        guard !hasUserMovedCamera else { return }
        let target = stage.defaultCamera(aspect: aspect, aimBelow: aimBelow, margin: margin)
        cameraGlide?.cancel()
        guard let start = orbit, !reduceMotion else {
            orbit = target
            return
        }
        cameraGlide = Task {
            let steps = 30
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, !hasUserMovedCamera else { return }
                let t = Float(step) / Float(steps)
                let eased = t * t * (3 - 2 * t)
                orbit = start.interpolated(to: target, eased)
            }
        }
    }

    private var orbitGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard let current = orbit else { return }
                let start = dragStart ?? current
                if dragStart == nil { dragStart = start }
                hasUserMovedCamera = true
                cameraGlide?.cancel()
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

/// The model drawn from exactly where a photo was taken, so the two can be compared.
struct PosedStageView: View {
    let stage: QuakeStage
    let pose: CameraPose

    var body: some View {
        RealityView { content in
            content.add(stage.camera)
            content.add(stage.root)
            stage.pointCamera(at: pose)
        }
        .accessibilityHidden(true)
    }
}

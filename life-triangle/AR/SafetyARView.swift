//
//  SafetyARView.swift
//  life-triangle
//
//  RealityKit AR host for the AR Safety Map. Consumes a precomputed
//  `SafetyAssessmentResult` — never recomputes anything at camera frame rate
//  (spec §37) — and only shows overlays once relocalization against the
//  room's saved world map has succeeded (spec §28).
//

import ARKit
import Combine
import RealityKit
import SwiftUI

enum SafetyMapFilter: String, CaseIterable, Hashable, Sendable {
    case protection
    case hazards
    case all

    var title: String {
        switch self {
        case .protection: return String(localized: "Protection")
        case .hazards: return String(localized: "Hazards")
        case .all: return String(localized: "All")
        }
    }

    var showsProtection: Bool { self != .hazards }
    var showsHazards: Bool { self != .protection }
}

enum SelectedZoneKind: Hashable, Sendable {
    case protection
    case hazard
}

/// The zone the user tapped, on the floor plan or in AR.
struct ZoneSelection: Hashable, Identifiable, Sendable {
    let id: UUID
    let kind: SelectedZoneKind
}

struct SafetyZoneTag: Component {
    var id: UUID
    var kind: SelectedZoneKind
}

struct SafetyARView: UIViewRepresentable {
    let sessionManager: ARSessionManager
    let savedWorldMapData: Data?
    /// Numbered in the same order as the room's protection list, so "1" means the same spot everywhere.
    var protectionZones: [ProtectionZoneResult]
    var hazardZones: [HazardZoneResult]
    var filter: SafetyMapFilter
    @Binding var selection: ZoneSelection?

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        sessionManager.start(in: arView, savedWorldMapData: savedWorldMapData)
        context.coordinator.setup(arView: arView)
        ARCoachingOverlayView.install(on: arView)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        arView.addGestureRecognizer(tap)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.selection = $selection
        context.coordinator.update(
            protectionZones: protectionZones, hazardZones: hazardZones,
            filter: filter, showOverlays: sessionManager.isAligned
        )
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(selection: $selection)
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    @MainActor
    final class Coordinator: NSObject {
        private weak var arView: ARView?
        private var protectionAnchor: AnchorEntity?
        private var hazardAnchor: AnchorEntity?
        private var protectionEntities: [UUID: Entity] = [:]
        private var hazardEntities: [UUID: Entity] = [:]
        private var updateSubscription: Cancellable?
        private var frameCounter = 0
        var selection: Binding<ZoneSelection?>

        init(selection: Binding<ZoneSelection?>) {
            self.selection = selection
        }

        func setup(arView: ARView) {
            self.arView = arView
            let protectionAnchor = AnchorEntity(world: matrix_identity_float4x4)
            let hazardAnchor = AnchorEntity(world: matrix_identity_float4x4)
            arView.scene.addAnchor(protectionAnchor)
            arView.scene.addAnchor(hazardAnchor)
            self.protectionAnchor = protectionAnchor
            self.hazardAnchor = hazardAnchor

            // Throttled: label facing/LOD updates only, never per-frame heavy work (spec §37).
            updateSubscription = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in
                self?.handleFrame()
            }
        }

        func teardown() {
            updateSubscription?.cancel()
            updateSubscription = nil
        }

        func update(protectionZones: [ProtectionZoneResult], hazardZones: [HazardZoneResult], filter: SafetyMapFilter, showOverlays: Bool) {
            guard let protectionAnchor, let hazardAnchor else { return }

            guard showOverlays else {
                clear(entities: &protectionEntities)
                clear(entities: &hazardEntities)
                return
            }

            if filter.showsProtection {
                let numbers = Dictionary(uniqueKeysWithValues: protectionZones.enumerated().map { ($1.id, $0 + 1) })
                sync(target: protectionAnchor, current: &protectionEntities, items: protectionZones, id: \.id) { zone in
                    let entity = ProtectionZoneRenderer.makeEntity(for: zone, number: numbers[zone.id])
                    entity.components.set(SafetyZoneTag(id: zone.id, kind: .protection))
                    return entity
                }
            } else {
                clear(entities: &protectionEntities)
            }

            if filter.showsHazards {
                sync(target: hazardAnchor, current: &hazardEntities, items: hazardZones, id: \.id) { zone in
                    let entity = HazardZoneRenderer.makeEntity(for: zone)
                    entity.components.set(SafetyZoneTag(id: zone.id, kind: .hazard))
                    return entity
                }
            } else {
                clear(entities: &hazardEntities)
            }
        }

        private func clear(entities: inout [UUID: Entity]) {
            guard !entities.isEmpty else { return }
            for (_, entity) in entities { entity.removeFromParent() }
            entities.removeAll()
        }

        private func sync<T>(
            target: Entity, current: inout [UUID: Entity], items: [T], id: KeyPath<T, UUID>, make: (T) -> Entity
        ) {
            let desiredIDs = Set(items.map { $0[keyPath: id] })
            for (existingID, entity) in current where !desiredIDs.contains(existingID) {
                entity.removeFromParent()
                current.removeValue(forKey: existingID)
            }
            for item in items {
                let itemID = item[keyPath: id]
                guard current[itemID] == nil else { continue }
                let entity = make(item)
                target.addChild(entity)
                current[itemID] = entity
            }
        }

        private func handleFrame() {
            frameCounter += 1
            guard frameCounter % 6 == 0 else { return }
            guard let arView, let cameraTransform = arView.session.currentFrame?.camera.transform else { return }
            let camera = Transform(matrix: cameraTransform)
            for (_, entity) in protectionEntities { updateLabels(in: entity, camera: camera) }
            for (_, entity) in hazardEntities { updateLabels(in: entity, camera: camera) }
        }

        private func updateLabels(in root: Entity, camera: Transform) {
            for child in root.children where child.name == "SafetyLabel" {
                let distance = simd_distance(child.position(relativeTo: nil), camera.translation)
                ARLabelEntity.updateFacing(child, cameraTransform: camera, distance: distance)
            }
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            let point = recognizer.location(in: arView)
            guard let hitEntity = arView.entity(at: point) else { return }
            var current: Entity? = hitEntity
            while let entity = current {
                if let tag = entity.components[SafetyZoneTag.self] {
                    selection.wrappedValue = ZoneSelection(id: tag.id, kind: tag.kind)
                    return
                }
                current = entity.parent
            }
        }
    }
}

extension ARCoachingOverlayView {
    /// Adds ARKit's standard "move your iPhone" coaching, which also guides the user through
    /// relocalizing against a saved room.
    static func install(on arView: ARView) {
        let coaching = ARCoachingOverlayView()
        coaching.session = arView.session
        coaching.goal = .tracking
        coaching.activatesAutomatically = true
        coaching.frame = arView.bounds
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.addSubview(coaching)
    }
}

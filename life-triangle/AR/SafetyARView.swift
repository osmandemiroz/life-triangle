//
//  SafetyARView.swift
//  life-triangle
//
//  RealityKit AR host for the Safety Map screen. Consumes a precomputed
//  `SafetyAssessmentResult` — never recomputes anything at camera frame rate
//  (spec §37) — and only shows overlays once relocalization has succeeded
//  (or there is nothing to relocalize against yet), per spec §28.
//

import ARKit
import Combine
import RealityKit
import SwiftUI

enum SafetyMapFilter: String, CaseIterable, Hashable, Sendable {
    case protection
    case hazards
    case all
}

enum SelectedZoneKind: Hashable, Sendable {
    case protection
    case hazard
}

struct SafetyZoneTag: Component {
    var id: UUID
    var kind: SelectedZoneKind
}

struct SafetyARView: UIViewRepresentable {
    let sessionManager: ARSessionManager
    let savedWorldMapData: Data?
    var protectionZones: [ProtectionZoneResult]
    var hazardZones: [HazardZoneResult]
    var filter: SafetyMapFilter
    @Binding var selection: (id: UUID, kind: SelectedZoneKind)?

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        sessionManager.start(in: arView, savedWorldMapData: savedWorldMapData)
        context.coordinator.setup(arView: arView)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        arView.addGestureRecognizer(tap)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        let relocalizationOK = sessionManager.relocalizationState == .succeeded || sessionManager.relocalizationState == .noSavedMap
        context.coordinator.update(protectionZones: protectionZones, hazardZones: hazardZones, filter: filter, showOverlays: relocalizationOK)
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
        private var selection: Binding<(id: UUID, kind: SelectedZoneKind)?>

        init(selection: Binding<(id: UUID, kind: SelectedZoneKind)?>) {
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
        }

        func update(protectionZones: [ProtectionZoneResult], hazardZones: [HazardZoneResult], filter: SafetyMapFilter, showOverlays: Bool) {
            guard let protectionAnchor, let hazardAnchor else { return }

            guard showOverlays else {
                clear(protectionAnchor, entities: &protectionEntities)
                clear(hazardAnchor, entities: &hazardEntities)
                return
            }

            let showProtection = filter == .protection || filter == .all
            let showHazards = filter == .hazards || filter == .all

            if showProtection {
                sync(target: protectionAnchor, current: &protectionEntities, items: protectionZones, id: \.id) { zone in
                    let entity = ProtectionZoneRenderer.makeEntity(for: zone)
                    entity.components.set(SafetyZoneTag(id: zone.id, kind: .protection))
                    return entity
                }
            } else {
                clear(protectionAnchor, entities: &protectionEntities)
            }

            if showHazards {
                sync(target: hazardAnchor, current: &hazardEntities, items: hazardZones, id: \.id) { zone in
                    let entity = HazardZoneRenderer.makeEntity(for: zone)
                    entity.components.set(SafetyZoneTag(id: zone.id, kind: .hazard))
                    return entity
                }
            } else {
                clear(hazardAnchor, entities: &hazardEntities)
            }
        }

        private func clear(_ anchor: Entity, entities: inout [UUID: Entity]) {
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
                    selection.wrappedValue = (id: tag.id, kind: tag.kind)
                    return
                }
                current = entity.parent
            }
        }
    }
}

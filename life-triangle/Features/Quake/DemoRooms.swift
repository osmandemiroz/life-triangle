//
//  DemoRooms.swift
//  life-triangle
//
//  Hand-built rooms with realistic furniture dimensions and colors, so the
//  earthquake simulator can be tried on an iPhone without LiDAR (and in the
//  Simulator). Only the scan is made up: the simulation, scoring, and fixes
//  run for real. Always labeled as a demo; never saved as one of the user's
//  rooms.
//

import Foundation

nonisolated enum DemoRoom: String, CaseIterable, Identifiable, Sendable {
    case bedroom
    case livingRoom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bedroom: return String(localized: "Demo bedroom")
        case .livingRoom: return String(localized: "Demo living room")
        }
    }

    var subtitle: String {
        switch self {
        case .bedroom: return String(localized: "A tall bookcase beside the bed, a TV on a chest of drawers, a wardrobe")
        case .livingRoom: return String(localized: "Mostly low, wide furniture — and one TV")
        }
    }

    var symbolName: String {
        switch self {
        case .bedroom: return "bed.double"
        case .livingRoom: return "sofa"
        }
    }

    var input: QuakeRoomInput {
        switch self {
        case .bedroom: return Self.bedroomInput
        case .livingRoom: return Self.livingRoomInput
        }
    }

    // MARK: Fixtures

    /// 3.6 m × 3.4 m, on the third floor of a six-storey concrete building.
    private static var bedroomInput: QuakeRoomInput {
        let surfaces = box(width: 3.6, depth: 3.4, wall: RGBColor(hex: 0xE9E4DA), floor: RGBColor(hex: 0xB89874)) + [
            DetectedSurface(id: id(20), kind: .window, confidence: .high, footprint: rect(x: 0.3, z: -1.7, w: 1.2, d: 0.12, minY: 0.9, maxY: 2.1)),
            DetectedSurface(id: id(21), kind: .door(isOpen: false), confidence: .high, footprint: rect(x: 0.9, z: 1.7, w: 0.9, d: 0.12, minY: 0, maxY: 2.1), color: RGBColor(hex: 0xF3F1EC)),
        ]
        let objects = [
            DetectedRoomObject(id: id(1), category: .bed, confidence: .high, footprint: rect(x: 0.3, z: -0.65, w: 1.6, d: 2.05, minY: 0, maxY: 0.55),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0x9C7A5B), top: RGBColor(hex: 0x8FA394), soft: RGBColor(hex: 0xF2EFE9))),
            DetectedRoomObject(id: id(2), category: .storage, confidence: .high, footprint: rect(x: -1.64, z: -0.6, w: 0.3, d: 0.8, minY: 0, maxY: 1.95),
                               shapeHints: ObjectShapeHints(storageKind: .shelf),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xF2F0EB), palette: [RGBColor(hex: 0x2E4A62), RGBColor(hex: 0xB5523B), RGBColor(hex: 0xD9B26F), RGBColor(hex: 0x51684F), RGBColor(hex: 0x2B2B2B)])),
            DetectedRoomObject(id: id(3), category: .storage, confidence: .high, footprint: rect(x: 1.45, z: -1.45, w: 0.45, d: 0.4, minY: 0, maxY: 0.55),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xB08A62))),
            DetectedRoomObject(id: id(4), category: .storage, confidence: .high, footprint: rect(x: 1.54, z: 0.85, w: 0.5, d: 1.0, minY: 0, maxY: 0.85),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xF0EEE9), top: RGBColor(hex: 0xB08A62), front: RGBColor(hex: 0xF4F2EE))),
            DetectedRoomObject(id: id(5), category: .television, confidence: .high, footprint: rect(x: 1.6, z: 0.85, w: 0.22, d: 1.0, minY: 0.85, maxY: 1.45)),
            DetectedRoomObject(id: id(6), category: .storage, confidence: .high, footprint: rect(x: -0.9, z: 1.39, w: 1.0, d: 0.6, minY: 0, maxY: 2.0),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xD9D4CB), front: RGBColor(hex: 0xE3DED5))),
        ]
        let building = BuildingProfile(floorLevel: 3, storeys: 6, structure: .reinforcedConcrete, floorFinish: .laminate, soil: .stiff, roomUse: .bedroom)
        return QuakeRoomInput(name: DemoRoom.bedroom.title, objects: objects, surfaces: surfaces, building: building)
    }

    /// 5 m × 4 m, on the ground floor of a two-storey house.
    private static var livingRoomInput: QuakeRoomInput {
        let surfaces = box(width: 5.0, depth: 4.0, wall: RGBColor(hex: 0xECE8E0), floor: RGBColor(hex: 0xA9805A)) + [
            DetectedSurface(id: id(40), kind: .window, confidence: .high, footprint: rect(x: -1.0, z: -2.0, w: 1.6, d: 0.12, minY: 0.8, maxY: 2.2)),
            DetectedSurface(id: id(41), kind: .door(isOpen: true), confidence: .high, footprint: rect(x: 2.5, z: 1.2, w: 0.9, d: 0.12, minY: 0, maxY: 2.1, yaw: .pi / 2)),
        ]
        let objects = [
            DetectedRoomObject(id: id(30), category: .sofa, confidence: .high, footprint: rect(x: -0.8, z: 1.45, w: 2.2, d: 0.95, minY: 0, maxY: 0.85),
                               shapeHints: ObjectShapeHints(sofaKind: .rectangular),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0x5F6B73), accent: RGBColor(hex: 0x3B2E25), soft: RGBColor(hex: 0x6D7A83))),
            DetectedRoomObject(id: id(31), category: .table, confidence: .high, footprint: rect(x: -0.8, z: 0.35, w: 1.1, d: 0.6, minY: 0, maxY: 0.42),
                               shapeHints: ObjectShapeHints(tableKind: .coffee),
                               appearance: ObjectAppearance(top: RGBColor(hex: 0x6B4A33), accent: RGBColor(hex: 0x4E3524))),
            DetectedRoomObject(id: id(32), category: .storage, confidence: .high, footprint: rect(x: -0.8, z: -1.75, w: 1.8, d: 0.45, minY: 0, maxY: 0.5),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xF1EFEA), top: RGBColor(hex: 0xC49A6C), front: RGBColor(hex: 0xF5F3EF))),
            DetectedRoomObject(id: id(33), category: .television, confidence: .high, footprint: rect(x: -0.8, z: -1.8, w: 1.25, d: 0.25, minY: 0.5, maxY: 1.25)),
            DetectedRoomObject(id: id(34), category: .table, confidence: .high, footprint: rect(x: 1.5, z: -0.6, w: 1.4, d: 0.85, minY: 0, maxY: 0.75),
                               shapeHints: ObjectShapeHints(tableShape: .rectangular, tableKind: .dining),
                               appearance: ObjectAppearance(top: RGBColor(hex: 0xC8A27A), accent: RGBColor(hex: 0x2B2B2B))),
            DetectedRoomObject(id: id(35), category: .chair, confidence: .high, footprint: rect(x: 1.5, z: 0.15, w: 0.45, d: 0.5, minY: 0, maxY: 0.9),
                               shapeHints: ObjectShapeHints(chairKind: .dining, chairHasArms: false, chairHasBack: true),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0xD8CDBE), top: RGBColor(hex: 0xD8CDBE), accent: RGBColor(hex: 0x2B2B2B))),
            DetectedRoomObject(id: id(36), category: .storage, confidence: .high, footprint: rect(x: 2.3, z: -1.4, w: 0.4, d: 1.0, minY: 0, maxY: 0.9),
                               appearance: ObjectAppearance(body: RGBColor(hex: 0x7A8B7E), top: RGBColor(hex: 0xC49A6C), front: RGBColor(hex: 0x82948A))),
        ]
        let building = BuildingProfile(floorLevel: 0, storeys: 2, structure: .masonry, floorFinish: .wood, soil: .stiff, roomUse: .livingRoom)
        return QuakeRoomInput(name: DemoRoom.livingRoom.title, objects: objects, surfaces: surfaces, building: building)
    }

    private static func box(width: Float, depth: Float, wall: RGBColor, floor: RGBColor) -> [DetectedSurface] {
        [
            DetectedSurface(id: id(90), kind: .floor, confidence: .high, footprint: rect(x: 0, z: 0, w: width, d: depth, minY: -0.01, maxY: 0), color: floor),
            DetectedSurface(id: id(91), kind: .wall, confidence: .high, footprint: rect(x: 0, z: -depth / 2, w: width, d: 0.12, minY: 0, maxY: 2.6), color: wall),
            DetectedSurface(id: id(92), kind: .wall, confidence: .high, footprint: rect(x: 0, z: depth / 2, w: width, d: 0.12, minY: 0, maxY: 2.6), color: wall),
            DetectedSurface(id: id(93), kind: .wall, confidence: .high, footprint: rect(x: -width / 2, z: 0, w: depth, d: 0.12, minY: 0, maxY: 2.6, yaw: .pi / 2), color: wall),
            DetectedSurface(id: id(94), kind: .wall, confidence: .high, footprint: rect(x: width / 2, z: 0, w: depth, d: 0.12, minY: 0, maxY: 2.6, yaw: .pi / 2), color: wall),
        ]
    }

    private static func rect(x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0) -> OrientedRect2D {
        OrientedRect2D(centerX: x, centerZ: z, halfWidth: w / 2, halfDepth: d / 2, yaw: yaw, minY: minY, maxY: maxY)
    }

    /// Stable identifiers, so a demo room gives the same result every time it's opened.
    private static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "DE300000-0000-0000-0000-%012d", number))!
    }
}

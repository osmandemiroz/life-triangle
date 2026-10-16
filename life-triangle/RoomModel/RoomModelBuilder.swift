//
//  RoomModelBuilder.swift
//  life-triangle
//
//  Builds the RealityKit entities for the 3D room: furniture from
//  FurnitureLayout in the colors measured from the scan, walls cut around
//  their windows and doors and painted their real color, glass in the
//  windows, and the floor with a texture taken from the floor itself.
//  Anything the camera didn't see well enough falls back to a plausible
//  color for that kind of object.
//

import ImageIO
import Metal
import RealityKit
import UIKit

@MainActor
enum RoomModelBuilder {

    /// One drawn part, with the color it was given, so it can be re-tinted later.
    struct PaintedPart {
        let entity: ModelEntity
        let finish: FurniturePart.Finish
        let color: RGBColor
        let roughness: Float
    }

    struct Furniture {
        /// Sits at the object's measured centre, turned to its measured yaw; the simulator moves this.
        let root: Entity
        let parts: [PaintedPart]
    }

    // MARK: Furniture

    static func furniture(for object: DetectedRoomObject, archetype: ObjectArchetype, arrangement: FurnitureOrientation.Arrangement) -> Furniture {
        let footprint = object.footprint
        let root = Entity()
        root.name = object.id.uuidString
        root.transform = Transform(
            rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]),
            translation: [footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ]
        )
        let model = Entity()
        model.transform.rotation = simd_quatf(angle: arrangement.facing.yaw, axis: [0, 1, 0])
        root.addChild(model)

        let size = arrangement.facing.canonicalSize(of: footprint)
        let layout = FurnitureLayout.make(archetype: archetype, category: object.category, hints: object.shapeHints, size: size, cornerSide: arrangement.cornerSide, seed: object.id.seed)
        let colors = ResolvedColors(archetype: archetype, category: object.category, appearance: object.appearance)
        let roughness = baseRoughness(for: archetype)

        var painted: [PaintedPart] = []
        // Books are many small plain boxes: merge each color into one mesh.
        var books: [Int: [FurniturePart]] = [:]
        for part in layout.parts {
            if case .book(let index) = part.finish {
                books[index % max(colors.books.count, 1), default: []].append(part)
                continue
            }
            let color = colors.color(for: part.finish)
            let partRoughness = part.finish == .soft || (part.finish == .top && archetype == .bed) ? 0.95 : roughness
            let entity = makeEntity(for: part, material: material(part.finish, color: color, roughness: partRoughness))
            model.addChild(entity)
            painted.append(PaintedPart(entity: entity, finish: part.finish, color: color, roughness: partRoughness))
        }
        for (index, parts) in books.sorted(by: { $0.key < $1.key }) {
            guard let mesh = mergedBoxes(parts) else { continue }
            let color = colors.books[index % colors.books.count]
            let entity = ModelEntity(mesh: mesh, materials: [material(.book(index), color: color, roughness: 0.75)])
            model.addChild(entity)
            painted.append(PaintedPart(entity: entity, finish: .book(index), color: color, roughness: 0.75))
        }

        // One box for taps, instead of every part.
        root.components.set(CollisionComponent(shapes: [.generateBox(size: [max(footprint.halfWidth * 2, 0.05), max(footprint.verticalExtent, 0.05), max(footprint.halfDepth * 2, 0.05)])]))
        root.components.set(InputTargetComponent())
        return Furniture(root: root, parts: painted)
    }

    private static func makeEntity(for part: FurniturePart, material: any RealityKit.Material) -> ModelEntity {
        switch part.shape {
        case .box(let radius):
            let entity = ModelEntity(mesh: .generateBox(size: part.size, cornerRadius: radius), materials: [material])
            entity.transform = Transform(rotation: simd_quatf(angle: part.yaw, axis: [0, 1, 0]), translation: part.center)
            return entity
        case .cylinder(let axis):
            let entity = ModelEntity(mesh: unitCylinder, materials: [material])
            switch axis {
            case .y:
                entity.transform = Transform(scale: part.size, rotation: simd_quatf(angle: part.yaw, axis: [0, 1, 0]), translation: part.center)
            case .z:
                // The unit cylinder runs along Y; a quarter turn about X lays it along Z.
                entity.transform = Transform(scale: [part.size.x, part.size.z, part.size.y], rotation: simd_quatf(angle: .pi / 2, axis: [1, 0, 0]), translation: part.center)
            case .x:
                entity.transform = Transform(scale: [part.size.y, part.size.x, part.size.z], rotation: simd_quatf(angle: .pi / 2, axis: [0, 0, 1]), translation: part.center)
            }
            return entity
        }
    }

    private static let unitCylinder = MeshResource.generateCylinder(height: 1, radius: 0.5)

    /// Axis-aligned boxes merged into one mesh.
    private static func mergedBoxes(_ parts: [FurniturePart]) -> MeshResource? {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        let faces: [(normal: SIMD3<Float>, u: SIMD3<Float>, v: SIMD3<Float>)] = [
            ([1, 0, 0], [0, 0, -1], [0, 1, 0]), ([-1, 0, 0], [0, 0, 1], [0, 1, 0]),
            ([0, 1, 0], [1, 0, 0], [0, 0, -1]), ([0, -1, 0], [1, 0, 0], [0, 0, 1]),
            ([0, 0, 1], [1, 0, 0], [0, 1, 0]), ([0, 0, -1], [-1, 0, 0], [0, 1, 0]),
        ]
        for part in parts {
            let half = part.size / 2
            for face in faces {
                let base = UInt32(positions.count)
                let center = part.center + face.normal * half
                let du = face.u * half
                let dv = face.v * half
                for corner in [center - du - dv, center + du - dv, center + du + dv, center - du + dv] {
                    positions.append(corner)
                    normals.append(face.normal)
                }
                indices += [base, base + 1, base + 2, base, base + 2, base + 3]
            }
        }
        var descriptor = MeshDescriptor(name: "books")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    // MARK: Materials

    static func material(_ finish: FurniturePart.Finish, color: RGBColor, roughness: Float, tint: RGBColor? = nil, tintAmount: Float = 0) -> any RealityKit.Material {
        var material = PhysicallyBasedMaterial()
        var base = color
        var metallic: Float = 0
        var roughness = roughness
        switch finish {
        case .linen: roughness = 0.95
        case .metal: metallic = 0.85; roughness = 0.35
        case .chrome: metallic = 1; roughness = 0.12
        case .darkGlass, .screen:
            roughness = 0.06
            material.clearcoat = .init(floatLiteral: 1)
        case .glass:
            roughness = 0.05
            material.blending = .transparent(opacity: .init(floatLiteral: 0.3))
        case .porcelain:
            roughness = 0.18
            material.clearcoat = .init(floatLiteral: 0.6)
        case .rubber: roughness = 0.9
        case .soot: roughness = 1
        default: break
        }
        if let tint { base = base.mixed(with: tint, amount: tintAmount) }
        material.baseColor = .init(tint: base.uiColor)
        material.roughness = .init(floatLiteral: roughness)
        material.metallic = .init(floatLiteral: metallic)
        return material
    }

    private static func baseRoughness(for archetype: ObjectArchetype) -> Float {
        switch archetype {
        case .sofa, .bed, .crib: return 0.9
        case .refrigerator, .range, .washer, .waterHeater: return 0.32
        case .television, .wallTelevision, .piano: return 0.25
        case .officeChair: return 0.7
        default: return 0.6
        }
    }

    /// The color for every finish of one object: measured where the camera saw it, otherwise a
    /// plausible default for its kind, derived from what was measured when possible.
    struct ResolvedColors {
        var body: RGBColor
        var top: RGBColor
        var front: RGBColor
        var accent: RGBColor
        var soft: RGBColor
        var books: [RGBColor]

        init(archetype: ObjectArchetype, category: RoomObjectCategory, appearance: ObjectAppearance?) {
            let fallback = Self.defaults(for: archetype, category: category)
            guard let appearance, appearance.hasColors else {
                self = fallback
                return
            }
            let base = appearance.body ?? appearance.front ?? appearance.soft ?? appearance.top ?? fallback.body
            body = base
            top = appearance.top ?? (archetype == .bed || archetype == .crib ? fallback.top : base)
            front = appearance.front ?? base
            accent = appearance.accent ?? (appearance.top ?? base).shaded(0.78)
            soft = appearance.soft ?? (archetype == .bed || archetype == .crib ? fallback.soft : base)
            books = appearance.palette.isEmpty ? fallback.books : appearance.palette
        }

        private init(body: RGBColor, top: RGBColor? = nil, front: RGBColor? = nil, accent: RGBColor? = nil, soft: RGBColor? = nil) {
            self.body = body
            self.top = top ?? body
            self.front = front ?? body
            self.accent = accent ?? body.shaded(0.72)
            self.soft = soft ?? body
            books = [RGBColor(hex: 0x8C3B32), RGBColor(hex: 0x2F4F6F), RGBColor(hex: 0xC9A66B), RGBColor(hex: 0x3F6B4E), RGBColor(hex: 0xE6E0D4)]
        }

        func color(for finish: FurniturePart.Finish) -> RGBColor {
            switch finish {
            case .body: return body
            case .top: return top
            case .front: return front
            case .accent: return accent
            case .soft: return soft
            case .book(let index): return books[index % books.count]
            case .linen: return RGBColor(hex: 0xF1EEE8)
            case .metal: return RGBColor(hex: 0x8E9196)
            case .chrome: return RGBColor(hex: 0xD3D6DA)
            case .darkGlass: return RGBColor(hex: 0x121416)
            case .screen: return RGBColor(hex: 0x0A0E14)
            case .glass: return RGBColor(hex: 0xBFD9E6)
            case .porcelain: return RGBColor(hex: 0xF4F4F2)
            case .rubber: return RGBColor(hex: 0x1C1C1E)
            case .soot: return RGBColor(hex: 0x141210)
            }
        }

        static func defaults(for archetype: ObjectArchetype, category: RoomObjectCategory) -> ResolvedColors {
            let oak = RGBColor(hex: 0xB08A62)
            switch archetype {
            case .sofa:
                return ResolvedColors(body: RGBColor(hex: 0x8E9196), accent: RGBColor(hex: 0x4A3A2E), soft: RGBColor(hex: 0x9EA1A6))
            case .officeChair:
                return ResolvedColors(body: RGBColor(hex: 0x2A2C30), top: RGBColor(hex: 0x33363B), accent: RGBColor(hex: 0x3A3C40))
            case .bed:
                return ResolvedColors(body: RGBColor(hex: 0xA58468), top: RGBColor(hex: 0xE4DED4), accent: RGBColor(hex: 0x6E5643), soft: RGBColor(hex: 0xF4F1EC))
            case .crib:
                return ResolvedColors(body: RGBColor(hex: 0xF1EEE8), top: RGBColor(hex: 0xE4DED4), soft: RGBColor(hex: 0xF4F1EC))
            case .refrigerator, .range, .washer, .waterHeater:
                return ResolvedColors(body: RGBColor(hex: 0xE6E7E9), front: RGBColor(hex: 0xEEEFF1), accent: RGBColor(hex: 0x4A4D52))
            case .television, .wallTelevision:
                return ResolvedColors(body: RGBColor(hex: 0x141518))
            case .piano:
                return ResolvedColors(body: RGBColor(hex: 0x17130F))
            case .displayCabinet:
                return ResolvedColors(body: RGBColor(hex: 0x8F6E50))
            case .unknownObject:
                return ResolvedColors(body: RGBColor(hex: 0x9EA3A8))
            case .builtIn:
                switch category {
                case .toilet, .bathtub: return ResolvedColors(body: RGBColor(hex: 0xF4F4F2), accent: RGBColor(hex: 0xEDEDEA))
                case .sink: return ResolvedColors(body: RGBColor(hex: 0xEDEBE6), top: RGBColor(hex: 0xD8D4CC))
                case .fireplace: return ResolvedColors(body: RGBColor(hex: 0xC9C1B5), top: RGBColor(hex: 0x9C8B78))
                case .dishwasher, .stove, .oven, .washerDryer: return ResolvedColors(body: RGBColor(hex: 0xE6E7E9), accent: RGBColor(hex: 0x4A4D52))
                case .stairs: return ResolvedColors(body: oak)
                default: return ResolvedColors(body: RGBColor(hex: 0xC4C6C9))
                }
            default:
                return ResolvedColors(body: oak, front: RGBColor(hex: 0xB9946C))
            }
        }
    }

    // MARK: Walls, windows, doors

    /// Fallback paint for walls the camera didn't measure.
    static let defaultWallColor = RGBColor(hex: 0xEDEAE4)
    static let defaultFloorColor = RGBColor(hex: 0xC8B49A)

    /// A wall with holes left where its windows, doors, and openings are, plus what fills them.
    /// - Parameter inward: the direction the wall faces into the room. The scan measures the
    ///   wall's surface, so the wall is drawn behind it: its face is where the room really ends,
    ///   and furniture standing against it doesn't sink into it.
    static func wall(_ wall: DetectedSurface, holes: [DetectedSurface], inward: SIMD2<Float>) -> Entity {
        let footprint = wall.footprint
        let group = Entity()
        let color = wall.color ?? defaultWallColor
        let thickness: Float = 0.1
        let length = footprint.halfWidth
        let wallMaterial = material(.body, color: color, roughness: 0.92)

        // Each hole as a span along the wall and a height range, merged where they overlap.
        var spans: [(u0: Float, u1: Float, y0: Float, y1: Float)] = []
        for hole in holes {
            let offset = SIMD2(hole.footprint.centerX - footprint.centerX, hole.footprint.centerZ - footprint.centerZ)
            let u = simd_dot(offset, footprint.axes.x)
            let u0 = max(u - hole.footprint.halfWidth, -length)
            let u1 = min(u + hole.footprint.halfWidth, length)
            guard u1 - u0 > 0.05 else { continue }
            spans.append((u0, u1, max(hole.footprint.minY, footprint.minY), min(hole.footprint.maxY, footprint.maxY)))
        }
        spans.sort { $0.u0 < $1.u0 }
        var merged: [(u0: Float, u1: Float, y0: Float, y1: Float)] = []
        for span in spans {
            if let last = merged.last, span.u0 < last.u1 {
                merged[merged.count - 1] = (last.u0, max(last.u1, span.u1), min(last.y0, span.y0), max(last.y1, span.y1))
            } else {
                merged.append(span)
            }
        }

        func piece(_ u0: Float, _ u1: Float, _ y0: Float, _ y1: Float) {
            guard u1 - u0 > 0.01, y1 - y0 > 0.01 else { return }
            let entity = ModelEntity(mesh: .generateBox(size: [u1 - u0, y1 - y0, thickness]), materials: [wallMaterial])
            let center = SIMD2(footprint.centerX, footprint.centerZ) + footprint.axes.x * ((u0 + u1) / 2)
            entity.transform = Transform(rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]), translation: [center.x, (y0 + y1) / 2, center.y])
            group.addChild(entity)
        }

        var cursor = -length
        for span in merged {
            piece(cursor, span.u0, footprint.minY, footprint.maxY)
            piece(span.u0, span.u1, footprint.minY, span.y0)
            piece(span.u0, span.u1, span.y1, footprint.maxY)
            cursor = span.u1
        }
        piece(cursor, length, footprint.minY, footprint.maxY)

        for hole in holes {
            switch hole.kind {
            case .window: group.addChild(window(hole))
            case .door(let isOpen): if !isOpen { group.addChild(door(hole)) }
            default: break
            }
        }
        let behind = -inward * (thickness / 2)
        group.position = [behind.x, 0, behind.y]
        return group
    }

    /// Windows, doors, and openings that sit in this wall.
    static func holes(in wall: DetectedSurface, among surfaces: [DetectedSurface]) -> [DetectedSurface] {
        surfaces.filter { surface in
            switch surface.kind {
            case .window, .door, .opening: break
            default: return false
            }
            let f = surface.footprint
            let w = wall.footprint
            guard abs(simd_dot(f.axes.x, w.axes.x)) > 0.9 else { return false }
            let offset = SIMD2(f.centerX - w.centerX, f.centerZ - w.centerZ)
            return abs(simd_dot(offset, w.axes.z)) < 0.25 && abs(simd_dot(offset, w.axes.x)) < w.halfWidth + 0.1
        }
    }

    static func window(_ window: DetectedSurface) -> Entity {
        let f = window.footprint
        let group = Entity()
        group.transform = Transform(rotation: simd_quatf(angle: f.yaw, axis: [0, 1, 0]), translation: [f.centerX, (f.minY + f.maxY) / 2, f.centerZ])
        let width = max(f.halfWidth * 2, 0.1)
        let height = max(f.verticalExtent, 0.1)
        let frameMaterial = material(.body, color: RGBColor(hex: 0xF5F4F0), roughness: 0.5)
        let glass = ModelEntity(mesh: .generateBox(size: [width, height, 0.015]), materials: [material(.glass, color: RGBColor(hex: 0xBFD9E6), roughness: 0.05)])
        group.addChild(glass)
        let bar: Float = 0.05
        for (size, position) in [
            (SIMD3(width, bar, 0.12), SIMD3<Float>(0, height / 2 - bar / 2, 0)),
            (SIMD3(width, bar, 0.12), SIMD3<Float>(0, -height / 2 + bar / 2, 0)),
            (SIMD3(bar, height, 0.12), SIMD3<Float>(-width / 2 + bar / 2, 0, 0)),
            (SIMD3(bar, height, 0.12), SIMD3<Float>(width / 2 - bar / 2, 0, 0)),
            (SIMD3(bar * 0.6, height, 0.06), SIMD3<Float>(0, 0, 0)),
        ] {
            let entity = ModelEntity(mesh: .generateBox(size: size), materials: [frameMaterial])
            entity.position = position
            group.addChild(entity)
        }
        return group
    }

    static func door(_ door: DetectedSurface) -> Entity {
        let f = door.footprint
        let group = Entity()
        group.transform = Transform(rotation: simd_quatf(angle: f.yaw, axis: [0, 1, 0]), translation: [f.centerX, (f.minY + f.maxY) / 2, f.centerZ])
        let width = max(f.halfWidth * 2, 0.3)
        let height = max(f.verticalExtent, 0.5)
        let leaf = ModelEntity(mesh: .generateBox(size: [width - 0.02, height - 0.01, 0.045], cornerRadius: 0.004), materials: [material(.front, color: door.color ?? RGBColor(hex: 0xEDEAE4), roughness: 0.55)])
        group.addChild(leaf)
        let casing = material(.body, color: RGBColor(hex: 0xF5F4F0), roughness: 0.5)
        for (size, position) in [
            (SIMD3(width + 0.1, 0.05, 0.13), SIMD3<Float>(0, height / 2 + 0.025 - 0.05, 0)),
            (SIMD3(0.05, height, 0.13), SIMD3<Float>(-width / 2 - 0.025 + 0.05, 0, 0)),
            (SIMD3(0.05, height, 0.13), SIMD3<Float>(width / 2 + 0.025 - 0.05, 0, 0)),
        ] {
            let entity = ModelEntity(mesh: .generateBox(size: size), materials: [casing])
            entity.position = position
            group.addChild(entity)
        }
        for side in [-1, 1] as [Float] {
            let handle = ModelEntity(mesh: .generateBox(size: [0.12, 0.02, 0.02], cornerRadius: 0.008), materials: [material(.chrome, color: RGBColor(hex: 0xD3D6DA), roughness: 0.12)])
            handle.position = [width / 2 - 0.14, -height / 2 + 1.0, side * 0.035]
            group.addChild(handle)
        }
        return group
    }

    // MARK: Floor

    /// The floor, textured from the scan when a floor patch could be read, plus a base slab so the
    /// room reads as a model.
    static func floor(_ footprint: OrientedRect2D, color: RGBColor?, texture: Data?, tileSize: Float) -> Entity {
        let group = Entity()
        group.transform = Transform(rotation: simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]), translation: [footprint.centerX, footprint.maxY, footprint.centerZ])
        let width = max(footprint.halfWidth * 2, 0.5)
        let depth = max(footprint.halfDepth * 2, 0.5)
        let floorColor = color ?? defaultFloorColor

        var surface = PhysicallyBasedMaterial()
        surface.roughness = .init(floatLiteral: 0.7)
        if let texture, let resource = floorTextureResource(texture) {
            let descriptor = MTLSamplerDescriptor()
            descriptor.sAddressMode = .mirrorRepeat
            descriptor.tAddressMode = .mirrorRepeat
            descriptor.minFilter = .linear
            descriptor.magFilter = .linear
            descriptor.mipFilter = .linear
            surface.baseColor = .init(tint: .white, texture: .init(MaterialParameters.Texture(resource, sampler: .init(descriptor))))
            surface.textureCoordinateTransform = .init(scale: [width / max(tileSize, 0.2), depth / max(tileSize, 0.2)])
        } else {
            surface.baseColor = .init(tint: floorColor.uiColor)
        }
        let top = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [surface])
        top.position = [0, 0.002, 0]
        group.addChild(top)

        let slab = ModelEntity(mesh: .generateBox(size: [width + 0.1, 0.12, depth + 0.1], cornerRadius: 0.02), materials: [material(.body, color: floorColor.shaded(0.62), roughness: 0.9)])
        slab.position = [0, -0.06, 0]
        group.addChild(slab)
        return group
    }

    private static func floorTextureResource(_ data: Data) -> TextureResource? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return try? TextureResource(image: image, options: .init(semantic: .color))
    }
}

extension RGBColor {
    var uiColor: UIColor { UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1) }
}

extension RGBColor {
    /// The color's sRGB components (extended-range values are clamped).
    init(_ color: UIColor) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        self.init(Float(red), Float(green), Float(blue))
    }
}

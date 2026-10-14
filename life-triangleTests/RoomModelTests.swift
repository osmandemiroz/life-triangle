//
//  RoomModelTests.swift
//  life-triangleTests
//
//  The realistic room model: furniture parts stay inside what was measured,
//  pieces face the way a person would place them, colors are read from the
//  pixels that really show a surface, and the photo-vs-model comparison
//  lines up with the camera that took the photo.
//

import CoreVideo
import Foundation
import simd
import SwiftData
import Testing
@testable import life_triangle

struct FurnitureLayoutTests {

    private static let sizes: [SIMD3<Float>] = [[0.4, 0.45, 0.4], [1.8, 0.85, 0.9], [0.9, 1.9, 0.35], [1.6, 0.55, 2.05], [0.6, 2.0, 0.6]]
    private static let hints: [ObjectShapeHints?] = [
        nil,
        ObjectShapeHints(tableShape: .round),
        ObjectShapeHints(tableShape: .lShaped),
        ObjectShapeHints(chairKind: .swivel, chairHasArms: true),
        ObjectShapeHints(chairKind: .stool, chairHasBack: false),
        ObjectShapeHints(sofaKind: .lShaped),
        ObjectShapeHints(sofaKind: .lShapedExtension),
        ObjectShapeHints(storageKind: .shelf),
    ]

    @Test(arguments: ObjectArchetype.allCases)
    func everyPartStaysInsideTheMeasuredBox(archetype: ObjectArchetype) {
        let categories: [RoomObjectCategory] = archetype == .builtIn
            ? [.sink, .toilet, .bathtub, .dishwasher, .fireplace, .stairs, .oven, .washerDryer, .other]
            : [.other]
        for size in Self.sizes {
            for category in categories {
                for hints in Self.hints {
                    for cornerSide: Float in [-1, 1] {
                        let layout = FurnitureLayout.make(archetype: archetype, category: category, hints: hints, size: size, cornerSide: cornerSide, seed: 7)
                        #expect(!layout.parts.isEmpty, "\(archetype) \(category) \(size) has no parts")
                        // Rotated parts (a swivel chair's spokes) aren't axis-aligned; everything else must fit.
                        for part in layout.parts where part.yaw == 0 {
                            #expect(all(part.minCorner .>= -size / 2 - 0.001), "\(archetype) part \(part.finish) pokes out below/behind")
                            #expect(all(part.maxCorner .<= size / 2 + 0.001), "\(archetype) part \(part.finish) pokes out above/in front")
                        }
                    }
                }
            }
        }
    }

    @Test func aBookcaseHasBooksAndTheirColorsAreSampled() {
        let layout = FurnitureLayout.make(archetype: .bookcase, category: .storage, hints: nil, size: [0.9, 1.9, 0.35], seed: 3)
        #expect(layout.parts.contains { if case .book = $0.finish { return true } else { return false } })
        #expect(layout.samplePoints().contains { $0.role == .books })
    }

    @Test func aRoundTableIsACylinderOnAPedestal() {
        let layout = FurnitureLayout.make(archetype: .diningTable, category: .table, hints: ObjectShapeHints(tableShape: .round), size: [1.0, 0.75, 1.0])
        let cylinders = layout.parts.filter { if case .cylinder = $0.shape { return true } else { return false } }
        #expect(cylinders.count >= 2)
        #expect(layout.parts.contains { $0.finish == .top })
    }

    @Test func samplePointsSkipFacesPressedAgainstOtherParts() {
        // A sofa's seat cushions sit on its base: the base's top face is hidden and mustn't be sampled.
        let layout = FurnitureLayout.make(archetype: .sofa, category: .sofa, hints: nil, size: [2.0, 0.85, 0.95])
        let base = layout.parts.first { $0.finish == .body && $0.size.x > 1.9 }!
        let baseTop = base.maxCorner.y
        let hiddenSamples = layout.samplePoints().filter { $0.role == .body && $0.normal.y > 0.5 && abs($0.point.y - baseTop) < 0.001 && abs($0.point.x) < 0.5 }
        #expect(hiddenSamples.isEmpty)
    }

    @Test func layoutsAreDeterministic() {
        let a = FurnitureLayout.make(archetype: .bookcase, category: .storage, hints: nil, size: [0.9, 1.9, 0.35], seed: 11)
        let b = FurnitureLayout.make(archetype: .bookcase, category: .storage, hints: nil, size: [0.9, 1.9, 0.35], seed: 11)
        #expect(a.parts == b.parts)
    }
}

struct FurnitureOrientationTests {

    /// A 5 m × 4 m room: walls at z = ±2 and x = ±2.5.
    private let walls: [OrientedRect2D] = [
        Fixtures.rect(x: 0, z: -2, w: 5, d: 0.12, maxY: 2.5),
        Fixtures.rect(x: 0, z: 2, w: 5, d: 0.12, maxY: 2.5),
        Fixtures.rect(x: -2.5, z: 0, w: 4, d: 0.12, maxY: 2.5, yaw: .pi / 2),
        Fixtures.rect(x: 2.5, z: 0, w: 4, d: 0.12, maxY: 2.5, yaw: .pi / 2),
    ]

    private func facing(_ object: DetectedRoomObject, _ archetype: ObjectArchetype, others: [DetectedRoomObject] = []) -> SIMD2<Float> {
        let f = FurnitureOrientation.facing(for: object, archetype: archetype, walls: walls, objects: others + [object], roomCenter: .zero)
        return f.direction(in: object.footprint)
    }

    @Test func aWardrobeAgainstAWallFacesIntoTheRoom() {
        let wardrobe = DetectedRoomObject(category: .storage, confidence: .high, footprint: Fixtures.rect(x: 0.5, z: -1.65, w: 1.2, d: 0.6, maxY: 2.0))
        let direction = facing(wardrobe, .wardrobe)
        #expect(simd_distance(direction, [0, 1]) < 0.01)
    }

    @Test func aWardrobeOnTheSideWallFacesIntoTheRoom() {
        // Rotated a quarter turn and pushed against the x = 2.5 wall.
        let wardrobe = DetectedRoomObject(category: .storage, confidence: .high, footprint: Fixtures.rect(x: 2.15, z: 0.3, w: 1.2, d: 0.6, maxY: 2.0, yaw: .pi / 2))
        let direction = facing(wardrobe, .wardrobe)
        #expect(simd_distance(direction, [-1, 0]) < 0.01)
    }

    @Test func aBedsHeadboardIsAgainstTheWall() {
        let bed = DetectedRoomObject(category: .bed, confidence: .high, footprint: Fixtures.rect(x: 0, z: -0.95, w: 1.6, d: 2.05, maxY: 0.55))
        let direction = facing(bed, .bed)
        // The foot of the bed points away from the wall at z = −2.
        #expect(simd_distance(direction, [0, 1]) < 0.01)
    }

    @Test func aChairFacesItsTable() {
        let table = Fixtures.table(x: 0, z: 0, w: 1.4, d: 0.8)
        let chair = DetectedRoomObject(category: .chair, confidence: .high, footprint: Fixtures.rect(x: 0, z: 0.75, w: 0.45, d: 0.5, maxY: 0.9))
        let direction = facing(chair, .chair, others: [table])
        #expect(simd_distance(direction, [0, -1]) < 0.01)
    }

    @Test func anLShapedSofasCornerIsOnTheSideNearTheWall() {
        let sofa = DetectedRoomObject(category: .sofa, confidence: .high, footprint: Fixtures.rect(x: -1.3, z: -1.45, w: 2.3, d: 1.0, maxY: 0.85))
        let arrangement = FurnitureOrientation.arrangements(
            objects: [sofa],
            surfaces: walls.map { DetectedSurface(kind: .wall, confidence: .high, footprint: $0) },
            archetypes: [sofa.id: .sofa]
        )[sofa.id]!
        #expect(arrangement.facing == .positiveZ)
        // Facing +Z, the model's −X end is at the x = −2.5 wall.
        #expect(arrangement.cornerSide == -1)
    }

    @Test func turningAModelSwapsItsWidthAndDepth() {
        let footprint = Fixtures.rect(w: 0.4, d: 1.2, maxY: 1.0)
        #expect(ObjectFacing.positiveZ.canonicalSize(of: footprint) == SIMD3(0.4, 1.0, 1.2))
        #expect(ObjectFacing.positiveX.canonicalSize(of: footprint) == SIMD3(1.2, 1.0, 0.4))
    }

    @Test func modelPlacementMatchesTheFacingDirection() {
        let footprint = Fixtures.rect(w: 1, d: 1, yaw: 0.6)
        for facing in ObjectFacing.allCases {
            let placement = ModelPlacement(footprint: footprint, facing: facing)
            let front = placement.rotate([0, 0, 1])
            #expect(simd_distance(SIMD2(front.x, front.z), facing.direction(in: footprint)) < 0.0001)
        }
    }
}

struct RoomAppearanceAnalyzerTests {

    // MARK: Colors

    @Test func labRoundTrips() {
        for color in [RGBColor(0.2, 0.5, 0.7), RGBColor(0.9, 0.85, 0.8), RGBColor(0.05, 0.04, 0.03), RGBColor(1, 0, 0)] {
            let back = RGBColor(lab: color.lab)
            #expect(simd_distance(back.simd, color.simd) < 0.005)
        }
    }

    @Test func theDominantColorWinsOverHighlightsAndClutter() {
        let oak = RGBColor(0.69, 0.53, 0.38)
        var samples = (0..<30).map { index in ColorSample(color: oak.shaded(0.95 + Float(index % 5) * 0.02), weight: 1) }
        samples += (0..<8).map { _ in ColorSample(color: RGBColor(0.15, 0.25, 0.75), weight: 1) }
        samples += (0..<4).map { _ in ColorSample(color: RGBColor(1, 1, 1), weight: 1) }
        let result = RoomAppearanceAnalyzer.dominantColor(samples)
        #expect(result.map { $0.distance(to: oak) } ?? .infinity < 4)
    }

    @Test func tooFewSamplesGiveNoColor() {
        #expect(RoomAppearanceAnalyzer.dominantColor([ColorSample(color: RGBColor(1, 0, 0), weight: 1)]) == nil)
    }

    @Test func aPaletteKeepsDistinctBookColors() {
        let colors = [RGBColor(0.6, 0.15, 0.12), RGBColor(0.15, 0.25, 0.5), RGBColor(0.85, 0.7, 0.4)]
        let samples = colors.flatMap { color in (0..<10).map { _ in ColorSample(color: color, weight: 1) } }
        let palette = RoomAppearanceAnalyzer.palette(samples, maximumColors: 5)
        #expect(palette.count == 3)
        for color in colors {
            #expect(palette.contains { $0.distance(to: color) < 3 })
        }
    }

    // MARK: Projection

    private static let pose = CameraPose(
        transform: matrix_identity_float4x4,
        intrinsics: simd_float3x3(SIMD3(1500, 0, 0), SIMD3(0, 1500, 0), SIMD3(960, 720, 1)),
        imageWidth: 1920, imageHeight: 1440
    )

    @Test func projectionFollowsARKitsCameraConventions() throws {
        let center = try #require(Self.pose.project([0, 0, -2]))
        #expect(simd_distance(center.pixel, [960, 720]) < 0.001)
        #expect(abs(center.depth - 2) < 0.0001)
        // Right of the camera is further right in the image; up is further up (smaller v).
        #expect(try #require(Self.pose.project([0.5, 0, -2])).pixel.x > 960)
        #expect(try #require(Self.pose.project([0, 0.5, -2])).pixel.y < 720)
        #expect(Self.pose.project([0, 0, 1]) == nil)
    }

    /// The model is drawn through a camera rolled a quarter turn with the photo's field of view; any
    /// world point must land at the same place in the portrait photo and in that drawing.
    @Test func thePortraitCameraLinesUpWithThePhoto() {
        var transform = simd_float4x4(simd_quatf(angle: 0.7, axis: simd_normalize(SIMD3(0.2, 1, 0.1))))
        transform.columns.3 = [0.4, 1.3, 1.1, 1]
        let pose = CameraPose(transform: transform, intrinsics: simd_float3x3(SIMD3(1450, 0, 0), SIMD3(0, 1450, 0), SIMD3(960, 720, 1)), imageWidth: 1920, imageHeight: 1440)
        let verticalHalfAngle = pose.portraitVerticalFieldOfViewDegrees / 2 * .pi / 180
        let aspect = pose.portraitAspectRatio
        let view = pose.portraitTransform.inverse

        for world: SIMD3<Float> in [[0.4, 1.3, -1], [1.0, 0.5, -0.5], [-0.3, 1.8, -0.8], [0.6, 1.0, 0.0]] {
            guard let projection = pose.project(world) else { continue }
            // Where it is in the portrait photo (the sensor image turned 90° clockwise), 0…1.
            let photo = SIMD2((pose.imageHeight - projection.pixel.y) / pose.imageHeight, projection.pixel.x / pose.imageWidth)
            // Where a perspective camera with the portrait transform draws it, 0…1 from the top left.
            let local = view * SIMD4(world, 1)
            let depth = -local.z
            let ndcX = local.x / depth / (tan(verticalHalfAngle) * aspect)
            let ndcY = local.y / depth / tan(verticalHalfAngle)
            let drawn = SIMD2((ndcX + 1) / 2, (1 - ndcY) / 2)
            #expect(simd_distance(photo, drawn) < 0.001)
        }
    }

    // MARK: Sampling

    private func solidFrame(_ color: SIMD3<UInt8>, depth: Float? = nil) -> ScanKeyframe {
        let width = 320, height = 240
        var rgb = [UInt8](repeating: 0, count: width * height * 3)
        for index in 0..<(width * height) {
            rgb[index * 3] = color.x
            rgb[index * 3 + 1] = color.y
            rgb[index * 3 + 2] = color.z
        }
        let depthValues = depth.map { [Float](repeating: $0, count: 128 * 96) } ?? []
        return ScanKeyframe(pose: Self.pose, width: width, height: height, rgb: rgb, depthWidth: depth == nil ? 0 : 128, depthHeight: depth == nil ? 0 : 96, depth: depthValues, photoJPEG: nil)
    }

    @Test func aVisiblePointTakesThePixelsColor() throws {
        let frame = solidFrame([204, 51, 26])
        let samples = RoomAppearanceAnalyzer.sampleColors(at: [0, 0, -2], normal: [0, 0, 1], in: [frame], occluders: Occluders(objects: [], surfaces: []), excluding: nil)
        let sample = try #require(samples.first)
        #expect(simd_distance(sample.color.simd, [0.8, 0.2, 0.1]) < 0.01)
    }

    @Test func aFaceTurnedAwayIsNotSampled() {
        let frame = solidFrame([204, 51, 26])
        let samples = RoomAppearanceAnalyzer.sampleColors(at: [0, 0, -2], normal: [0, 0, -1], in: [frame], occluders: Occluders(objects: [], surfaces: []), excluding: nil)
        #expect(samples.isEmpty)
    }

    @Test func anotherObjectInTheWayHidesThePoint() {
        let frame = solidFrame([204, 51, 26])
        let blocker = DetectedRoomObject(category: .storage, confidence: .high, footprint: Fixtures.rect(x: 0, z: -1, w: 0.6, d: 0.6, minY: -0.5, maxY: 0.5))
        let samples = RoomAppearanceAnalyzer.sampleColors(at: [0, 0, -2], normal: [0, 0, 1], in: [frame], occluders: Occluders(objects: [blocker], surfaces: []), excluding: nil)
        #expect(samples.isEmpty)
    }

    @Test func depthDecidesWhenTheFrameHasIt() {
        let point: SIMD3<Float> = [0, 0, -2]
        let occluders = Occluders(objects: [], surfaces: [])
        // The sensor saw a surface right there…
        #expect(!RoomAppearanceAnalyzer.sampleColors(at: point, normal: [0, 0, 1], in: [solidFrame([10, 10, 10], depth: 2.02)], occluders: occluders, excluding: nil).isEmpty)
        // …something nearer, in the way…
        #expect(RoomAppearanceAnalyzer.sampleColors(at: point, normal: [0, 0, 1], in: [solidFrame([10, 10, 10], depth: 1.2)], occluders: occluders, excluding: nil).isEmpty)
        // …or only the wall far behind, so the model's part isn't really there (between chair legs).
        #expect(RoomAppearanceAnalyzer.sampleColors(at: point, normal: [0, 0, 1], in: [solidFrame([10, 10, 10], depth: 3.5)], occluders: occluders, excluding: nil).isEmpty)
    }

    // MARK: Floor texture

    @Test func evenOutLightingFlattensAGradient() {
        let n = 32
        let pixels = (0..<(n * n)).map { index -> SIMD3<Float> in
            let x = Float(index % n) / Float(n)
            return SIMD3(repeating: 0.3 + 0.5 * x)
        }
        func spread(_ values: [SIMD3<Float>]) -> Float {
            let l = values.map(\.x)
            return (l.max() ?? 0) - (l.min() ?? 0)
        }
        let flattened = RoomAppearanceAnalyzer.evenOutLighting(pixels, size: n)
        #expect(spread(flattened) < spread(pixels) * 0.6)
        #expect(RoomAppearanceAnalyzer.encodePNG(flattened, size: n) != nil)
    }
}

struct FrameConversionTests {

    /// A full-range YCbCr buffer with the top half one color and the bottom half another.
    private func makeBuffer(width: Int, height: Int, top: (y: UInt8, cb: UInt8, cr: UInt8), bottom: (y: UInt8, cb: UInt8, cr: UInt8)) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, nil, &buffer)
        let pixelBuffer = try #require(status == kCVReturnSuccess ? buffer : nil)
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        let luma = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)!.assumingMemoryBound(to: UInt8.self)
        let lumaStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        for row in 0..<height {
            for column in 0..<width { luma[row * lumaStride + column] = row < height / 2 ? top.y : bottom.y }
        }
        let chroma = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1)!.assumingMemoryBound(to: UInt8.self)
        let chromaStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)
        for row in 0..<(height / 2) {
            for column in 0..<(width / 2) {
                let value = row < height / 4 ? top : bottom
                chroma[row * chromaStride + column * 2] = value.cb
                chroma[row * chromaStride + column * 2 + 1] = value.cr
            }
        }
        return pixelBuffer
    }

    @Test func convertsBT601FullRangeWithRowZeroAtTheTop() throws {
        // Approximately pure red on top, mid gray below.
        let buffer = try makeBuffer(width: 64, height: 48, top: (81, 90, 240), bottom: (128, 128, 128))
        let rgb = try #require(FrameConversion.downsampledRGB(buffer, width: 8, height: 6))
        func pixel(_ x: Int, _ y: Int) -> SIMD3<Int> {
            let index = (y * 8 + x) * 3
            return SIMD3(Int(rgb[index]), Int(rgb[index + 1]), Int(rgb[index + 2]))
        }
        let top = pixel(3, 0)
        #expect(top.x > 220 && top.y < 40 && top.z < 40)
        let bottom = pixel(3, 5)
        #expect(abs(bottom.x - 128) < 3 && abs(bottom.y - 128) < 3 && abs(bottom.z - 128) < 3)
    }
}

@MainActor
struct RoomAppearancePersistenceTests {

    @Test func appearanceAndShapeHintsSurviveSaving() throws {
        let schema = Schema([
            ScannedSpace.self, StoredSurface.self, StoredObject.self, UserVerification.self,
            ProtectionZone.self, HazardZone.self, ManualHazard.self, ManualProtectionPoint.self, PreparednessItem.self, FixItTask.self,
        ])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let appearance = ObjectAppearance(body: RGBColor(0.3, 0.4, 0.5), top: RGBColor(0.7, 0.6, 0.5), palette: [RGBColor(1, 0, 0)], sampleCount: 120)
        let hints = ObjectShapeHints(tableShape: .round, tableKind: .dining)
        let table = DetectedRoomObject(category: .table, confidence: .high, footprint: Fixtures.rect(), shapeHints: hints, appearance: appearance)
        let wall = DetectedSurface(kind: .wall, confidence: .high, footprint: Fixtures.rect(w: 4, d: 0.12, maxY: 2.5), color: RGBColor(0.9, 0.88, 0.84))

        let space = RoomPersistenceService.insertScannedSpace(name: "Test", surfaces: [wall], objects: [table], isLidarScan: true, worldMapData: nil, context: container.mainContext)
        try container.mainContext.save()

        let input = space.quakeInput()
        #expect(input.objects.first?.appearance == appearance)
        #expect(input.objects.first?.shapeHints == hints)
        #expect(input.surfaces.first?.color == RGBColor(0.9, 0.88, 0.84))
    }
}

struct ShapeHintClassificationTests {

    @Test func roomPlansShapeHintsRefineTheArchetype() {
        let chair = Fixtures.rect(w: 0.6, d: 0.6, maxY: 1.0)
        #expect(ArchetypeClassifier.classify(category: .chair, footprint: chair, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .office, hints: ObjectShapeHints(chairKind: .swivel)) == .officeChair)
        #expect(ArchetypeClassifier.classify(category: .chair, footprint: chair, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .office) == .chair)

        let lowTable = Fixtures.rect(w: 1.0, d: 0.6, maxY: 0.6)
        #expect(ArchetypeClassifier.classify(category: .table, footprint: lowTable, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .livingRoom, hints: ObjectShapeHints(tableKind: .coffee)) == .coffeeTable)
        #expect(ArchetypeClassifier.classify(category: .table, footprint: lowTable, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .livingRoom) == .diningTable)

        let wideShelf = Fixtures.rect(w: 1.2, d: 0.6, maxY: 1.9)
        #expect(ArchetypeClassifier.classify(category: .storage, footprint: wideShelf, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .livingRoom, hints: ObjectShapeHints(storageKind: .shelf)) == .bookcase)
        #expect(ArchetypeClassifier.classify(category: .storage, footprint: wideShelf, baseAboveFloor: 0, hasSupportBelow: false, roomUse: .livingRoom) == .wardrobe)
    }
}

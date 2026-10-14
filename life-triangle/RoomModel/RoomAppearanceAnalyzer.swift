//
//  RoomAppearanceAnalyzer.swift
//  life-triangle
//
//  Reads the room's real colors from the camera images recorded during the
//  scan. Every object is laid out as furniture parts (FurnitureLayout); points
//  on each part's visible faces are projected into the frames that saw them,
//  checked against the depth sensor (or, without depth, against the other
//  scanned boxes) so a pixel only counts when it shows that surface, and the
//  pixels are grouped in a perceptual color space so the dominant color wins
//  over highlights, shadows, and clutter. Walls, doors, and the floor are read
//  the same way, and a patch of floor is rectified into a seamless texture.
//  Runs entirely on device, once, when a scan finishes.
//

import CoreGraphics
import Foundation
import ImageIO
import simd
import UniformTypeIdentifiers

/// One camera frame kept from a scan, downsampled for analysis.
nonisolated struct ScanKeyframe: Sendable {
    let pose: CameraPose
    /// Analysis image, sensor orientation (landscape), RGB, 8 bits per channel, row 0 at the top.
    let width: Int
    let height: Int
    let rgb: [UInt8]
    /// Depth along the viewing axis, m, sensor orientation; NaN where unknown. Empty without LiDAR depth.
    let depthWidth: Int
    let depthHeight: Int
    let depth: [Float]
    /// A portrait JPEG of the full frame, kept for some frames as cover-photo candidates.
    var photoJPEG: Data?
    /// World-to-camera transform, inverted once here rather than for every one of the hundreds of
    /// thousands of points projected during analysis.
    let viewMatrix: simd_float4x4
    let cameraPosition: SIMD3<Float>

    init(pose: CameraPose, width: Int, height: Int, rgb: [UInt8], depthWidth: Int, depthHeight: Int, depth: [Float], photoJPEG: Data?) {
        self.pose = pose
        self.width = width
        self.height = height
        self.rgb = rgb
        self.depthWidth = depthWidth
        self.depthHeight = depthHeight
        self.depth = depth
        self.photoJPEG = photoJPEG
        viewMatrix = pose.transform.matrix.inverse
        cameraPosition = pose.position
    }

    var hasDepth: Bool { !depth.isEmpty }

    /// Same as `CameraPose.project`, using the cached view matrix.
    func project(_ world: SIMD3<Float>) -> (pixel: SIMD2<Float>, depth: Float)? {
        let local = viewMatrix * SIMD4(world, 1)
        let depth = -local.z
        guard depth > 0.05 else { return nil }
        return (SIMD2(pose.fx * local.x / depth + pose.cx, pose.fy * -local.y / depth + pose.cy), depth)
    }

    /// The average color around an analysis-image pixel, sRGB 0…1.
    func color(atX x: Float, y: Float) -> SIMD3<Float>? {
        let cx = Int(x), cy = Int(y)
        guard cx >= 1, cy >= 1, cx < width - 1, cy < height - 1 else { return nil }
        var sum = SIMD3<Float>.zero
        for dy in -1...1 {
            for dx in -1...1 {
                let index = ((cy + dy) * width + (cx + dx)) * 3
                sum += SIMD3(Float(rgb[index]), Float(rgb[index + 1]), Float(rgb[index + 2]))
            }
        }
        return sum / (9 * 255)
    }

    /// Bilinearly sampled color, for texture extraction.
    func bilinearColor(atX x: Float, y: Float) -> SIMD3<Float>? {
        guard x >= 0, y >= 0, x < Float(width - 1), y < Float(height - 1) else { return nil }
        let x0 = Int(x), y0 = Int(y)
        let fx = x - Float(x0), fy = y - Float(y0)
        func pixel(_ px: Int, _ py: Int) -> SIMD3<Float> {
            let index = (py * width + px) * 3
            return SIMD3(Float(rgb[index]), Float(rgb[index + 1]), Float(rgb[index + 2])) / 255
        }
        let top = pixel(x0, y0) * (1 - fx) + pixel(x0 + 1, y0) * fx
        let bottom = pixel(x0, y0 + 1) * (1 - fx) + pixel(x0 + 1, y0 + 1) * fx
        return top * (1 - fy) + bottom * fy
    }

    /// Measured depth at a sensor-image pixel, or nil when unknown.
    func depth(atSensorPixel pixel: SIMD2<Float>) -> Float? {
        guard hasDepth else { return nil }
        let x = Int(pixel.x / pose.imageWidth * Float(depthWidth))
        let y = Int(pixel.y / pose.imageHeight * Float(depthHeight))
        guard x >= 0, y >= 0, x < depthWidth, y < depthHeight else { return nil }
        let value = depth[y * depthWidth + x]
        return value.isFinite && value > 0 ? value : nil
    }

    /// Converts a sensor-image pixel to analysis-image coordinates.
    func analysisPoint(_ pixel: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(pixel.x * Float(width) / pose.imageWidth, pixel.y * Float(height) / pose.imageHeight)
    }
}

/// A color seen in one camera frame, with how much it should count.
nonisolated struct ColorSample: Sendable {
    var color: RGBColor
    var weight: Float
}

nonisolated enum RoomAppearanceAnalyzer {

    struct Result: Sendable {
        var objects: [UUID: ObjectAppearance] = [:]
        var surfaces: [UUID: RGBColor] = [:]
        var floorTexture: Data?
        var floorTextureTileSize: Float = 0.8
        var coverPhoto: Data?
        var coverPose: CameraPose?
    }

    /// Measures the colors of everything in a scanned room.
    @concurrent
    static func analyze(objects: [DetectedRoomObject], surfaces: [DetectedSurface], keyframes: [ScanKeyframe]) async -> Result {
        var result = Result()
        guard !keyframes.isEmpty else { return result }
        let occluders = Occluders(objects: objects, surfaces: surfaces)

        // The same archetypes and arrangement the 3D model will use, so samples land on the parts it draws.
        var input = QuakeRoomInput(name: "", objects: objects, surfaces: surfaces)
        input.building.roomUse = BuildingProfile.suggestedRoomUse(for: objects.map(\.category))
        let archetypes = Dictionary(uniqueKeysWithValues: QuakeBodyBuilder.bodies(for: input).map { ($0.id, $0.archetype) })
        let arrangements = FurnitureOrientation.arrangements(objects: objects, surfaces: surfaces, archetypes: archetypes)

        for object in objects {
            if Task.isCancelled { return result }
            let arrangement = arrangements[object.id] ?? .init(facing: .positiveZ, cornerSide: -1)
            let size = arrangement.facing.canonicalSize(of: object.footprint)
            let layout = FurnitureLayout.make(
                archetype: archetypes[object.id] ?? .unknownObject, category: object.category, hints: object.shapeHints,
                size: size, cornerSide: arrangement.cornerSide, seed: object.id.seed
            )
            let placement = ModelPlacement(footprint: object.footprint, facing: arrangement.facing)
            var byRole: [AppearanceRole: [ColorSample]] = [:]
            for sample in layout.samplePoints() {
                let world = placement.worldPoint(sample.point)
                let normal = placement.rotate(sample.normal)
                let colors = sampleColors(at: world, normal: normal, in: keyframes, occluders: occluders, excluding: object.id)
                byRole[sample.role, default: []].append(contentsOf: colors)
            }
            let total = byRole.values.reduce(0) { $0 + $1.count }
            guard total > 0 else { continue }
            result.objects[object.id] = ObjectAppearance(
                body: dominantColor(byRole[.body] ?? []),
                top: dominantColor(byRole[.top] ?? []),
                front: dominantColor(byRole[.front] ?? []),
                accent: dominantColor(byRole[.accent] ?? [], minimumSamples: 4),
                soft: dominantColor(byRole[.soft] ?? []),
                palette: palette(byRole[.books] ?? [], maximumColors: 5),
                sampleCount: total
            )
        }

        result.surfaces = surfaceColors(surfaces: surfaces, objects: objects, keyframes: keyframes, occluders: occluders)
        if let texture = floorTexture(surfaces: surfaces, objects: objects, keyframes: keyframes, occluders: occluders) {
            result.floorTexture = texture.png
            result.floorTextureTileSize = texture.tileSize
        }
        if let cover = coverPhoto(objects: objects, surfaces: surfaces, keyframes: keyframes) {
            result.coverPhoto = cover.photo
            result.coverPose = cover.pose
        }
        return result
    }

    // MARK: Sampling

    /// The colors a world point shows in every frame that sees it clearly.
    static func sampleColors(at point: SIMD3<Float>, normal: SIMD3<Float>, in keyframes: [ScanKeyframe], occluders: Occluders, excluding excludedID: UUID?) -> [ColorSample] {
        var samples: [ColorSample] = []
        for frame in keyframes {
            let cameraPosition = frame.cameraPosition
            let toCamera = cameraPosition - point
            let distance = simd_length(toCamera)
            guard distance > 0.25, distance < 6 else { continue }
            // Grazing views smear colors; only count faces turned toward the camera.
            let facing = simd_dot(normal, toCamera / distance)
            guard facing > 0.2 else { continue }
            guard let projection = frame.project(point) else { continue }
            let pixel = frame.analysisPoint(projection.pixel)
            guard let color = frame.color(atX: pixel.x, y: pixel.y) else { continue }

            if let measured = frame.depth(atSensorPixel: projection.pixel) {
                // The depth sensor must see a surface right where the point is: nearer means
                // something is in the way, farther means the model's part isn't really there.
                let tolerance = 0.07 + 0.04 * projection.depth
                guard abs(measured - projection.depth) < tolerance else { continue }
            } else if occluders.blocks(from: cameraPosition, to: point, excluding: excludedID) {
                continue
            }

            var weight = facing / (0.5 + distance)
            let luminance = RGBColor(color).luminance
            // Blown-out highlights and deep shadows say little about the real color.
            if luminance > 0.97 || luminance < 0.03 { weight *= 0.15 }
            samples.append(ColorSample(color: RGBColor(color), weight: weight))
        }
        return samples
    }

    // MARK: Grouping colors

    /// The color most of the samples agree on: the heaviest group from a weighted k-means in Lab.
    static func dominantColor(_ samples: [ColorSample], minimumSamples: Int = 6) -> RGBColor? {
        guard samples.count >= minimumSamples else { return nil }
        let clusters = kMeans(samples, k: samples.count >= 24 ? 3 : 2)
        guard let best = clusters.max(by: { $0.weight < $1.weight }) else { return nil }
        return RGBColor(lab: best.center)
    }

    /// Distinct colors among the samples, most common first.
    static func palette(_ samples: [ColorSample], maximumColors: Int) -> [RGBColor] {
        guard samples.count >= 8 else { return [] }
        let clusters = kMeans(samples, k: min(maximumColors, samples.count / 4))
        let total = clusters.reduce(0) { $0 + $1.weight }
        var colors: [RGBColor] = []
        for cluster in clusters.sorted(by: { $0.weight > $1.weight }) where cluster.weight > total * 0.06 {
            let color = RGBColor(lab: cluster.center)
            if colors.allSatisfy({ $0.distance(to: color) > 12 }) { colors.append(color) }
        }
        return colors
    }

    struct Cluster {
        var center: SIMD3<Float>
        var weight: Float
    }

    /// Weighted k-means in CIE Lab, seeded deterministically by farthest-point selection.
    static func kMeans(_ samples: [ColorSample], k: Int, iterations: Int = 10) -> [Cluster] {
        let points = samples.map { $0.color.lab }
        let weights = samples.map(\.weight)
        guard !points.isEmpty else { return [] }
        let k = max(1, min(k, points.count))

        // Start from the weighted median-ish point, then repeatedly the point farthest from all centers.
        var centers: [SIMD3<Float>] = [weightedMean(points, weights)]
        while centers.count < k {
            let next = points.indices.max { a, b in
                minimumDistance(points[a], centers) * weights[a] < minimumDistance(points[b], centers) * weights[b]
            }
            guard let next else { break }
            centers.append(points[next])
        }

        var assignment = [Int](repeating: 0, count: points.count)
        for _ in 0..<iterations {
            for index in points.indices {
                assignment[index] = centers.indices.min { simd_distance(points[index], centers[$0]) < simd_distance(points[index], centers[$1]) } ?? 0
            }
            var sums = [SIMD3<Float>](repeating: .zero, count: centers.count)
            var totals = [Float](repeating: 0, count: centers.count)
            for index in points.indices {
                sums[assignment[index]] += points[index] * weights[index]
                totals[assignment[index]] += weights[index]
            }
            for cluster in centers.indices where totals[cluster] > 0 {
                centers[cluster] = sums[cluster] / totals[cluster]
            }
        }
        var totals = [Float](repeating: 0, count: centers.count)
        for index in points.indices { totals[assignment[index]] += weights[index] }
        return centers.indices.map { Cluster(center: centers[$0], weight: totals[$0]) }
    }

    private static func weightedMean(_ points: [SIMD3<Float>], _ weights: [Float]) -> SIMD3<Float> {
        let total = max(weights.reduce(0, +), 0.0001)
        return zip(points, weights).reduce(SIMD3<Float>.zero) { $0 + $1.0 * $1.1 } / total
    }

    private static func minimumDistance(_ point: SIMD3<Float>, _ centers: [SIMD3<Float>]) -> Float {
        centers.map { simd_distance(point, $0) }.min() ?? 0
    }

    // MARK: Walls, doors, floor

    static func surfaceColors(surfaces: [DetectedSurface], objects: [DetectedRoomObject], keyframes: [ScanKeyframe], occluders: Occluders) -> [UUID: RGBColor] {
        let walls = surfaces.filter { if case .wall = $0.kind { return true } else { return false } }
        let holes = surfaces.filter {
            switch $0.kind {
            case .window, .door, .opening: return true
            default: return false
            }
        }
        let center = FurnitureOrientation.roomCenter(objects: objects, walls: walls.map(\.footprint))
        var colors: [UUID: RGBColor] = [:]
        var allWallSamples: [ColorSample] = []

        for wall in walls {
            let footprint = wall.footprint
            let normal = inwardNormal(of: footprint, roomCenter: center)
            var samples: [ColorSample] = []
            let top = min(footprint.maxY - 0.15, footprint.minY + 2.3)
            for u in stride(from: -footprint.halfWidth * 0.9, through: footprint.halfWidth * 0.9, by: 0.3) {
                for y in stride(from: footprint.minY + 0.3, through: top, by: 0.3) {
                    let onPlane = SIMD2(footprint.centerX, footprint.centerZ) + footprint.axes.x * u
                    let inHole = holes.contains { hole in
                        hole.footprint.expanded(by: 0.08).containsPoint(x: onPlane.x, z: onPlane.y) && y > hole.footprint.minY - 0.08 && y < hole.footprint.maxY + 0.08
                    }
                    if inHole { continue }
                    let surface = onPlane + normal * (footprint.halfDepth + 0.02)
                    let point = SIMD3(surface.x, y, surface.y)
                    samples += sampleColors(at: point, normal: SIMD3(normal.x, 0, normal.y), in: keyframes, occluders: occluders, excluding: nil)
                }
            }
            allWallSamples += samples
            if let color = dominantColor(samples, minimumSamples: 10) { colors[wall.id] = color }
        }
        // Walls seen too little to measure take the room's overall wall color.
        if let overall = dominantColor(allWallSamples, minimumSamples: 10) {
            for wall in walls where colors[wall.id] == nil { colors[wall.id] = overall }
        }

        for door in surfaces {
            guard case .door = door.kind else { continue }
            let footprint = door.footprint
            let normal = inwardNormal(of: footprint, roomCenter: center)
            var samples: [ColorSample] = []
            for u in stride(from: -footprint.halfWidth * 0.7, through: footprint.halfWidth * 0.7, by: 0.15) {
                for y in stride(from: footprint.minY + 0.2, through: footprint.maxY - 0.2, by: 0.2) {
                    let surface = SIMD2(footprint.centerX, footprint.centerZ) + footprint.axes.x * u + normal * (footprint.halfDepth + 0.02)
                    samples += sampleColors(at: SIMD3(surface.x, y, surface.y), normal: SIMD3(normal.x, 0, normal.y), in: keyframes, occluders: occluders, excluding: nil)
                }
            }
            if let color = dominantColor(samples) { colors[door.id] = color }
        }

        for floor in surfaces {
            guard case .floor = floor.kind else { continue }
            let samples = floorPoints(floor.footprint, objects: objects, spacing: 0.25).flatMap {
                sampleColors(at: $0, normal: [0, 1, 0], in: keyframes, occluders: occluders, excluding: nil)
            }
            if let color = dominantColor(samples, minimumSamples: 10) { colors[floor.id] = color }
        }
        return colors
    }

    /// The horizontal normal of a wall-like panel that points into the room.
    static func inwardNormal(of footprint: OrientedRect2D, roomCenter: SIMD2<Float>) -> SIMD2<Float> {
        let normal = footprint.axes.z
        let toCenter = roomCenter - SIMD2(footprint.centerX, footprint.centerZ)
        return simd_dot(normal, toCenter) >= 0 ? normal : -normal
    }

    /// Points on the floor that no furniture stands on.
    static func floorPoints(_ floor: OrientedRect2D, objects: [DetectedRoomObject], spacing: Float) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        let footprints = objects.map { $0.footprint.expanded(by: 0.08) }
        for u in stride(from: -floor.halfWidth + spacing / 2, to: floor.halfWidth, by: spacing) {
            for v in stride(from: -floor.halfDepth + spacing / 2, to: floor.halfDepth, by: spacing) {
                let p = SIMD2(floor.centerX, floor.centerZ) + floor.axes.x * u + floor.axes.z * v
                if footprints.contains(where: { $0.containsPoint(x: p.x, z: p.y) }) { continue }
                points.append(SIMD3(p.x, floor.maxY + 0.004, p.y))
            }
        }
        return points
    }

    // MARK: Floor texture

    /// The size of the texture image, pixels.
    static let textureSize = 128

    /// Rectifies an open patch of floor, seen as straight-on and close as possible, into a square
    /// texture with the room's uneven lighting evened out so it tiles without blotches.
    static func floorTexture(surfaces: [DetectedSurface], objects: [DetectedRoomObject], keyframes: [ScanKeyframe], occluders: Occluders) -> (png: Data, tileSize: Float)? {
        guard let floor = surfaces.first(where: { if case .floor = $0.kind { return true } else { return false } })?.footprint else { return nil }
        let half: Float = 0.4
        let blockers = objects.map { $0.footprint.expanded(by: 0.05) }
        var best: (score: Float, center: SIMD2<Float>, frame: ScanKeyframe)?

        for u in stride(from: -floor.halfWidth + half, through: floor.halfWidth - half, by: 0.3) {
            for v in stride(from: -floor.halfDepth + half, through: floor.halfDepth - half, by: 0.3) {
                let center = SIMD2(floor.centerX, floor.centerZ) + floor.axes.x * u + floor.axes.z * v
                let patch = OrientedRect2D(centerX: center.x, centerZ: center.y, halfWidth: half, halfDepth: half, yaw: floor.yaw, minY: floor.maxY, maxY: floor.maxY + 0.01)
                if blockers.contains(where: { SpatialIntersectionEngine.horizontalDistance($0, patch) < 0.001 }) { continue }
                for frame in keyframes {
                    guard let score = patchScore(patch, floorY: floor.maxY, in: frame, occluders: occluders) else { continue }
                    if score > (best?.score ?? 0) { best = (score, center, frame) }
                }
            }
        }
        guard let best else { return nil }

        let n = textureSize
        var pixels = [SIMD3<Float>](repeating: .zero, count: n * n)
        for j in 0..<n {
            for i in 0..<n {
                let a = (Float(i) + 0.5) / Float(n) * 2 - 1
                let b = (Float(j) + 0.5) / Float(n) * 2 - 1
                let ground = best.center + floor.axes.x * a * half + floor.axes.z * b * half
                guard let projection = best.frame.project(SIMD3(ground.x, floor.maxY, ground.y)) else { return nil }
                let p = best.frame.analysisPoint(projection.pixel)
                guard let color = best.frame.bilinearColor(atX: p.x, y: p.y) else { return nil }
                pixels[j * n + i] = color
            }
        }
        let flattened = evenOutLighting(pixels, size: n)
        guard let png = encodePNG(flattened, size: n) else { return nil }
        return (png, half * 2)
    }

    /// How well a frame shows a floor patch: bigger on screen and more straight-on is better.
    static func patchScore(_ patch: OrientedRect2D, floorY: Float, in frame: ScanKeyframe, occluders: Occluders) -> Float? {
        var projected: [SIMD2<Float>] = []
        for corner in patch.corners {
            let point = SIMD3(corner.x, floorY, corner.y)
            guard let projection = frame.project(point) else { return nil }
            let p = frame.analysisPoint(projection.pixel)
            guard p.x > 2, p.y > 2, p.x < Float(frame.width - 3), p.y < Float(frame.height - 3) else { return nil }
            if let measured = frame.depth(atSensorPixel: projection.pixel), abs(measured - projection.depth) > 0.1 + 0.04 * projection.depth { return nil }
            projected.append(p)
        }
        let center = SIMD3(patch.centerX, floorY, patch.centerZ)
        let camera = frame.cameraPosition
        if !frame.hasDepth && occluders.blocks(from: camera, to: center, excluding: nil) { return nil }
        let view = simd_normalize(camera - center)
        guard view.y > 0.45 else { return nil }
        // Shoelace area of the projected quad, in analysis pixels.
        var area: Float = 0
        for index in projected.indices {
            let a = projected[index], b = projected[(index + 1) % projected.count]
            area += a.x * b.y - b.x * a.y
        }
        return abs(area) / 2 * view.y
    }

    /// Divides out the low-frequency brightness (lamp falloff, window light) and keeps the grain.
    static func evenOutLighting(_ pixels: [SIMD3<Float>], size n: Int) -> [SIMD3<Float>] {
        let luminance = pixels.map { 0.2126 * $0.x + 0.7152 * $0.y + 0.0722 * $0.z }
        let mean = luminance.reduce(0, +) / Float(luminance.count)
        let radius = n / 6
        // Separable box blur of the luminance.
        var horizontal = [Float](repeating: 0, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                var sum: Float = 0
                var count: Float = 0
                for dx in -radius...radius {
                    let sx = min(max(x + dx, 0), n - 1)
                    sum += luminance[y * n + sx]
                    count += 1
                }
                horizontal[y * n + x] = sum / count
            }
        }
        var blurred = [Float](repeating: 0, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                var sum: Float = 0
                var count: Float = 0
                for dy in -radius...radius {
                    let sy = min(max(y + dy, 0), n - 1)
                    sum += horizontal[sy * n + x]
                    count += 1
                }
                blurred[y * n + x] = sum / count
            }
        }
        return pixels.indices.map { index in
            let gain = min(max(mean / max(blurred[index], 0.01), 0.6), 1.6)
            return simd_clamp(pixels[index] * gain, .zero, SIMD3(repeating: 1))
        }
    }

    static func encodePNG(_ pixels: [SIMD3<Float>], size n: Int) -> Data? {
        var bytes = [UInt8](repeating: 255, count: n * n * 4)
        for index in pixels.indices {
            bytes[index * 4] = UInt8((pixels[index].x * 255).rounded())
            bytes[index * 4 + 1] = UInt8((pixels[index].y * 255).rounded())
            bytes[index * 4 + 2] = UInt8((pixels[index].z * 255).rounded())
        }
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: colorSpace,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
                                  decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    // MARK: Cover photo

    /// The kept frame that shows the most of the room: the most furniture and walls in view.
    static func coverPhoto(objects: [DetectedRoomObject], surfaces: [DetectedSurface], keyframes: [ScanKeyframe]) -> (photo: Data, pose: CameraPose)? {
        let walls = surfaces.filter { if case .wall = $0.kind { return true } else { return false } }
        var best: (score: Float, frame: ScanKeyframe)?
        for frame in keyframes where frame.photoJPEG != nil {
            var score: Float = 0
            for object in objects where isVisible(object.footprint.center.simd, in: frame) {
                score += 1 + min(object.footprint.footprintAreaSquareMeters, 2) * 0.5
            }
            for wall in walls where isVisible(wall.footprint.center.simd, in: frame) {
                score += 0.4
            }
            if score > (best?.score ?? -1) { best = (score, frame) }
        }
        guard let best, let photo = best.frame.photoJPEG else { return nil }
        return (photo, best.frame.pose)
    }

    private static func isVisible(_ point: SIMD3<Float>, in frame: ScanKeyframe) -> Bool {
        guard let projection = frame.project(point), projection.depth < 7 else { return false }
        let margin: Float = 0.06
        let u = projection.pixel.x / frame.pose.imageWidth
        let v = projection.pixel.y / frame.pose.imageHeight
        return u > margin && u < 1 - margin && v > margin && v < 1 - margin
    }
}

// MARK: - Occlusion without depth

/// The scanned boxes, for deciding whether a camera could see a point when the frame has no depth.
nonisolated struct Occluders: Sendable {
    struct Box: Sendable {
        let id: UUID
        let center: SIMD3<Float>
        let halfExtents: SIMD3<Float>
        let yaw: Float
    }

    let boxes: [Box]

    init(objects: [DetectedRoomObject], surfaces: [DetectedSurface]) {
        var boxes: [Box] = objects.map { object in
            // Shrunk a little: RoomPlan boxes are loose, and a sample on the object's own face must not hide itself.
            let f = object.footprint
            return Box(id: object.id, center: f.center.simd, halfExtents: SIMD3(max(f.halfWidth - 0.03, 0.01), max(f.verticalExtent / 2 - 0.03, 0.01), max(f.halfDepth - 0.03, 0.01)), yaw: f.yaw)
        }
        for surface in surfaces {
            guard case .wall = surface.kind else { continue }
            let f = surface.footprint
            boxes.append(Box(id: surface.id, center: f.center.simd, halfExtents: SIMD3(f.halfWidth, f.verticalExtent / 2, 0.01), yaw: f.yaw))
        }
        self.boxes = boxes
    }

    /// Whether any box (other than `excluding`) lies between the camera and the point.
    func blocks(from camera: SIMD3<Float>, to point: SIMD3<Float>, excluding excludedID: UUID?) -> Bool {
        let segment = point - camera
        let length = simd_length(segment)
        guard length > 0.1 else { return false }
        let direction = segment / length
        let limit = length - 0.05
        return boxes.contains { box in
            box.id != excludedID && Self.ray(from: camera, direction: direction, hits: box, within: limit)
        }
    }

    /// Slab test against a box rotated about the vertical axis.
    static func ray(from origin: SIMD3<Float>, direction: SIMD3<Float>, hits box: Box, within limit: Float) -> Bool {
        // Into the box's frame: undo its yaw (local X maps to world (cos, 0, −sin)).
        let c = cos(box.yaw), s = sin(box.yaw)
        func local(_ v: SIMD3<Float>) -> SIMD3<Float> { SIMD3(v.x * c - v.z * s, v.y, v.x * s + v.z * c) }
        let o = local(origin - box.center)
        let d = local(direction)
        var tNear: Float = 0
        var tFar: Float = limit
        for axis in 0..<3 {
            if abs(d[axis]) < 1e-6 {
                if abs(o[axis]) > box.halfExtents[axis] { return false }
            } else {
                var t1 = (-box.halfExtents[axis] - o[axis]) / d[axis]
                var t2 = (box.halfExtents[axis] - o[axis]) / d[axis]
                if t1 > t2 { swap(&t1, &t2) }
                tNear = max(tNear, t1)
                tFar = min(tFar, t2)
                if tNear > tFar { return false }
            }
        }
        return true
    }
}

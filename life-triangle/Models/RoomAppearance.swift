//
//  RoomAppearance.swift
//  life-triangle
//
//  What the scanned room looks like, as plain values: the colors measured
//  from the camera for each object, wall, door, and the floor, and RoomPlan's
//  shape hints (a round or rectangular table, a swivel chair, an L-shaped
//  sofa…). The 3D room model uses these so it resembles the real room. None
//  of it feeds the safety analysis.
//

import Foundation
import simd

/// A color in sRGB, components 0…1.
nonisolated struct RGBColor: Codable, Hashable, Sendable {
    var r: Float
    var g: Float
    var b: Float

    init(_ r: Float, _ g: Float, _ b: Float) {
        self.r = min(max(r, 0), 1)
        self.g = min(max(g, 0), 1)
        self.b = min(max(b, 0), 1)
    }

    init(hex: UInt32) {
        self.init(Float((hex >> 16) & 0xFF) / 255, Float((hex >> 8) & 0xFF) / 255, Float(hex & 0xFF) / 255)
    }

    init(_ v: SIMD3<Float>) {
        self.init(v.x, v.y, v.z)
    }

    var simd: SIMD3<Float> { SIMD3(r, g, b) }

    /// Perceived brightness, 0…1 (Rec. 709 weights on the encoded values — enough to tell light from dark).
    var luminance: Float { 0.2126 * r + 0.7152 * g + 0.0722 * b }

    var saturation: Float {
        let high = max(r, g, b)
        let low = min(r, g, b)
        return high <= 0 ? 0 : (high - low) / high
    }

    func mixed(with other: RGBColor, amount: Float) -> RGBColor {
        let t = min(max(amount, 0), 1)
        return RGBColor(simd + (other.simd - simd) * t)
    }

    /// Multiplies brightness: below 1 darkens, above 1 lightens toward white.
    func shaded(_ factor: Float) -> RGBColor {
        if factor <= 1 { return RGBColor(simd * factor) }
        return mixed(with: RGBColor(1, 1, 1), amount: factor - 1)
    }

    // MARK: CIE Lab (D65), for perceptual distances when grouping camera samples

    var lab: SIMD3<Float> {
        func linear(_ c: Float) -> Float { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let lr = linear(r), lg = linear(g), lb = linear(b)
        let x = (0.4124 * lr + 0.3576 * lg + 0.1805 * lb) / 0.95047
        let y = 0.2126 * lr + 0.7152 * lg + 0.0722 * lb
        let z = (0.0193 * lr + 0.1192 * lg + 0.9505 * lb) / 1.08883
        func f(_ t: Float) -> Float { t > 0.008856 ? cbrt(t) : 7.787 * t + 16 / 116 }
        let fx = f(x), fy = f(y), fz = f(z)
        return SIMD3(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
    }

    init(lab: SIMD3<Float>) {
        let fy = (lab.x + 16) / 116
        let fx = fy + lab.y / 500
        let fz = fy - lab.z / 200
        func inverse(_ t: Float) -> Float { t * t * t > 0.008856 ? t * t * t : (t - 16 / 116) / 7.787 }
        let x = inverse(fx) * 0.95047
        let y = inverse(fy)
        let z = inverse(fz) * 1.08883
        let lr = 3.2406 * x - 1.5372 * y - 0.4986 * z
        let lg = -0.9689 * x + 1.8758 * y + 0.0415 * z
        let lb = 0.0557 * x - 0.2040 * y + 1.0570 * z
        func encode(_ c: Float) -> Float {
            let c = min(max(c, 0), 1)
            return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
        }
        self.init(encode(lr), encode(lg), encode(lb))
    }

    /// CIE76 color difference; about 2.3 is a just-noticeable difference.
    func distance(to other: RGBColor) -> Float { simd_distance(lab, other.lab) }
}

/// What a scanner could tell about an object's shape (RoomPlan's attributes, or the bundled
/// detector's finer label), so the rest of the app doesn't depend on either.
nonisolated struct ObjectShapeHints: Codable, Hashable, Sendable {
    enum TableShape: String, Codable, Sendable { case rectangular, round, lShaped }
    enum TableKind: String, Codable, Sendable { case dining, coffee, desk }
    enum ChairKind: String, Codable, Sendable { case dining, stool, swivel }
    enum SofaKind: String, Codable, Sendable { case rectangular, lShaped, lShapedExtension, singleSeat }
    enum StorageKind: String, Codable, Sendable { case cabinet, shelf }

    var tableShape: TableShape?
    var tableKind: TableKind?
    var chairKind: ChairKind?
    var chairHasArms: Bool?
    var chairHasBack: Bool?
    var chairHasStarBase: Bool?
    var sofaKind: SofaKind?
    var storageKind: StorageKind?

    init(tableShape: TableShape? = nil, tableKind: TableKind? = nil, chairKind: ChairKind? = nil, chairHasArms: Bool? = nil, chairHasBack: Bool? = nil, chairHasStarBase: Bool? = nil, sofaKind: SofaKind? = nil, storageKind: StorageKind? = nil) {
        self.tableShape = tableShape
        self.tableKind = tableKind
        self.chairKind = chairKind
        self.chairHasArms = chairHasArms
        self.chairHasBack = chairHasBack
        self.chairHasStarBase = chairHasStarBase
        self.sofaKind = sofaKind
        self.storageKind = storageKind
    }

    var isEmpty: Bool { self == ObjectShapeHints() }
}

/// The colors of one scanned object, measured from the camera during the scan (or authored for
/// demo rooms). Each one is nil when too little of that part was seen to measure it.
nonisolated struct ObjectAppearance: Codable, Hashable, Sendable {
    /// The main body: sides, frame, carcass.
    var body: RGBColor?
    /// The top surface: a table top, a duvet, a counter.
    var top: RGBColor?
    /// Door and drawer fronts.
    var front: RGBColor?
    /// Small parts: legs, plinths, trim.
    var accent: RGBColor?
    /// Upholstery and bedding: seat and back cushions, pillows.
    var soft: RGBColor?
    /// Further distinct colors seen on the front, such as book spines on a shelf, most common first.
    var palette: [RGBColor]
    /// How many camera samples it came from; 0 for authored colors.
    var sampleCount: Int

    init(body: RGBColor? = nil, top: RGBColor? = nil, front: RGBColor? = nil, accent: RGBColor? = nil, soft: RGBColor? = nil, palette: [RGBColor] = [], sampleCount: Int = 0) {
        self.body = body
        self.top = top
        self.front = front
        self.accent = accent
        self.soft = soft
        self.palette = palette
        self.sampleCount = sampleCount
    }

    var isMeasured: Bool { sampleCount > 0 }

    /// Whether any color is known, measured or authored.
    var hasColors: Bool { body != nil || top != nil || front != nil || accent != nil || soft != nil || !palette.isEmpty }
}

/// Where a photo was taken from, in the scan's world coordinates, so the 3D model can be drawn
/// from exactly the same viewpoint for a side-by-side comparison.
nonisolated struct CameraPose: Codable, Hashable, Sendable {
    /// Camera-to-world transform, in ARKit's convention (the camera looks down −Z, +Y is up in
    /// the sensor's landscape orientation).
    var transform: Transform3D
    /// Focal lengths and principal point, in pixels of the sensor image.
    var fx: Float
    var fy: Float
    var cx: Float
    var cy: Float
    /// Sensor image size, landscape.
    var imageWidth: Float
    var imageHeight: Float

    init(transform: simd_float4x4, intrinsics: simd_float3x3, imageWidth: Float, imageHeight: Float) {
        self.transform = Transform3D(transform)
        fx = intrinsics.columns.0.x
        fy = intrinsics.columns.1.y
        cx = intrinsics.columns.2.x
        cy = intrinsics.columns.2.y
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
    }

    var position: SIMD3<Float> {
        let m = transform.matrix
        return SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
    }

    /// Projects a world point into the sensor image. Returns pixel coordinates (origin top-left)
    /// and the depth along the viewing axis, or nil when the point is behind the camera.
    func project(_ world: SIMD3<Float>) -> (pixel: SIMD2<Float>, depth: Float)? {
        let local = transform.matrix.inverse * SIMD4(world, 1)
        let depth = -local.z
        guard depth > 0.05 else { return nil }
        // ARKit camera space has +Y up and looks down −Z; image space has +v down.
        let u = fx * local.x / depth + cx
        let v = fy * -local.y / depth + cy
        return (SIMD2(u, v), depth)
    }

    /// The camera transform for drawing the portrait photo: the sensor is landscape, and the photo
    /// is that image turned 90° clockwise, so the view rolls a quarter turn about its own axis.
    var portraitTransform: simd_float4x4 {
        let roll = simd_float4x4(simd_quatf(angle: .pi / 2, axis: [0, 0, 1]))
        return transform.matrix * roll
    }

    /// Vertical field of view of the portrait photo, which spans the sensor image's width.
    var portraitVerticalFieldOfViewDegrees: Float {
        2 * atan(imageWidth / 2 / fx) * 180 / .pi
    }

    /// Width ÷ height of the portrait photo.
    var portraitAspectRatio: Float { imageHeight / imageWidth }
}

//
//  RoomFrameRecorder.swift
//  life-triangle
//
//  Keeps a few dozen small camera frames from a RoomPlan scan, so the room's
//  real colors can be read afterwards (RoomAppearanceAnalyzer). Frames are
//  polled from the scan's own AR session, kept only when the camera has
//  moved to a new viewpoint, and immediately reduced to a small RGB image,
//  a depth grid, and the camera pose. ARFrames themselves are never held, so
//  ARKit's frame pool is never starved. Everything stays on the device and is
//  discarded once the scan is saved.
//

import ARKit
import CoreImage
import Foundation
import OSLog

@MainActor
@Observable
final class RoomFrameRecorder {
    /// How many viewpoints have been kept so far.
    private(set) var keyframeCount = 0

    @ObservationIgnored private let processor = KeyframeProcessor()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var lastKeptTransform: simd_float4x4?
    @ObservationIgnored private var isConverting = false

    func start(session: ARSession) {
        stop()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(300))
                guard let self, !Task.isCancelled else { return }
                await self.captureIfNewViewpoint(session)
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    func reset() async {
        stop()
        lastKeptTransform = nil
        keyframeCount = 0
        await processor.reset()
    }

    func keyframes() async -> [ScanKeyframe] {
        await processor.keyframes
    }

    private func captureIfNewViewpoint(_ session: ARSession) async {
        guard !isConverting, let input = Self.snapshot(of: session, after: lastKeptTransform) else { return }
        isConverting = true
        lastKeptTransform = input.transform
        keyframeCount = await processor.add(input)
        isConverting = false
    }

    /// Copies what's needed out of the current frame, or nil when tracking is poor or the camera
    /// hasn't moved enough to show anything new.
    private static func snapshot(of session: ARSession, after previous: simd_float4x4?) -> FrameInput? {
        guard let frame = session.currentFrame, case .normal = frame.camera.trackingState else { return nil }
        let transform = frame.camera.transform
        if let previous {
            let moved = simd_distance(SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z), SIMD3(previous.columns.3.x, previous.columns.3.y, previous.columns.3.z))
            let forward = SIMD3(-transform.columns.2.x, -transform.columns.2.y, -transform.columns.2.z)
            let previousForward = SIMD3(-previous.columns.2.x, -previous.columns.2.y, -previous.columns.2.z)
            let turned = acos(min(max(simd_dot(forward, previousForward), -1), 1))
            guard moved > 0.2 || turned > 12 * .pi / 180 else { return nil }
        }
        let depthData = frame.sceneDepth ?? frame.smoothedSceneDepth
        return FrameInput(
            image: frame.capturedImage,
            depth: depthData?.depthMap,
            confidence: depthData?.confidenceMap,
            pose: CameraPose(
                transform: transform, intrinsics: frame.camera.intrinsics,
                imageWidth: Float(frame.camera.imageResolution.width), imageHeight: Float(frame.camera.imageResolution.height)
            ),
            transform: transform
        )
    }
}

/// The pieces of one ARFrame needed to make a keyframe. Pixel buffers aren't marked Sendable, but
/// each is handed over once and only read afterwards.
nonisolated struct FrameInput: @unchecked Sendable {
    let image: CVPixelBuffer
    let depth: CVPixelBuffer?
    let confidence: CVPixelBuffer?
    let pose: CameraPose
    let transform: simd_float4x4
}

/// Converts frames off the main thread and holds the keyframes until the scan is analyzed.
actor KeyframeProcessor {
    static let maximumKeyframes = 60
    static let analysisWidth = 320
    static let analysisHeight = 240
    /// Every n-th keyframe also keeps a full-size portrait photo, as a cover-photo candidate.
    static let photoInterval = 2
    static let maximumPhotos = 20

    private(set) var keyframes: [ScanKeyframe] = []
    private var addedCount = 0
    private let context = CIContext(options: [.cacheIntermediates: false])

    func reset() {
        keyframes = []
        addedCount = 0
    }

    /// Adds a frame and returns how many keyframes are now kept.
    func add(_ input: FrameInput) -> Int {
        guard let rgb = FrameConversion.downsampledRGB(input.image, width: Self.analysisWidth, height: Self.analysisHeight) else { return keyframes.count }
        let depth = input.depth.map { FrameConversion.downsampledDepth($0, confidence: input.confidence) }
        var photo: Data?
        if addedCount % Self.photoInterval == 0 {
            photo = FrameConversion.portraitJPEG(input.image, context: context)
        }
        addedCount += 1
        keyframes.append(ScanKeyframe(
            pose: input.pose,
            width: Self.analysisWidth, height: Self.analysisHeight, rgb: rgb,
            depthWidth: depth?.width ?? 0, depthHeight: depth?.height ?? 0, depth: depth?.values ?? [],
            photoJPEG: photo
        ))
        // Thin evenly over the whole walk, so every part of the room keeps some views and photos.
        let photoIndices = keyframes.indices.filter { keyframes[$0].photoJPEG != nil }
        if photoIndices.count > Self.maximumPhotos {
            for (order, index) in photoIndices.enumerated() where order % 2 == 1 {
                keyframes[index].photoJPEG = nil
            }
        }
        if keyframes.count > Self.maximumKeyframes {
            keyframes = keyframes.enumerated().filter { $0.offset % 2 == 0 || $0.element.photoJPEG != nil }.map(\.element)
        }
        return keyframes.count
    }
}

nonisolated enum FrameConversion {

    /// Averages the camera's full-range YCbCr image down to a small RGB image (BT.601, as ARKit's
    /// captured images use), keeping the sensor's orientation with row 0 at the top.
    static func downsampledRGB(_ buffer: CVPixelBuffer, width outWidth: Int, height outHeight: Int) -> [UInt8]? {
        guard CVPixelBufferGetPlaneCount(buffer) >= 2 else { return nil }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let lumaBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 0),
              let chromaBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 1) else { return nil }
        let width = CVPixelBufferGetWidthOfPlane(buffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let lumaStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let chromaStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
        let chromaWidth = CVPixelBufferGetWidthOfPlane(buffer, 1)
        let chromaHeight = CVPixelBufferGetHeightOfPlane(buffer, 1)
        let luma = lumaBase.assumingMemoryBound(to: UInt8.self)
        let chroma = chromaBase.assumingMemoryBound(to: UInt8.self)

        let blockWidth = Float(width) / Float(outWidth)
        let blockHeight = Float(height) / Float(outHeight)
        var output = [UInt8](repeating: 0, count: outWidth * outHeight * 3)
        // Four luma taps and one chroma tap per output pixel.
        let taps: [(Float, Float)] = [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)]
        for oy in 0..<outHeight {
            for ox in 0..<outWidth {
                var y: Float = 0
                for (tx, ty) in taps {
                    let sx = min(Int((Float(ox) + tx) * blockWidth), width - 1)
                    let sy = min(Int((Float(oy) + ty) * blockHeight), height - 1)
                    y += Float(luma[sy * lumaStride + sx])
                }
                y /= Float(taps.count) * 255
                let cx = min(Int((Float(ox) + 0.5) * blockWidth / 2), chromaWidth - 1)
                let cy = min(Int((Float(oy) + 0.5) * blockHeight / 2), chromaHeight - 1)
                let cb = Float(chroma[cy * chromaStride + cx * 2]) / 255 - 0.5
                let cr = Float(chroma[cy * chromaStride + cx * 2 + 1]) / 255 - 0.5
                let r = y + 1.402 * cr
                let g = y - 0.3441 * cb - 0.7141 * cr
                let b = y + 1.772 * cb
                let index = (oy * outWidth + ox) * 3
                output[index] = UInt8(min(max(r, 0), 1) * 255)
                output[index + 1] = UInt8(min(max(g, 0), 1) * 255)
                output[index + 2] = UInt8(min(max(b, 0), 1) * 255)
            }
        }
        return output
    }

    /// Halves the LiDAR depth map, discarding low-confidence readings.
    static func downsampledDepth(_ buffer: CVPixelBuffer, confidence: CVPixelBuffer?) -> (values: [Float], width: Int, height: Int) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        if let confidence { CVPixelBufferLockBaseAddress(confidence, .readOnly) }
        defer { if let confidence { CVPixelBufferUnlockBaseAddress(confidence, .readOnly) } }

        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32,
              let base = CVPixelBufferGetBaseAddress(buffer) else { return ([], 0, 0) }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let confidenceBase = confidence.flatMap { CVPixelBufferGetBaseAddress($0) }?.assumingMemoryBound(to: UInt8.self)
        let confidenceStride = confidence.map { CVPixelBufferGetBytesPerRow($0) } ?? 0

        let outWidth = width / 2
        let outHeight = height / 2
        var values = [Float](repeating: .nan, count: outWidth * outHeight)
        for oy in 0..<outHeight {
            let row = (base + oy * 2 * stride).assumingMemoryBound(to: Float32.self)
            for ox in 0..<outWidth {
                if let confidenceBase, confidenceBase[oy * 2 * confidenceStride + ox * 2] < UInt8(ARConfidenceLevel.medium.rawValue) { continue }
                values[oy * outWidth + ox] = row[ox * 2]
            }
        }
        return (values, outWidth, outHeight)
    }

    /// The frame as an upright portrait JPEG, 960 px wide.
    static func portraitJPEG(_ buffer: CVPixelBuffer, context: CIContext) -> Data? {
        let image = CIImage(cvPixelBuffer: buffer).oriented(.right)
        let scale = 960 / image.extent.width
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let options = [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.78]
        return context.jpegRepresentation(of: scaled, colorSpace: colorSpace, options: options)
    }
}

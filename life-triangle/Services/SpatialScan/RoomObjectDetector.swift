//
//  RoomObjectDetector.swift
//  life-triangle
//
//  Runs the bundled object detector (SafeZoneDetector.mlpackage: D-FINE,
//  Apache-2.0, pretrained on Objects365) on one camera image and returns the
//  furniture and fixtures the app cares about, as boxes in the camera sensor's
//  own image coordinates. Entirely on device; the model ships inside the app.
//
//  Vision does the color conversion, rotation, and resize. The image is turned
//  upright first (the detector was trained on upright photos), then the boxes
//  are turned back to the sensor's landscape frame, where ARKit's intrinsics
//  and depth map live. See tools/ml/convert_detector.py for how the model is built.
//

import CoreML
import Foundation
import ImageIO
import OSLog
import Vision

/// One detection, in normalized sensor-image coordinates (landscape, origin top-left, 0…1).
nonisolated struct ImageDetection: Sendable, Hashable {
    let classID: Int
    let score: Float
    /// Left, top, right, bottom.
    let minX: Float
    let minY: Float
    let maxX: Float
    let maxY: Float

    var width: Float { maxX - minX }
    var height: Float { maxY - minY }
    var centerX: Float { (minX + maxX) / 2 }
    var centerY: Float { (minY + maxY) / 2 }

    var detectionClass: DetectionClass? { DetectionTaxonomy.classes[classID] }

    func contains(_ point: SIMD2<Float>) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    /// Intersection over union with another box.
    func iou(_ other: ImageDetection) -> Float {
        let width = max(0, min(maxX, other.maxX) - max(minX, other.minX))
        let height = max(0, min(maxY, other.maxY) - max(minY, other.minY))
        let intersection = width * height
        let union = self.width * self.height + other.width * other.height - intersection
        return union > 0 ? intersection / union : 0
    }
}

/// How the sensor image must be turned to look upright, from how the phone is held.
nonisolated enum SensorOrientation: Sendable {
    /// Landscape with the camera on the left (the sensor's native orientation).
    case up
    /// Landscape with the camera on the right.
    case down
    /// Portrait.
    case right
    /// Portrait, upside down.
    case left

    var cgOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: return .up
        case .down: return .down
        case .right: return .right
        case .left: return .left
        }
    }

    /// Picks the orientation from where world "up" points in the camera's own frame (ARKit camera
    /// space: +X along the sensor's long side, +Y up in the sensor image).
    init(upInCamera up: SIMD3<Float>) {
        if abs(up.x) > abs(up.y) {
            self = up.x < 0 ? .right : .left
        } else {
            self = up.y > 0 ? .up : .down
        }
    }

    /// Converts a normalized point in the upright image (origin top-left) to the sensor image.
    func sensorPoint(fromUpright point: SIMD2<Float>) -> SIMD2<Float> {
        switch self {
        case .up: return point
        case .down: return SIMD2(1 - point.x, 1 - point.y)
        // Upright = sensor turned 90° clockwise.
        case .right: return SIMD2(point.y, 1 - point.x)
        // Upright = sensor turned 90° counter-clockwise.
        case .left: return SIMD2(1 - point.y, point.x)
        }
    }
}

nonisolated enum RoomObjectDetectorError: Error {
    case modelMissing
}

/// Wraps the Core ML model. Not thread-safe; owned by one actor (`SpatialScanProcessor`).
nonisolated final class RoomObjectDetector {
    static let modelName = "SafeZoneDetector"
    /// Detections of the same class overlapping more than this are the same object.
    static let duplicateIoU: Float = 0.6

    private let url: URL
    private var request: VNCoreMLRequest
    private let queryCount: Int
    private let classCount: Int
    /// Compute units to fall back to if the current ones produce no output.
    private var fallbackUnits: [MLComputeUnits]

    init(bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: Self.modelName, withExtension: "mlmodelc") else {
            throw RoomObjectDetectorError.modelMissing
        }
        self.url = url
        #if targetEnvironment(simulator)
        // The Simulator's GPU path returns all zeros for this model; its CPU path is correct.
        var units: [MLComputeUnits] = [.cpuOnly]
        #else
        var units: [MLComputeUnits] = [.all, .cpuAndNeuralEngine, .cpuOnly]
        #endif
        let model = try Self.loadModel(url: url, units: units.removeFirst())
        fallbackUnits = units
        let scoresShape = model.modelDescription.outputDescriptionsByName["scores"]?.multiArrayConstraint?.shape.map(\.intValue) ?? [1, 300, 366]
        queryCount = scoresShape.count == 3 ? scoresShape[1] : 300
        classCount = scoresShape.count == 3 ? scoresShape[2] : 366
        request = try Self.makeRequest(for: model)
    }

    private static func loadModel(url: URL, units: MLComputeUnits) throws -> MLModel {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = units
        return try MLModel(contentsOf: url, configuration: configuration)
    }

    private static func makeRequest(for model: MLModel) throws -> VNCoreMLRequest {
        let request = VNCoreMLRequest(model: try VNCoreMLModel(for: model))
        // D-FINE was trained on images stretched to its square input, not letterboxed.
        request.imageCropAndScaleOption = .scaleFill
        return request
    }

    /// Detects the app's object classes in one camera image (ARKit's `capturedImage`).
    func detect(in pixelBuffer: CVPixelBuffer, orientation: SensorOrientation) throws -> [ImageDetection] {
        while true {
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation.cgOrientation)
            try handler.perform([request])
            let features = (request.results as? [VNCoreMLFeatureValueObservation]) ?? []
            guard let scores = features.first(where: { $0.featureName == "scores" })?.featureValue.multiArrayValue,
                  let boxes = features.first(where: { $0.featureName == "boxes" })?.featureValue.multiArrayValue else { return [] }
            // Every real box has a size, so an all-zero output means this compute path is broken
            // on this device: switch to the next one and run the frame again.
            if !fallbackUnits.isEmpty, Self.floats(boxes).allSatisfy({ $0 == 0 }) {
                let units = fallbackUnits.removeFirst()
                AppLog.scan.notice("The detector returned an empty output; retrying on compute units \(units.rawValue, privacy: .public).")
                request = try Self.makeRequest(for: try Self.loadModel(url: url, units: units))
                continue
            }
            return Self.decode(scores: scores, boxes: boxes, queryCount: queryCount, classCount: classCount, orientation: orientation)
        }
    }

    /// Turns the model's per-query class probabilities and boxes into the app's detections:
    /// for each query, the best class the app uses; then duplicates removed.
    static func decode(scores: MLMultiArray, boxes: MLMultiArray, queryCount: Int, classCount: Int, orientation: SensorOrientation) -> [ImageDetection] {
        let scoreValues = floats(scores)
        let boxValues = floats(boxes)
        guard scoreValues.count >= queryCount * classCount, boxValues.count >= queryCount * 4 else { return [] }

        var detections: [ImageDetection] = []
        for query in 0..<queryCount {
            let row = query * classCount
            var bestID = 0
            var bestScore: Float = 0
            for id in DetectionTaxonomy.classIDs where id < classCount {
                let score = scoreValues[row + id]
                if score > bestScore {
                    bestScore = score
                    bestID = id
                }
            }
            guard let detectionClass = DetectionTaxonomy.classes[bestID], bestScore >= detectionClass.minimumScore else { continue }
            let cx = boxValues[query * 4], cy = boxValues[query * 4 + 1]
            let w = boxValues[query * 4 + 2], h = boxValues[query * 4 + 3]
            // Box corners in the upright image, turned back to the sensor image.
            let a = orientation.sensorPoint(fromUpright: SIMD2(cx - w / 2, cy - h / 2))
            let b = orientation.sensorPoint(fromUpright: SIMD2(cx + w / 2, cy + h / 2))
            let minX = max(0, min(a.x, b.x)), maxX = min(1, max(a.x, b.x))
            let minY = max(0, min(a.y, b.y)), maxY = min(1, max(a.y, b.y))
            guard maxX - minX > 0.01, maxY - minY > 0.01 else { continue }
            detections.append(ImageDetection(classID: bestID, score: bestScore, minX: minX, minY: minY, maxX: maxX, maxY: maxY))
        }
        return suppressDuplicates(detections)
    }

    /// DETR-style models rarely repeat a box, but when two queries land on the same object with the
    /// same category, keep the more confident one.
    static func suppressDuplicates(_ detections: [ImageDetection]) -> [ImageDetection] {
        var kept: [ImageDetection] = []
        for detection in detections.sorted(by: { $0.score > $1.score }) {
            let category = detection.detectionClass?.category
            let duplicate = kept.contains { $0.detectionClass?.category == category && $0.iou(detection) > duplicateIoU }
            if !duplicate { kept.append(detection) }
        }
        return kept
    }

    /// The array's values in row-major order. Core ML may pad rows for alignment, so the
    /// strides decide where each value is, not its position in the logical shape.
    static func floats(_ array: MLMultiArray) -> [Float] {
        var shape = array.shape.map(\.intValue)
        var strides = array.strides.map(\.intValue)
        while shape.count < 3 {
            shape.insert(1, at: 0)
            strides.insert(strides.first.map { $0 * (shape.dropFirst().first ?? 1) } ?? 1, at: 0)
        }
        guard shape.count == 3 else { return (0..<array.count).map { array[$0].floatValue } }
        var result = [Float]()
        result.reserveCapacity(shape[0] * shape[1] * shape[2])
        func gather<T: MLShapedArrayScalar>(_ type: T.Type, _ convert: (T) -> Float) {
            array.withUnsafeBufferPointer(ofType: type) { buffer in
                for a in 0..<shape[0] {
                    for b in 0..<shape[1] {
                        let row = a * strides[0] + b * strides[1]
                        for c in 0..<shape[2] {
                            result.append(convert(buffer[row + c * strides[2]]))
                        }
                    }
                }
            }
        }
        switch array.dataType {
        case .float32: gather(Float.self) { $0 }
        case .float16: gather(Float16.self) { Float($0) }
        case .double: gather(Double.self) { Float($0) }
        default: return (0..<array.count).map { array[$0].floatValue }
        }
        return result
    }
}

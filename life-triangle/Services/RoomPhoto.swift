//
//  RoomPhoto.swift
//  life-triangle
//
//  Decoding and downscaling the room photos kept from a scan. Uses ImageIO's
//  thumbnailing so a full-size JPEG is never decoded just to show a card.
//

import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

nonisolated enum RoomPhoto {

    /// A JPEG no larger than `maxPixelSize` on its longest side.
    static func thumbnail(from data: Data, maxPixelSize: Int) -> Data? {
        guard let image = downsampledCGImage(from: data, maxPixelSize: maxPixelSize) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    /// Decodes a photo straight to display size.
    static func image(from data: Data, maxPixelSize: Int) -> UIImage? {
        downsampledCGImage(from: data, maxPixelSize: maxPixelSize).map { UIImage(cgImage: $0) }
    }

    private static func downsampledCGImage(from data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

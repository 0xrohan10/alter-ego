import Foundation
import CoreGraphics
import ImageIO

public enum SelfieFraming {
    public static let aspectRatio = 3.0 / 4.0

    static func cropRect(for size: CGSize) -> CGRect {
        let width = min(size.width, size.height * aspectRatio)
        let height = width / aspectRatio
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    /// Apply EXIF rotation and mirroring, then use the camera preview's centered 3:4 crop.
    public static func jpeg(from data: Data) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let upright = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1400,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { throw AlterEgoError.invalid("Could not read the selfie. Please take another photo.") }
        let crop = cropRect(for: CGSize(width: upright.width, height: upright.height))
        // Whole multiples of 3:4 keep the stored and displayed aspect ratios identical.
        let unit = floor(min(crop.width / 3, crop.height / 4))
        guard unit >= 1,
              let context = CGContext(data: nil, width: Int(unit * 3), height: Int(unit * 4), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw AlterEgoError.invalid("The selfie is too small. Please take another photo.") }
        let scale = unit * 3 / crop.width
        context.interpolationQuality = .high
        context.draw(upright, in: CGRect(x: -crop.minX * scale, y: -crop.minY * scale,
                                        width: CGFloat(upright.width) * scale, height: CGFloat(upright.height) * scale))
        let result = NSMutableData()
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithData(result, "public.jpeg" as CFString, 1, nil)
        else { throw AlterEgoError.invalid("Could not save the selfie. Please take another photo.") }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.94, kCGImagePropertyOrientation: 1] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw AlterEgoError.invalid("Could not save the selfie. Please take another photo.") }
        return result as Data
    }
}

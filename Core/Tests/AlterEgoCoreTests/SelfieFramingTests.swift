import XCTest
import CoreGraphics
import ImageIO
@testable import AlterEgoCore

final class SelfieFramingTests: XCTestCase {
    func testAllEXIFOrientationsProduceUprightPortraits() throws {
        // Source quadrants in row order: red, green, blue, yellow.
        let expected = [
            [0, 1, 2, 3], [1, 0, 3, 2], [3, 2, 1, 0], [2, 3, 0, 1],
            [0, 2, 1, 3], [2, 0, 3, 1], [3, 1, 2, 0], [1, 3, 0, 2]
        ]
        let colors: [[UInt8]] = [[255, 0, 0], [0, 255, 0], [0, 0, 255], [255, 255, 0]]
        for orientation in 1...8 {
            let normalized = try SelfieFraming.jpeg(from: fixture(orientation: orientation))
            let source = try XCTUnwrap(CGImageSourceCreateWithData(normalized as CFData, nil))
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            XCTAssertEqual(Double(image.width) / Double(image.height), 0.75, accuracy: 0.0001)
            XCTAssertLessThanOrEqual(image.height, 1400)
            let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
            XCTAssertEqual(properties[kCGImagePropertyOrientation] as? Int ?? 1, 1)
            let pixels = try rgbPixels(image)
            for (index, point) in [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)].enumerated() {
                let offset = (Int(Double(image.height) * point.1) * image.width + Int(Double(image.width) * point.0)) * 4
                for channel in 0..<3 {
                    XCTAssertEqual(Double(pixels[offset + channel]), Double(colors[expected[orientation - 1][index]][channel]), accuracy: 20,
                                   "EXIF \(orientation), quadrant \(index), channel \(channel)")
                }
            }
        }
    }

    func testCropKeepsCenterInPortraitAndLandscape() {
        XCTAssertEqual(SelfieFraming.cropRect(for: CGSize(width: 1200, height: 1600)), CGRect(x: 0, y: 0, width: 1200, height: 1600))
        XCTAssertEqual(SelfieFraming.cropRect(for: CGSize(width: 1600, height: 1200)), CGRect(x: 350, y: 0, width: 900, height: 1200))
        XCTAssertEqual(SelfieFraming.cropRect(for: CGSize(width: 1200, height: 2000)), CGRect(x: 0, y: 200, width: 1200, height: 1600))
    }

    func testInvalidSelfieIsRejected() {
        XCTAssertThrowsError(try SelfieFraming.jpeg(from: Data([1, 2, 3])))
    }

    private func fixture(orientation: Int) throws -> Data {
        let colors: [[UInt8]] = [[255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255], [255, 255, 0, 255]]
        let width = 160, height = 120
        var pixels = [UInt8]()
        for y in 0..<height {
            for x in 0..<width {
                pixels += colors[(y < height / 2 ? 0 : 2) + (x < width / 2 ? 0 : 1)]
            }
        }
        let provider = try XCTUnwrap(CGDataProvider(data: Data(pixels) as CFData))
        let image = try XCTUnwrap(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                         bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                         provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.tiff" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func rgbPixels(_ image: CGImage) throws -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: image.width, height: image.height,
                                                bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return pixels
    }
}

import XCTest
import CoreGraphics
import ImageIO
@testable import AlterEgoCore

final class RenderingTests: XCTestCase {
    private var fixture: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures/test-artwork.jpg")
    }
    func testDemoCheckpointsAndExactPrintDimensions() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data(contentsOf: fixture).write(to: directory.appendingPathComponent("selfie.jpg"))
        // Empty key means an accidental network call fails this offline test.
        let pipeline = CharacterPipeline(client: OpenAIClient(apiKey: ""))
        _ = try await pipeline.run(name: "Alex", fact: "Watches", number: 60, directory: directory, demo: true, through: .concept)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("avatar.jpg").path))
        _ = try await pipeline.run(name: "Alex", fact: "Watches", number: 60, directory: directory, demo: true, through: .portrait)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("card.jpg").path))
        // A retry with existing artifacts must not require the original selfie.
        try FileManager.default.removeItem(at: directory.appendingPathComponent("selfie.jpg"))
        _ = try await pipeline.run(name: "Alex", fact: "Watches", number: 60, directory: directory)
        let imageURL = directory.appendingPathComponent("card.jpg")
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(imageURL as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 1200); XCTAssertEqual(image.height, 1776)
        let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        XCTAssertEqual(try XCTUnwrap(properties[kCGImagePropertyDPIWidth] as? Double), 304.8, accuracy: 0.1)
        let pdf = try XCTUnwrap(CGPDFDocument(directory.appendingPathComponent("card.pdf") as CFURL))
        XCTAssertEqual(pdf.numberOfPages, 1)
        let box = try XCTUnwrap(pdf.page(at: 1)).getBoxRect(.mediaBox)
        XCTAssertEqual(box.width / 72 * 25.4, 100, accuracy: 0.01)
        XCTAssertEqual(box.height / 72 * 25.4, 148, accuracy: 0.01)
    }
    func testInvalidArtworkDoesNotProducePrintableCard() throws {
        XCTAssertThrowsError(try CardRenderer.render(name: "A", title: "Title", number: 1, artwork: Data([1, 2]), directory: FileManager.default.temporaryDirectory))
    }
}

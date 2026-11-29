import XCTest
@testable import AlterEgoCore

final class TestSubmissionTests: XCTestCase {
    func testReadyTestCardDoesNotQueueItsInitialPrint() {
        var job = GuestJob(number: 1, name: "Test", fact: "Watches", isTest: true)
        job.generation = .ready
        job.queueInitialPrint()
        XCTAssertEqual(job.printing, .waiting)
        XCTAssertNil(QueuePolicy.nextPrint([job]))
    }
    func testQueuedTestCardCannotBlockOrEnterEventPrintQueue() {
        var test = GuestJob(number: 1, name: "Test", fact: "Watches", isTest: true)
        test.generation = .ready; test.printing = .queued
        var event = GuestJob(number: 2, name: "Guest", fact: "Gardening")
        event.generation = .ready; event.queueInitialPrint()
        XCTAssertEqual(QueuePolicy.nextPrint([test, event])?.id, event.id)
        XCTAssertNil(QueuePolicy.nextPrint([test]))
    }
    func testTestIdentitySurvivesPersistenceAndInterruptedGeneration() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try JobStore(root: directory)
        var job = GuestJob(number: 1, name: "Test", fact: "Watches", isTest: true)
        job.generation = .generating
        try store.create(job, selfie: Data([1]))
        var restored = try XCTUnwrap(store.load().jobs.first)
        XCTAssertTrue(restored.isTest)
        XCTAssertEqual(restored.generation, .failed)
        restored.generation = .generating
        restored.recover(cardExists: true)
        XCTAssertEqual(restored.generation, .ready)
        XCTAssertEqual(restored.printing, .waiting)
        XCTAssertNil(QueuePolicy.nextPrint([restored]))
    }
    func testLegacyManifestRemainsAnEventSubmission() throws {
        var job = GuestJob(number: 1, name: "Guest", fact: "Gardening")
        job.generation = .generating
        let encoded = try JSONEncoder().encode(job)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        json.removeValue(forKey: "testSubmission")
        var restored = try JSONDecoder().decode(GuestJob.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertFalse(restored.isTest)
        restored.recover(cardExists: true)
        XCTAssertEqual(restored.printing, .queued)
        XCTAssertEqual(QueuePolicy.nextPrint([restored])?.id, job.id)
    }
}

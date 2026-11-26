import XCTest
import Foundation
@testable import AlterEgoCore

private final class StubProtocol: URLProtocol {
    static var respond: ((URLRequest) throws -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, data) = try XCTUnwrap(Self.respond)(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

final class HTTPTests: XCTestCase {
    private func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: config)
    }
    override func tearDown() { StubProtocol.respond = nil; super.tearDown() }

    func testResponsesTransportAndUsageRecord() async throws {
        let usage = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: usage) }
        StubProtocol.respond = { request in
            XCTAssertEqual(request.url?.path, "/v1/responses")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-only-key")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            let concept = #"{"title":"The Chronomancer","imagePrompt":"Clockwork explorer"}"#
            return (200, try JSONSerialization.data(withJSONObject: [
                "status": "completed", "id": "resp_fixture", "service_tier": "fast",
                "usage": ["input_tokens": 100, "output_tokens": 20],
                "output": [["content": [["type": "output_text", "text": concept]]]]
            ]))
        }
        let session = session(); defer { session.invalidateAndCancel() }
        let concept = try await OpenAIClient(apiKey: "test-only-key", session: session)
            .concept(fact: "Watches", model: PipelineConfig().textModel, usageURL: usage)
        XCTAssertEqual(concept.title, "The Chronomancer")
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: usage)) as? [String: Any])
        XCTAssertEqual(record["service_tier"] as? String, "fast")
        XCTAssertEqual((record["usage"] as? [String: Int])?["input_tokens"], 100)
        XCTAssertNil(record["output"])
    }
    func testImageTransportAndUsageRecord() async throws {
        let usage = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: usage) }
        StubProtocol.respond = { request in
            XCTAssertEqual(request.url?.path, "/v1/images/edits")
            XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=AlterEgo-") == true)
            return (200, Data(#"{"data":[{"b64_json":"YWJj"}],"usage":{"total_tokens":42}}"#.utf8))
        }
        let session = session(); defer { session.invalidateAndCancel() }
        let image = try await OpenAIClient(apiKey: "test-only-key", session: session)
            .portrait(selfie: Data("fixture".utf8), prompt: "Portrait", config: .init(), usageURL: usage)
        XCTAssertEqual(image, Data("abc".utf8))
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: usage)) as? [String: Any])
        XCTAssertEqual((record["usage"] as? [String: Int])?["total_tokens"], 42)
        XCTAssertNil(record["data"])
    }
    func testFailedRequestIsNotRetriedAndKeyIsRedacted() async throws {
        var calls = 0
        StubProtocol.respond = { _ in
            calls += 1
            return (429, Data(#"{"error":{"message":"Rejected test-only-key"}}"#.utf8))
        }
        let session = session(); defer { session.invalidateAndCancel() }
        do {
            _ = try await OpenAIClient(apiKey: "test-only-key", session: session).concept(fact: "Fact", model: PipelineConfig().textModel)
            XCTFail("Expected API failure")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("429"))
            XCTAssertFalse(error.localizedDescription.contains("test-only-key"))
        }
        XCTAssertEqual(calls, 1)
    }
}

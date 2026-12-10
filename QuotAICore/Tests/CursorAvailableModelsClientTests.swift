import XCTest
@testable import QuotAICore

// CursorAvailableModelsClient is compiled into this test bundle directly
// from the app target (see project.yml), mirroring CursorUsageBillingClient.
private final class CatalogURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (code, data) = try Self.handler!(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

private func requestBodyData(of request: URLRequest) -> Data? {
    if let httpBody = request.httpBody { return httpBody }
    guard let stream = request.httpBodyStream else { return nil }
    stream.open()
    defer { stream.close() }
    var data = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while stream.hasBytesAvailable {
        let count = stream.read(&buffer, maxLength: buffer.count)
        if count <= 0 { break }
        data.append(buffer, count: count)
    }
    return data
}

final class CursorAvailableModelsClientTests: XCTestCase {
    private func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CatalogURLProtocol.self]
        return URLSession(configuration: config)
    }

    func testFetchPostsPickerFlagsAndParsesDealBadge() async throws {
        var calls = 0
        CatalogURLProtocol.handler = { request in
            calls += 1
            XCTAssertEqual(request.url?.path, "/aiserver.v1.AiService/AvailableModels")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-only")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Connect-Protocol-Version"), "1")
            XCTAssertEqual(request.timeoutInterval, 20)
            let body = try XCTUnwrap(
                JSONSerialization.jsonObject(with: try XCTUnwrap(requestBodyData(of: request))) as? [String: Any]
            )
            XCTAssertEqual(body["isNightly"] as? Bool, false)
            XCTAssertEqual(body["excludeMaxNamedModels"] as? Bool, true)
            XCTAssertEqual(body["useModelParameters"] as? Bool, true)
            XCTAssertEqual(body["useReactModelPicker"] as? Bool, true)
            XCTAssertEqual(body["additionalModelNames"] as? [String], [])
            let payload: [String: Any] = ["models": [
                ["name": "muse-ember-1.1", "clientDisplayName": "Muse Ember 1.1",
                 "modelPickerBadges": [["label": "Free until Dec 15", "variant": "VARIANT_SUCCESS"]]],
            ]]
            return (200, try JSONSerialization.data(withJSONObject: payload))
        }
        let session = session()
        defer { session.invalidateAndCancel(); CatalogURLProtocol.handler = nil }

        let models = try await CursorAvailableModelsClient.fetch(accessToken: "test-only", session: session)
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(models.map(\.name), ["muse-ember-1.1"])
        XCTAssertEqual(models.first?.dealBadges.map(\.label), ["Free until Dec 15"])
    }

    func testUnauthorizedFailsWithoutRetry() async {
        var calls = 0
        CatalogURLProtocol.handler = { _ in calls += 1; return (401, Data("{}".utf8)) }
        let session = session()
        defer { session.invalidateAndCancel(); CatalogURLProtocol.handler = nil }

        do {
            _ = try await CursorAvailableModelsClient.fetch(accessToken: "test-only", session: session)
            XCTFail("Expected a failed catalog read")
        } catch {
            XCTAssertEqual(calls, 1)
        }
    }
}

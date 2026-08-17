import XCTest
@testable import MLSNoteWatcher

final class ApifyServiceTests: XCTestCase {
    func testResolveBuildsActorRequestWithRealtracsSearchURL() async throws {
        let httpClient = FakeHTTPClient(
            data: """
            [{"mls_number":"3171067","url":"https://www.realtracs.com/listings/7353146"}]
            """.data(using: .utf8)!,
            statusCode: 200
        )
        let service = ApifyService(apiToken: "secret-token", httpClient: httpClient)

        let listing = try await service.resolve(mlsNumber: "3171067")

        XCTAssertEqual(listing?.mlsNumber, "3171067")
        XCTAssertEqual(httpClient.requests.count, 1)
        let request = try XCTUnwrap(httpClient.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.scheme, "https")
        XCTAssertEqual(request.url?.host, "api.apify.com")
        XCTAssertEqual(request.url?.path, "/v2/acts/getdataforme~realtracs-discovery-parser-spider/run-sync-get-dataset-items")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer secret-token")
        XCTAssertFalse(request.url?.absoluteString.contains("secret-token") == true)

        let body = try XCTUnwrap(request.httpBody)
        let payload = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        XCTAssertEqual(payload?["Urls"] as? [String], ["https://www.realtracs.com/listings/search?mlsNumbers=3171067"])
    }

    func testAuthenticationFailureThrowsTypedError() async {
        let httpClient = FakeHTTPClient(data: Data(), statusCode: 401)
        let service = ApifyService(apiToken: "bad-token", httpClient: httpClient)

        do {
            _ = try await service.resolve(mlsNumber: "3171067")
            XCTFail("Expected authentication error")
        } catch ApifyServiceError.authenticationFailed {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNonSuccessStatusThrowsRequestFailed() async {
        let httpClient = FakeHTTPClient(data: Data(), statusCode: 500)
        let service = ApifyService(apiToken: "secret-token", httpClient: httpClient)

        do {
            _ = try await service.resolve(mlsNumber: "3171067")
            XCTFail("Expected request failed error")
        } catch ApifyServiceError.requestFailed(500) {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}

private final class FakeHTTPClient: HTTPClient, @unchecked Sendable {
    private let data: Data
    private let statusCode: Int
    private(set) var requests: [URLRequest] = []

    init(data: Data, statusCode: Int) {
        self.data = data
        self.statusCode = statusCode
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: nil
        )!
        return (data, response)
    }
}

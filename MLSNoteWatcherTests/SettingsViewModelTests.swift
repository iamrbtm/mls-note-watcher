import XCTest
@testable import MLSNoteWatcher

@MainActor
final class SettingsViewModelTests: XCTestCase {
    func testLoadsExistingTokenStateWithoutExposingToken() async {
        let store = FakeCredentialStore(token: "secret-token")
        let viewModel = SettingsViewModel(credentialStore: store, connectionTester: FakeConnectionTester())

        await viewModel.load()

        XCTAssertTrue(viewModel.hasToken)
        XCTAssertEqual(viewModel.tokenInput, "")
    }

    func testSaveStoresTrimmedTokenAndClearsInput() async {
        let store = FakeCredentialStore()
        let viewModel = SettingsViewModel(credentialStore: store, connectionTester: FakeConnectionTester())
        viewModel.tokenInput = "  secret-token  "

        await viewModel.saveToken()

        XCTAssertEqual(store.token, "secret-token")
        XCTAssertEqual(viewModel.tokenInput, "")
        XCTAssertTrue(viewModel.hasToken)
    }

    func testTestConnectionReportsSuccess() async {
        let store = FakeCredentialStore(token: "secret-token")
        let viewModel = SettingsViewModel(
            credentialStore: store,
            connectionTester: FakeConnectionTester(result: .success(()))
        )

        await viewModel.testConnection()

        XCTAssertEqual(viewModel.statusMessage, "Apify connection succeeded.")
    }

    func testApifyConnectionTesterKeepsTokenOutOfURL() async throws {
        let httpClient = FakeHTTPClient(data: Data("{}".utf8), statusCode: 200)
        let tester = ApifyUserConnectionTester(httpClient: httpClient)

        try await tester.testConnection(apiToken: "secret-token")

        let request = try XCTUnwrap(httpClient.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.scheme, "https")
        XCTAssertEqual(request.url?.host, "api.apify.com")
        XCTAssertEqual(request.url?.path, "/v2/users/me")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer secret-token")
        XCTAssertFalse(request.url?.absoluteString.contains("secret-token") == true)
    }

    func testRemoveTokenClearsStoredToken() async {
        let store = FakeCredentialStore(token: "secret-token")
        let viewModel = SettingsViewModel(credentialStore: store, connectionTester: FakeConnectionTester())

        await viewModel.removeToken()

        XCTAssertNil(store.token)
        XCTAssertFalse(viewModel.hasToken)
    }
}

private final class FakeCredentialStore: CredentialStoring {
    var token: String?

    init(token: String? = nil) {
        self.token = token
    }

    func saveToken(_ token: String) throws {
        self.token = token
    }

    func readToken() throws -> String? {
        token
    }

    func deleteToken() throws {
        token = nil
    }

    func hasToken() throws -> Bool {
        token != nil
    }
}

private struct FakeConnectionTester: ApifyConnectionTesting {
    var result: Result<Void, Error> = .success(())

    func testConnection(apiToken: String) async throws {
        try result.get()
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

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


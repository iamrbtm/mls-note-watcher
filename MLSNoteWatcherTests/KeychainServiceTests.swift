import XCTest
@testable import MLSNoteWatcher

final class KeychainServiceTests: XCTestCase {
    private let serviceName = "com.jeremyguill.MLSNoteWatcherTests"
    private let accountName = "apify-token-\(UUID().uuidString)"

    func testSavesReadsAndDeletesToken() throws {
        let keychain = KeychainService(service: serviceName, account: accountName)
        try? keychain.deleteToken()

        XCTAssertNil(try keychain.readToken())

        try keychain.saveToken("apify_api_test_token")
        XCTAssertEqual(try keychain.readToken(), "apify_api_test_token")
        XCTAssertTrue(try keychain.hasToken())

        try keychain.deleteToken()
        XCTAssertNil(try keychain.readToken())
        XCTAssertFalse(try keychain.hasToken())
    }
}


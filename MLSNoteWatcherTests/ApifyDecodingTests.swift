import XCTest
@testable import MLSNoteWatcher

final class ApifyDecodingTests: XCTestCase {
    func testSelectsExactMLSMatchFromMultipleItems() throws {
        let data = """
        [
          {"mlsNumber":"0000000","url":"https://www.realtracs.com/listings/1"},
          {"mlsNumber":"3171067","listingID":"7353146","address":"100 Main St","city":"Ashland City","state":"TN","postalCode":"37015","listPrice":449900,"bedrooms":4,"bathrooms":2.5,"url":"https://www.realtracs.com/listings/7353146"}
        ]
        """.data(using: .utf8)!

        let listing = try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067")

        XCTAssertEqual(listing?.mlsNumber, "3171067")
        XCTAssertEqual(listing?.listingID, "7353146")
        XCTAssertEqual(listing?.bathrooms, Decimal(string: "2.5"))
    }

    func testReturnsNilWhenNoExactMLSMatchExists() throws {
        let data = """
        [{"mlsNumber":"0000000","url":"https://www.realtracs.com/listings/1"}]
        """.data(using: .utf8)!

        XCTAssertNil(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testRejectsMalformedRealtracsURL() {
        let data = """
        [{"mlsNumber":"3171067","url":"https://example.com/listings/7353146"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }
}


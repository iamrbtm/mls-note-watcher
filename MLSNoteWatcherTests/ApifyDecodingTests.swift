import XCTest
@testable import MLSNoteWatcher

final class ApifyDecodingTests: XCTestCase {
    func testSelectsExactMLSMatchFromMultipleItems() throws {
        let data = """
        [
          {"mls_number":"0000000","url":"https://www.realtracs.com/listings/1"},
          {"mls_number":"3171067","listing_id":7353146,"address":"100 Main St","address_line2":"Ashland City, TN 37015","list_price":449900,"beds":4,"baths":2.5,"url":"https://www.realtracs.com/listings/7353146"}
        ]
        """.data(using: .utf8)!

        let listing = try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067")

        XCTAssertEqual(listing?.mlsNumber, "3171067")
        XCTAssertEqual(listing?.listingID, "7353146")
        XCTAssertEqual(listing?.bathrooms, Decimal(string: "2.5"))
    }

    func testReturnsNilWhenNoExactMLSMatchExists() throws {
        let data = """
        [{"mls_number":"0000000","url":"https://www.realtracs.com/listings/1"}]
        """.data(using: .utf8)!

        XCTAssertNil(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testRejectsMalformedRealtracsURL() {
        let data = """
        [{"mls_number":"3171067","url":"https://example.com/listings/7353146"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testRejectsRealtracsSearchURLInsteadOfDirectListingURL() {
        let data = """
        [{"mls_number":"3171067","url":"https://www.realtracs.com/listings/search?mlsNumbers=3171067"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testAcceptsDirectRealtracsListingURL() {
        let data = """
        [{"mls_number":"3171067","url":"https://www.realtracs.com/listings/7353146"}]
        """.data(using: .utf8)!

        XCTAssertNoThrow(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testRejectsRealtracsListingsPathWithoutNumericID() {
        let data = """
        [{"mls_number":"3171067","url":"https://www.realtracs.com/listings"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testRejectsRealtracsURLWithNonNumericID() {
        let data = """
        [{"mls_number":"3171067","url":"https://www.realtracs.com/listings/abc"}]
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067"))
    }

    func testDecodesRealActorSchemaWithAddressLine2() throws {
        let data = """
        [
          {"listing_id":6729127,"mls_number":"3171067","address":"494 Teal Lake Drive","address_line2":"Richmond Hill, GA 31324","price":null,"list_price":289000,"beds":3,"baths":2,"half_baths":1,"area_sqft":1526,"listing_status":1,"url":"https://www.realtracs.com/listings/6729127"}
        ]
        """.data(using: .utf8)!

        let listing = try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: "3171067")

        XCTAssertEqual(listing?.mlsNumber, "3171067")
        XCTAssertEqual(listing?.listingID, "6729127")
        XCTAssertEqual(listing?.address, "494 Teal Lake Drive")
        XCTAssertEqual(listing?.city, "Richmond Hill")
        XCTAssertEqual(listing?.state, "GA")
        XCTAssertEqual(listing?.postalCode, "31324")
        XCTAssertEqual(listing?.listPrice, Decimal(289000))
        XCTAssertEqual(listing?.bedrooms, Decimal(3))
        XCTAssertEqual(listing?.bathrooms, Decimal(2))
        XCTAssertEqual(listing?.realtracsURL.absoluteString, "https://www.realtracs.com/listings/6729127")
    }
}

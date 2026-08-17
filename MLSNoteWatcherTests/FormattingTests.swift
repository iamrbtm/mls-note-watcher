import XCTest
@testable import MLSNoteWatcher

final class FormattingTests: XCTestCase {
    func testFormatsFullListing() {
        let listing = PropertyListing(
            mlsNumber: "3260120",
            listingID: "7353146",
            address: "2789 Highway 12 N",
            city: "Chapmansboro",
            state: "TN",
            postalCode: "37035",
            listPrice: Decimal(349900),
            bedrooms: Decimal(4),
            bathrooms: Decimal(3),
            realtracsURL: URL(string: "https://www.realtracs.com/listings/7353146")!
        )

        XCTAssertEqual(
            ListingFormatter.notePlainText(for: listing, includeNewMarker: true),
            "🏠 NEW 2789 Highway 12 N - Chapmansboro\nMLS 3260120\n$349,900\n4 bed / 3 bath"
        )
    }

    func testOmitsMissingPrice() {
        let listing = PropertyListing.fixture(listPrice: nil)

        XCTAssertFalse(ListingFormatter.notePlainText(for: listing, includeNewMarker: true).contains("$0"))
    }

    func testUsesSingularBedAndBath() {
        let listing = PropertyListing.fixture(bedrooms: Decimal(1), bathrooms: Decimal(1))

        XCTAssertTrue(ListingFormatter.notePlainText(for: listing, includeNewMarker: false).contains("1 bed / 1 bath"))
    }
}

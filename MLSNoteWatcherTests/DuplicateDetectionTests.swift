import XCTest
@testable import MLSNoteWatcher

final class DuplicateDetectionTests: XCTestCase {
    func testDetectsExistingMLSInHousesNote() {
        let classifier = DuplicateDetector(existingHousesText: "checked item\nMLS 3171067\n")

        XCTAssertEqual(classifier.partition(["3171067", "3260120"]).existing, ["3171067"])
        XCTAssertEqual(classifier.partition(["3171067", "3260120"]).new, ["3260120"])
    }

    func testCheckedExistingListingStillCounts() {
        let classifier = DuplicateDetector(existingHousesText: "DONE HOME Old House\nMLS 3171067")

        XCTAssertEqual(classifier.partition(["3171067"]).existing, ["3171067"])
    }

    func testMultipleDuplicatesCollapseToHandledInputs() {
        let classifier = DuplicateDetector(existingHousesText: "MLS 3171067")

        let result = classifier.partition(["3171067", "3171067", "3260120"])

        XCTAssertEqual(result.existing, ["3171067"])
        XCTAssertEqual(result.new, ["3260120"])
    }
}


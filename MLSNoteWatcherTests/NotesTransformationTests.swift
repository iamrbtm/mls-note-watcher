import XCTest
@testable import MLSNoteWatcher

final class NotesTransformationTests: XCTestCase {
    func testRemovesHandledMLSNumbersAndPreservesUnresolvedText() {
        let input = "3171067\nnotes for mom\n3260120\n9999999"

        let cleaned = NotesTextTransformer.removeHandledMLSNumbers(from: input, handled: ["3171067", "3260120"])

        XCTAssertEqual(cleaned, "notes for mom\n9999999")
    }

    func testDoesNotRemovePartialMatches() {
        let input = "3171067A\n3171067"

        let cleaned = NotesTextTransformer.removeHandledMLSNumbers(from: input, handled: ["3171067"])

        XCTAssertEqual(cleaned, "3171067A")
    }

    func testRemovesPreviousNewMarkersOnlyWhenAddingListings() {
        let text = "🏠 NEW Old House\nMLS 1111111"

        XCTAssertEqual(NotesTextTransformer.removePreviousNewMarkers(from: text), "🏠 Old House\nMLS 1111111")
    }

    func testFindsPreviousNewMarkerRangesAfterNoteTitle() {
        let text = "Houses we like\n🏠 NEW 123 Main St\nMLS 3171067\n🏠 NEW 456 Oak St"

        let ranges = NotesTextTransformer.previousNewMarkerRanges(in: text)
        let nsText = text as NSString

        XCTAssertEqual(ranges.map { nsText.substring(with: $0) }, ["NEW ", "NEW "])
        XCTAssertEqual(ranges.map(\.location), [18, 49])
    }

    func testDoesNotTreatTitleNewTextAsPreviousMarker() {
        let text = "🏠 NEW Houses we like\n🏠 NEW 123 Main St"

        let ranges = NotesTextTransformer.previousNewMarkerRanges(in: text)
        let nsText = text as NSString

        XCTAssertEqual(ranges.map { nsText.substring(with: $0) }, ["NEW "])
    }
}

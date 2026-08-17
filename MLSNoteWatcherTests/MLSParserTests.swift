import XCTest
@testable import MLSNoteWatcher

final class MLSParserTests: XCTestCase {
    func testExtractsOneMLSNumber() {
        XCTAssertEqual(MLSParser.extractMLSNumbers(from: "3171067"), ["3171067"])
    }

    func testExtractsMultipleMLSNumbersInOrder() {
        XCTAssertEqual(MLSParser.extractMLSNumbers(from: "3171067\n3260120\n3302264"), ["3171067", "3260120", "3302264"])
    }

    func testIgnoresRepeatedMLSNumbersInSameNote() {
        XCTAssertEqual(MLSParser.extractUniqueMLSNumbers(from: "3171067\n3171067\n3260120"), ["3171067", "3260120"])
    }

    func testToleratesLabelsAndWhitespace() {
        XCTAssertEqual(MLSParser.extractMLSNumbers(from: " MLS 3171067 \n next: 3260120 "), ["3171067", "3260120"])
    }

    func testIgnoresDollarAmountsZipCodesAndMalformedValues() {
        let text = "Budget $349,900 near 37015; code 123; 3171067A; 3260120"
        XCTAssertEqual(MLSParser.extractMLSNumbers(from: text), ["3260120"])
    }
}


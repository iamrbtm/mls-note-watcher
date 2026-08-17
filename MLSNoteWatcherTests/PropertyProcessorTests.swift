import XCTest
@testable import MLSNoteWatcher

final class PropertyProcessorTests: XCTestCase {
    func testMixedBatchSummaryAndCleanupPlan() async throws {
        let notes = FakeNotesService(
            newMLSBody: "3171067\n3260120\n9999999",
            housesBody: "Old house\nMLS 3260120"
        )
        let resolver = FakePropertyResolver(results: [
            "3171067": .success(PropertyListing.fixture(mlsNumber: "3171067")),
            "9999999": .success(nil)
        ])
        let processor = PropertyProcessor(notesService: notes, resolver: resolver)

        let summary = try await processor.process()

        XCTAssertEqual(summary.added, 1)
        XCTAssertEqual(summary.existing, 1)
        XCTAssertEqual(summary.unresolved, 1)
        XCTAssertEqual(notes.cleanedNewMLSBody, "9999999")
        XCTAssertEqual(notes.addedListings.map(\.mlsNumber), ["3171067"])
    }
}

final class FakeNotesService: NotesServicing, @unchecked Sendable {
    private let newMLSBody: String
    private let housesBody: String
    private(set) var cleanedNewMLSBody: String?
    private(set) var addedListings: [PropertyListing] = []

    init(newMLSBody: String, housesBody: String) {
        self.newMLSBody = newMLSBody
        self.housesBody = housesBody
    }

    func readNewMLSBody() async throws -> String {
        newMLSBody
    }

    func readHousesBody() async throws -> String {
        housesBody
    }

    func addListingsToTop(_ listings: [PropertyListing]) async throws {
        addedListings.append(contentsOf: listings)
    }

    func replaceNewMLSBody(_ body: String) async throws {
        cleanedNewMLSBody = body
    }
}

struct FakePropertyResolver: PropertyResolving, @unchecked Sendable {
    let results: [String: Result<PropertyListing?, Error>]

    func resolve(mlsNumber: String) async throws -> PropertyListing? {
        try results[mlsNumber]?.get()
    }
}

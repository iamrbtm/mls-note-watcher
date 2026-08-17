import XCTest
@testable import MLSNoteWatcher

final class NotesServiceTests: XCTestCase {
    func testFindRequiredNotesRejectsMissingNote() async {
        let service = NotesService(scriptRunner: FakeAppleScriptRunner(responses: [
            "findNoteIDs:NEW MLS Numbers": "",
            "findNoteIDs:Houses we like": "houses-id"
        ]))

        do {
            _ = try await service.checkRequiredNotes()
            XCTFail("Expected missing note error")
        } catch NotesServiceError.noteNotFound("NEW MLS Numbers") {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testFindRequiredNotesRejectsDuplicateTitles() async {
        let service = NotesService(scriptRunner: FakeAppleScriptRunner(responses: [
            "findNoteIDs:NEW MLS Numbers": "one\ntwo",
            "findNoteIDs:Houses we like": "houses-id"
        ]))

        do {
            _ = try await service.checkRequiredNotes()
            XCTFail("Expected duplicate note error")
        } catch NotesServiceError.ambiguousNoteTitle("NEW MLS Numbers", 2) {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testReadsRequiredNoteBodies() async throws {
        let runner = FakeAppleScriptRunner(responses: [
            "findNoteIDs:NEW MLS Numbers": "new-id",
            "findNoteIDs:Houses we like": "houses-id",
            "plainText:new-id": "3171067",
            "plainText:houses-id": "MLS 3260120"
        ])
        let service = NotesService(scriptRunner: runner)

        let newMLSBody = try await service.readNewMLSBody()
        let housesBody = try await service.readHousesBody()

        XCTAssertEqual(newMLSBody, "3171067")
        XCTAssertEqual(housesBody, "MLS 3260120")
    }

    func testAddListingsPrependsHTMLAndRemovesPreviousNewMarkers() async throws {
        let runner = FakeAppleScriptRunner(responses: [
            "findNoteIDs:Houses we like": "houses-id",
            "body:houses-id": "<div>🏠 NEW Old House</div><div>MLS 1111111</div>"
        ])
        let service = NotesService(scriptRunner: runner, writingMode: .htmlBodyFallback)

        try await service.addListingsToTop([.fixture(mlsNumber: "3171067")])

        let setBody = try XCTUnwrap(runner.commands.first { $0.hasPrefix("setBody:houses-id:") })
        XCTAssertTrue(setBody.contains("MLS 3171067"))
        XCTAssertTrue(setBody.contains("https://www.realtracs.com/listings/7353146"))
        XCTAssertFalse(setBody.contains("🏠 NEW Old House"))
    }

    func testNativeFormattingRequiredModeRejectsListingWrites() async {
        let runner = FakeAppleScriptRunner(responses: [:])
        let service = NotesService(scriptRunner: runner, writingMode: .nativeFormattingRequired)

        do {
            try await service.addListingsToTop([.fixture(mlsNumber: "3171067")])
            XCTFail("Expected formatting verification error")
        } catch NotesServiceError.nativeFormattingNotVerified {
            XCTAssertTrue(runner.commands.isEmpty)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNativeUIAutomationModeUsesNativeWriterWithoutHTMLRewrite() async throws {
        let runner = FakeAppleScriptRunner(responses: [
            "findNoteIDs:Houses we like": "houses-id"
        ])
        let writer = FakeNativeNotesWriter()
        let service = NotesService(
            scriptRunner: runner,
            writingMode: .nativeUIAutomation,
            nativeWriter: writer
        )

        try await service.addListingsToTop([.fixture(mlsNumber: "3171067")])

        XCTAssertEqual(writer.insertions.count, 1)
        XCTAssertEqual(writer.insertions[0].title, "Houses we like")
        XCTAssertEqual(writer.insertions[0].listings.map(\.mlsNumber), ["3171067"])
        XCTAssertFalse(runner.commands.contains { $0.hasPrefix("body:") })
        XCTAssertFalse(runner.commands.contains { $0.hasPrefix("setBody:") })
    }

    func testNativeUIAutomationWritesFormattingValidationNote() async throws {
        let runner = FakeAppleScriptRunner(responses: [
            "resetValidationNote:MLS Note Watcher Formatting Validation": "validation-id"
        ])
        let writer = FakeNativeNotesWriter()
        let service = NotesService(
            scriptRunner: runner,
            writingMode: .nativeUIAutomation,
            nativeWriter: writer
        )

        try await service.writeFormattingValidationNote()

        XCTAssertEqual(runner.commands, ["resetValidationNote:MLS Note Watcher Formatting Validation"])
        XCTAssertEqual(writer.insertions.count, 1)
        XCTAssertEqual(writer.insertions[0].title, "MLS Note Watcher Formatting Validation")
        XCTAssertEqual(writer.insertions[0].listings, [.fixture()])
    }

    func testNativeUIAutomationVerifiesReadinessBeforeResettingFormattingValidationNote() async {
        let runner = FakeAppleScriptRunner(responses: [
            "resetValidationNote:MLS Note Watcher Formatting Validation": "validation-id"
        ])
        let writer = FakeNativeNotesWriter(readinessError: NotesServiceError.accessibilityPermissionRequired)
        let service = NotesService(
            scriptRunner: runner,
            writingMode: .nativeUIAutomation,
            nativeWriter: writer
        )

        do {
            try await service.writeFormattingValidationNote()
            XCTFail("Expected Accessibility permission error")
        } catch NotesServiceError.accessibilityPermissionRequired {
            XCTAssertEqual(writer.verifyWriteReadinessCallCount, 1)
            XCTAssertTrue(runner.commands.isEmpty)
            XCTAssertTrue(writer.insertions.isEmpty)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNativeFormattingRequiredModeRejectsFormattingValidationNote() async {
        let runner = FakeAppleScriptRunner(responses: [:])
        let service = NotesService(scriptRunner: runner, writingMode: .nativeFormattingRequired)

        do {
            try await service.writeFormattingValidationNote()
            XCTFail("Expected formatting verification error")
        } catch NotesServiceError.nativeFormattingNotVerified {
            XCTAssertTrue(runner.commands.isEmpty)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testDefaultModeUsesVerifiedNativeUIAutomation() {
        let service = NotesService(scriptRunner: FakeAppleScriptRunner(responses: [:]))

        XCTAssertTrue(service.supportsListingWrites)
    }
}

private final class FakeAppleScriptRunner: AppleScriptRunning, @unchecked Sendable {
    private let responses: [String: String]
    private(set) var commands: [String] = []

    init(responses: [String: String]) {
        self.responses = responses
    }

    func run(_ command: AppleScriptCommand) async throws -> String {
        commands.append(command.testKey)
        return responses[command.testKey] ?? ""
    }
}

private final class FakeNativeNotesWriter: NativeNotesWriting, @unchecked Sendable {
    struct Insertion: Equatable {
        let title: String
        let listings: [PropertyListing]
    }

    private let readinessError: Error?
    private(set) var verifyWriteReadinessCallCount = 0
    private(set) var insertions: [Insertion] = []

    init(readinessError: Error? = nil) {
        self.readinessError = readinessError
    }

    func verifyWriteReadiness() async throws {
        verifyWriteReadinessCallCount += 1
        if let readinessError {
            throw readinessError
        }
    }

    func prependListings(_ listings: [PropertyListing], toNoteTitled title: String) async throws {
        insertions.append(Insertion(title: title, listings: listings))
    }
}

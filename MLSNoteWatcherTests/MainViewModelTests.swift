import XCTest
@testable import MLSNoteWatcher

@MainActor
final class MainViewModelTests: XCTestCase {
    func testSetupRequiresStoredToken() async {
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: nil),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067",
                housesBody: "MLS 3260120",
                supportsListingWrites: true,
                listingWriteError: nil
            ),
            processorFactory: { _, _ in FakeProcessor(summary: ProcessingSummary()) }
        )

        await viewModel.checkSetup()

        XCTAssertFalse(viewModel.canProcess)
        XCTAssertEqual(viewModel.newMLSCount, 1)
        XCTAssertEqual(viewModel.housesMLSCount, 1)
        XCTAssertTrue(viewModel.statusMessage.contains("Apify token required"))
    }

    func testProcessUsesStoredTokenAndReportsSummary() async {
        let processor = FakeProcessor(summary: ProcessingSummary(added: 2, existing: 1, unresolved: 0, failed: 0))
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067\n3171068",
                housesBody: "MLS 3260120",
                supportsListingWrites: true,
                listingWriteError: nil
            ),
            formattingConfirmationStore: FakeFormattingConfirmationStore(isConfirmed: true),
            processorFactory: { token, _ in
                XCTAssertEqual(token, "token-123")
                return processor
            }
        )

        await viewModel.checkSetup()
        await viewModel.processNewHouses()

        XCTAssertTrue(processor.didProcess)
        XCTAssertTrue(viewModel.apifyReady)
        XCTAssertEqual(viewModel.lastSummary, ProcessingSummary(added: 2, existing: 1, unresolved: 0, failed: 0))
        XCTAssertTrue(viewModel.statusMessage.contains("Added 2"))
    }

    func testSetupRequiresVerifiedNotesFormattingBeforeProcessing() async {
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067",
                housesBody: "MLS 3260120",
                supportsListingWrites: true,
                listingWriteError: NotesServiceError.accessibilityPermissionRequired
            ),
            processorFactory: { _, _ in FakeProcessor(summary: ProcessingSummary()) }
        )

        await viewModel.checkSetup()

        XCTAssertFalse(viewModel.canProcess)
        XCTAssertFalse(viewModel.notesFormattingReady)
        XCTAssertTrue(viewModel.statusMessage.contains("Accessibility permission is required"))
    }

    func testSetupRequiresManualFormattingConfirmationBeforeProcessing() async {
        let confirmationStore = FakeFormattingConfirmationStore(isConfirmed: false)
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067",
                housesBody: "MLS 3260120",
                supportsListingWrites: true,
                listingWriteError: nil
            ),
            formattingConfirmationStore: confirmationStore,
            processorFactory: { _, _ in FakeProcessor(summary: ProcessingSummary()) }
        )

        await viewModel.checkSetup()

        XCTAssertFalse(viewModel.canProcess)
        XCTAssertTrue(viewModel.notesFormattingReady)
        XCTAssertFalse(viewModel.notesFormattingConfirmed)
        XCTAssertTrue(viewModel.statusMessage.contains("Confirm Notes formatting validation"))
    }

    func testManualFormattingConfirmationPersistsAndEnablesProcessingWhenSetupIsReady() async {
        let confirmationStore = FakeFormattingConfirmationStore(isConfirmed: false)
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067",
                housesBody: "MLS 3260120",
                supportsListingWrites: true,
                listingWriteError: nil
            ),
            formattingConfirmationStore: confirmationStore,
            processorFactory: { _, _ in FakeProcessor(summary: ProcessingSummary()) }
        )

        await viewModel.checkSetup()
        viewModel.setNotesFormattingConfirmed(true)

        XCTAssertTrue(viewModel.notesFormattingConfirmed)
        XCTAssertTrue(confirmationStore.isConfirmed)
        XCTAssertTrue(viewModel.canProcess)
    }

    func testProcessRequiresManualFormattingConfirmationWhenCalledDirectly() async {
        let processor = FakeProcessor(summary: ProcessingSummary(added: 1, existing: 0, unresolved: 0, failed: 0))
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: FakeSetupNotesService(
                newMLSBody: "3171067",
                housesBody: "",
                supportsListingWrites: true,
                listingWriteError: nil
            ),
            formattingConfirmationStore: FakeFormattingConfirmationStore(isConfirmed: false),
            processorFactory: { _, _ in processor }
        )

        await viewModel.checkSetup()
        await viewModel.processNewHouses()

        XCTAssertFalse(processor.didProcess)
        XCTAssertEqual(viewModel.statusMessage, "Confirm Notes formatting validation before processing.")
    }

    func testProcessReverifiesNotesFormattingBeforeApifyWork() async {
        let connectionTester = FakeConnectionTester()
        let processor = FakeProcessor(summary: ProcessingSummary(added: 1, existing: 0, unresolved: 0, failed: 0))
        let notesService = FakeSetupNotesService(
            newMLSBody: "3171067",
            housesBody: "",
            supportsListingWrites: true,
            listingWriteError: nil
        )
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: connectionTester,
            notesService: notesService,
            formattingConfirmationStore: FakeFormattingConfirmationStore(isConfirmed: true),
            processorFactory: { _, _ in processor }
        )

        await viewModel.checkSetup()
        notesService.listingWriteError = NotesServiceError.accessibilityPermissionRequired
        await viewModel.processNewHouses()

        XCTAssertEqual(connectionTester.testedTokens, ["token-123"])
        XCTAssertFalse(processor.didProcess)
        XCTAssertFalse(viewModel.notesFormattingReady)
        XCTAssertTrue(viewModel.statusMessage.contains("Accessibility permission is required"))
    }

    func testWriteValidationNoteClearsConfirmationUntilUserChecksIt() async {
        let confirmationStore = FakeFormattingConfirmationStore(isConfirmed: true)
        let notesService = FakeSetupNotesService(
            newMLSBody: "3171067",
            housesBody: "MLS 3260120",
            supportsListingWrites: true,
            listingWriteError: nil
        )
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: notesService,
            formattingConfirmationStore: confirmationStore,
            processorFactory: { _, _ in FakeProcessor(summary: ProcessingSummary()) }
        )

        await viewModel.writeValidationNote()

        XCTAssertTrue(notesService.didWriteFormattingValidationNote)
        XCTAssertFalse(viewModel.notesFormattingConfirmed)
        XCTAssertFalse(confirmationStore.isConfirmed)
        XCTAssertTrue(viewModel.statusMessage.contains("Validation note written"))
    }

    func testProcessingIsDisabledWhileValidationNoteIsBeingWritten() async {
        let validationStarted = expectation(description: "validation note write started")
        var finishValidationWrite: CheckedContinuation<Void, Never>?
        let processor = FakeProcessor(summary: ProcessingSummary(added: 1, existing: 0, unresolved: 0, failed: 0))
        let notesService = FakeSetupNotesService(
            newMLSBody: "3171067",
            housesBody: "MLS 3260120",
            supportsListingWrites: true,
            listingWriteError: nil,
            formattingValidationWriteDelay: {
                validationStarted.fulfill()
                await withCheckedContinuation { continuation in
                    finishValidationWrite = continuation
                }
            }
        )
        let viewModel = MainViewModel(
            credentialStore: FakeCredentialStore(token: "token-123"),
            connectionTester: FakeConnectionTester(),
            notesService: notesService,
            formattingConfirmationStore: FakeFormattingConfirmationStore(isConfirmed: true),
            processorFactory: { _, _ in processor }
        )

        await viewModel.checkSetup()
        let validationTask = Task { await viewModel.writeValidationNote() }
        await fulfillment(of: [validationStarted], timeout: 1.0)

        XCTAssertTrue(viewModel.isWorking)
        XCTAssertFalse(viewModel.canProcess)

        await viewModel.processNewHouses()

        XCTAssertFalse(processor.didProcess)

        finishValidationWrite?.resume()
        await validationTask.value
    }
}

private final class FakeCredentialStore: CredentialStoring {
    private let token: String?

    init(token: String?) {
        self.token = token
    }

    func saveToken(_ token: String) throws {}

    func readToken() throws -> String? {
        token
    }

    func deleteToken() throws {}

    func hasToken() throws -> Bool {
        token != nil
    }
}

private final class FakeConnectionTester: ApifyConnectionTesting, @unchecked Sendable {
    private(set) var testedTokens: [String] = []

    func testConnection(apiToken: String) async throws {
        testedTokens.append(apiToken)
    }
}

private final class FakeFormattingConfirmationStore: NotesFormattingConfirmationStoring {
    var isConfirmed: Bool

    init(isConfirmed: Bool) {
        self.isConfirmed = isConfirmed
    }
}

private final class FakeSetupNotesService: NotesChecking, @unchecked Sendable {
    private let newMLSBody: String
    private let housesBody: String
    var listingWriteError: Error?
    private let formattingValidationWriteError: Error?
    private let formattingValidationWriteDelay: (() async -> Void)?
    private(set) var didWriteFormattingValidationNote = false
    let supportsListingWrites: Bool

    init(
        newMLSBody: String,
        housesBody: String,
        supportsListingWrites: Bool,
        listingWriteError: Error?,
        formattingValidationWriteError: Error? = nil,
        formattingValidationWriteDelay: (() async -> Void)? = nil
    ) {
        self.newMLSBody = newMLSBody
        self.housesBody = housesBody
        self.supportsListingWrites = supportsListingWrites
        self.listingWriteError = listingWriteError
        self.formattingValidationWriteError = formattingValidationWriteError
        self.formattingValidationWriteDelay = formattingValidationWriteDelay
    }

    func checkRequiredNotes() async throws -> RequiredNotes {
        RequiredNotes(newMLSID: "new-id", housesID: "houses-id")
    }

    func readNewMLSBody() async throws -> String {
        newMLSBody
    }

    func readHousesBody() async throws -> String {
        housesBody
    }

    func verifyListingWriteSupport() async throws {
        if let listingWriteError {
            throw listingWriteError
        }
    }

    func writeFormattingValidationNote() async throws {
        didWriteFormattingValidationNote = true
        if let formattingValidationWriteDelay {
            await formattingValidationWriteDelay()
        }
        if let formattingValidationWriteError {
            throw formattingValidationWriteError
        }
    }

    func addListingsToTop(_ listings: [PropertyListing]) async throws {}

    func replaceNewMLSBody(_ body: String) async throws {}
}

private final class FakeProcessor: PropertyProcessing, @unchecked Sendable {
    private let summary: ProcessingSummary
    private(set) var didProcess = false

    init(summary: ProcessingSummary) {
        self.summary = summary
    }

    func process() async throws -> ProcessingSummary {
        didProcess = true
        return summary
    }
}

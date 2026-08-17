import Foundation
import SwiftUI

protocol NotesChecking: NotesServicing {
    var supportsListingWrites: Bool { get }
    func checkRequiredNotes() async throws -> RequiredNotes
    func verifyListingWriteSupport() async throws
    func writeFormattingValidationNote() async throws
}

extension NotesService: NotesChecking {}

protocol NotesFormattingConfirmationStoring: AnyObject {
    var isConfirmed: Bool { get set }
}

final class UserDefaultsNotesFormattingConfirmationStore: NotesFormattingConfirmationStoring {
    private let defaults: UserDefaults
    private let key = "notesFormattingValidationConfirmed"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isConfirmed: Bool {
        get { defaults.bool(forKey: key) }
        set { defaults.set(newValue, forKey: key) }
    }
}

@MainActor
final class MainViewModel: ObservableObject {
    @Published private(set) var hasToken = false
    @Published private(set) var apifyReady = false
    @Published private(set) var notesReady = false
    @Published private(set) var notesFormattingReady = false
    @Published private(set) var notesFormattingConfirmed: Bool
    @Published private(set) var newMLSCount = 0
    @Published private(set) var housesMLSCount = 0
    @Published private(set) var isCheckingSetup = false
    @Published private(set) var isProcessing = false
    @Published private(set) var isWritingValidationNote = false
    @Published private(set) var statusMessage = "Check setup to begin."
    @Published private(set) var lastSummary: ProcessingSummary?

    var canProcess: Bool {
        apifyReady && notesReady && notesFormattingReady && notesFormattingConfirmed && !isWorking
    }

    var isWorking: Bool {
        isCheckingSetup || isProcessing || isWritingValidationNote
    }

    private let credentialStore: CredentialStoring
    private let connectionTester: ApifyConnectionTesting
    private let notesService: NotesChecking
    private let formattingConfirmationStore: NotesFormattingConfirmationStoring
    private let processorFactory: (String, NotesServicing) -> PropertyProcessing

    init(
        credentialStore: CredentialStoring = KeychainService(),
        connectionTester: ApifyConnectionTesting = ApifyUserConnectionTester(),
        notesService: NotesChecking = NotesService(),
        formattingConfirmationStore: NotesFormattingConfirmationStoring = UserDefaultsNotesFormattingConfirmationStore(),
        processorFactory: @escaping (String, NotesServicing) -> PropertyProcessing = { token, notesService in
            PropertyProcessor(
                notesService: notesService,
                resolver: ApifyService(apiToken: token)
            )
        }
    ) {
        self.credentialStore = credentialStore
        self.connectionTester = connectionTester
        self.notesService = notesService
        self.formattingConfirmationStore = formattingConfirmationStore
        self.notesFormattingConfirmed = formattingConfirmationStore.isConfirmed
        self.processorFactory = processorFactory
    }

    func setNotesFormattingConfirmed(_ isConfirmed: Bool) {
        formattingConfirmationStore.isConfirmed = isConfirmed
        notesFormattingConfirmed = isConfirmed
        updateReadyMessageIfNeeded()
    }

    func writeValidationNote() async {
        guard !isWorking else { return }

        isWritingValidationNote = true
        defer { isWritingValidationNote = false }

        do {
            try await notesService.writeFormattingValidationNote()
            formattingConfirmationStore.isConfirmed = false
            notesFormattingConfirmed = false
            statusMessage = "Validation note written. Check it in Apple Notes, then enable Validation note checked."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func checkSetup() async {
        guard !isCheckingSetup else { return }

        isCheckingSetup = true
        defer { isCheckingSetup = false }

        var messages: [String] = []
        notesFormattingConfirmed = formattingConfirmationStore.isConfirmed

        do {
            try await notesService.verifyListingWriteSupport()
            notesFormattingReady = true
        } catch {
            notesFormattingReady = false
            messages.append(error.localizedDescription)
        }

        let token = storedToken()
        hasToken = token != nil
        apifyReady = false

        if let token {
            do {
                try await connectionTester.testConnection(apiToken: token)
                apifyReady = true
            } catch {
                messages.append(error.localizedDescription)
            }
        } else {
            messages.append("Apify token required.")
        }

        do {
            try await refreshNotesStatus()
        } catch {
            notesReady = false
            messages.append(error.localizedDescription)
        }

        if apifyReady && notesReady && notesFormattingReady && !notesFormattingConfirmed {
            messages.append("Confirm Notes formatting validation before processing.")
        }

        if apifyReady && notesReady && notesFormattingReady && notesFormattingConfirmed {
            statusMessage = "Ready. \(newMLSCount) MLS number\(newMLSCount == 1 ? "" : "s") waiting."
        } else {
            statusMessage = messages.joined(separator: " ")
        }
    }

    func processNewHouses() async {
        guard !isWorking else { return }

        guard let token = storedToken() else {
            hasToken = false
            apifyReady = false
            statusMessage = "Apify token required."
            return
        }

        guard notesService.supportsListingWrites else {
            notesFormattingReady = false
            statusMessage = NotesServiceError.nativeFormattingNotVerified.localizedDescription
            return
        }

        guard notesFormattingConfirmed else {
            statusMessage = "Confirm Notes formatting validation before processing."
            return
        }

        isProcessing = true
        defer { isProcessing = false }

        do {
            do {
                try await notesService.verifyListingWriteSupport()
                notesFormattingReady = true
            } catch {
                notesFormattingReady = false
                statusMessage = error.localizedDescription
                return
            }

            try await connectionTester.testConnection(apiToken: token)
            apifyReady = true
            try await refreshNotesStatus()
            let processor = processorFactory(token, notesService)
            let summary = try await processor.process()
            lastSummary = summary
            statusMessage = summaryText(summary)
            try await refreshNotesStatus()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func refreshNotesStatus() async throws {
        _ = try await notesService.checkRequiredNotes()
        let newMLSBody = try await notesService.readNewMLSBody()
        let housesBody = try await notesService.readHousesBody()

        newMLSCount = MLSParser.extractUniqueMLSNumbers(from: newMLSBody).count
        housesMLSCount = MLSParser.extractUniqueMLSNumbers(from: housesBody).count
        notesReady = true
    }

    private func storedToken() -> String? {
        do {
            let token = try credentialStore.readToken()?.trimmingCharacters(in: .whitespacesAndNewlines)
            return token?.isEmpty == false ? token : nil
        } catch {
            statusMessage = error.localizedDescription
            return nil
        }
    }

    private func summaryText(_ summary: ProcessingSummary) -> String {
        [
            "Added \(summary.added)",
            "already saved \(summary.existing)",
            "unresolved \(summary.unresolved)",
            "failed \(summary.failed)"
        ].joined(separator: ", ") + "."
    }

    private func updateReadyMessageIfNeeded() {
        guard apifyReady && notesReady && notesFormattingReady else { return }

        if notesFormattingConfirmed {
            statusMessage = "Ready. \(newMLSCount) MLS number\(newMLSCount == 1 ? "" : "s") waiting."
        } else {
            statusMessage = "Confirm Notes formatting validation before processing."
        }
    }
}

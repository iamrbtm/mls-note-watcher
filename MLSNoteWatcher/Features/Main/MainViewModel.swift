import Foundation
import SwiftUI

protocol NotesChecking: NotesServicing {
    var supportsListingWrites: Bool { get }
    func checkRequiredNotes() async throws -> RequiredNotes
    func verifyListingWriteSupport() async throws
}

extension NotesService: NotesChecking {}

@MainActor
final class MainViewModel: ObservableObject {
    @Published private(set) var hasToken = false
    @Published private(set) var apifyReady = false
    @Published private(set) var notesReady = false
    @Published private(set) var notesFormattingReady = false
    @Published private(set) var newMLSCount = 0
    @Published private(set) var housesMLSCount = 0
    @Published private(set) var isCheckingSetup = false
    @Published private(set) var isProcessing = false
    @Published private(set) var statusMessage = "Check setup to begin."
    @Published private(set) var lastSummary: ProcessingSummary?

    var canProcess: Bool {
        apifyReady && notesReady && notesFormattingReady && !isCheckingSetup && !isProcessing
    }

    var isWorking: Bool {
        isCheckingSetup || isProcessing
    }

    private let credentialStore: CredentialStoring
    private let connectionTester: ApifyConnectionTesting
    private let notesService: NotesChecking
    private let processorFactory: (String, NotesServicing) -> PropertyProcessing

    init(
        credentialStore: CredentialStoring = KeychainService(),
        connectionTester: ApifyConnectionTesting = ApifyUserConnectionTester(),
        notesService: NotesChecking = NotesService(),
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
        self.processorFactory = processorFactory
    }

    func checkSetup() async {
        guard !isCheckingSetup else { return }

        isCheckingSetup = true
        defer { isCheckingSetup = false }

        var messages: [String] = []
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

        if apifyReady && notesReady && notesFormattingReady {
            statusMessage = "Ready. \(newMLSCount) MLS number\(newMLSCount == 1 ? "" : "s") waiting."
        } else {
            statusMessage = messages.joined(separator: " ")
        }
    }

    func processNewHouses() async {
        guard !isProcessing else { return }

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

        isProcessing = true
        defer { isProcessing = false }

        do {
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
}

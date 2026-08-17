import Foundation

protocol NotesServicing: AnyObject, Sendable {
    func readNewMLSBody() async throws -> String
    func readHousesBody() async throws -> String
    func addListingsToTop(_ listings: [PropertyListing]) async throws
    func replaceNewMLSBody(_ body: String) async throws
}

protocol PropertyResolving: Sendable {
    func resolve(mlsNumber: String) async throws -> PropertyListing?
}

protocol PropertyProcessing: Sendable {
    func process() async throws -> ProcessingSummary
}

struct PropertyProcessor: PropertyProcessing, Sendable {
    let notesService: NotesServicing
    let resolver: PropertyResolving

    func process() async throws -> ProcessingSummary {
        let newMLSBody = try await notesService.readNewMLSBody()
        let housesBody = try await notesService.readHousesBody()
        let inputNumbers = MLSParser.extractUniqueMLSNumbers(from: newMLSBody)
        let partition = DuplicateDetector(existingHousesText: housesBody).partition(inputNumbers)

        var summary = ProcessingSummary(existing: partition.existing.count)
        var addedListings: [PropertyListing] = []
        var handled = partition.existing

        for mlsNumber in partition.new {
            do {
                if let listing = try await resolver.resolve(mlsNumber: mlsNumber) {
                    addedListings.append(listing)
                    handled.append(mlsNumber)
                    summary.added += 1
                } else {
                    summary.unresolved += 1
                }
            } catch {
                summary.failed += 1
            }
        }

        if !addedListings.isEmpty {
            try await notesService.addListingsToTop(addedListings)
        }

        if !handled.isEmpty {
            let cleanedBody = NotesTextTransformer.removeHandledMLSNumbers(from: newMLSBody, handled: handled)
            try await notesService.replaceNewMLSBody(cleanedBody)
        }

        return summary
    }
}

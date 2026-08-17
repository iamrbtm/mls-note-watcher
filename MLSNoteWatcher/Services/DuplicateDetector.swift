import Foundation

struct DuplicatePartition: Equatable {
    let existing: [String]
    let new: [String]
}

struct DuplicateDetector {
    private let existingMLSNumbers: Set<String>

    init(existingHousesText: String) {
        existingMLSNumbers = Set(MLSParser.extractUniqueMLSNumbers(from: existingHousesText))
    }

    func partition(_ inputMLSNumbers: [String]) -> DuplicatePartition {
        let uniqueInput = MLSParser.uniquePreservingOrder(inputMLSNumbers)
        var existing: [String] = []
        var new: [String] = []

        for mlsNumber in uniqueInput {
            if existingMLSNumbers.contains(mlsNumber) {
                existing.append(mlsNumber)
            } else {
                new.append(mlsNumber)
            }
        }

        return DuplicatePartition(existing: existing, new: new)
    }
}


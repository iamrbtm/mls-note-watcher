import Foundation

enum NotesTextTransformer {
    static func removeHandledMLSNumbers(from text: String, handled: [String]) -> String {
        let handledSet = Set(handled)
        let lines = text.components(separatedBy: .newlines)
        let remaining = lines.filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            return !(handledSet.contains(trimmed) || lineContainsOnlyMLSLabel(trimmed, handledSet: handledSet))
        }
        return remaining.joined(separator: "\n").trimmingCharacters(in: .newlines)
    }

    static func removePreviousNewMarkers(from text: String) -> String {
        text
            .replacingOccurrences(of: "🏠 NEW ", with: "🏠 ")
            .replacingOccurrences(of: "HOME NEW ", with: "HOME ")
    }

    private static func lineContainsOnlyMLSLabel(_ line: String, handledSet: Set<String>) -> Bool {
        guard line.localizedCaseInsensitiveContains("MLS") else {
            return false
        }
        let numbers = MLSParser.extractMLSNumbers(from: line)
        return numbers.count == 1 && handledSet.contains(numbers[0])
    }
}


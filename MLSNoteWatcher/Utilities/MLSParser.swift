import Foundation

enum MLSParser {
    private static let pattern = #"(?<![A-Za-z0-9$,.])\d{7}(?![A-Za-z0-9,])"#

    static func extractMLSNumbers(from text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }

        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let swiftRange = Range(match.range, in: text) else {
                return nil
            }
            return String(text[swiftRange])
        }
    }

    static func extractUniqueMLSNumbers(from text: String) -> [String] {
        uniquePreservingOrder(extractMLSNumbers(from: text))
    }

    static func uniquePreservingOrder(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []

        for value in values where !seen.contains(value) {
            seen.insert(value)
            result.append(value)
        }

        return result
    }
}


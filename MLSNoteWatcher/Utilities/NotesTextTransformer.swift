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

    static func previousNewMarkerRanges(in text: String) -> [NSRange] {
        let nsText = text as NSString
        let searchStart = bodyStartLocation(in: nsText)
        guard searchStart < nsText.length else { return [] }

        var ranges: [NSRange] = []
        var searchRange = NSRange(location: searchStart, length: nsText.length - searchStart)
        while searchRange.length > 0 {
            let markerRange = nsText.range(of: "🏠 NEW ", options: [], range: searchRange)
            guard markerRange.location != NSNotFound else { break }

            let prefixLength = ("🏠 " as NSString).length
            ranges.append(NSRange(location: markerRange.location + prefixLength, length: ("NEW " as NSString).length))

            let nextLocation = markerRange.location + markerRange.length
            searchRange = NSRange(location: nextLocation, length: nsText.length - nextLocation)
        }

        return ranges
    }

    private static func lineContainsOnlyMLSLabel(_ line: String, handledSet: Set<String>) -> Bool {
        guard line.localizedCaseInsensitiveContains("MLS") else {
            return false
        }
        let numbers = MLSParser.extractMLSNumbers(from: line)
        return numbers.count == 1 && handledSet.contains(numbers[0])
    }

    private static func bodyStartLocation(in nsText: NSString) -> Int {
        let newlineRange = nsText.range(of: "\n")
        return newlineRange.location == NSNotFound ? 0 : newlineRange.location + newlineRange.length
    }
}

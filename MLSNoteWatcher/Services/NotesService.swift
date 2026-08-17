import Foundation

struct RequiredNotes: Equatable {
    let newMLSID: String
    let housesID: String
}

struct AppleScriptCommand: Sendable {
    let script: String
    let testKey: String
}

enum NotesWritingMode: Sendable {
    case nativeFormattingRequired
    case nativeUIAutomation
    case htmlBodyFallback
}

protocol AppleScriptRunning: Sendable {
    func run(_ command: AppleScriptCommand) async throws -> String
}

struct NSAppleScriptRunner: AppleScriptRunning {
    func run(_ command: AppleScriptCommand) async throws -> String {
        guard let appleScript = NSAppleScript(source: command.script) else {
            throw NotesServiceError.appleScriptFailed("Could not compile AppleScript.")
        }

        var errorInfo: NSDictionary?
        let result = appleScript.executeAndReturnError(&errorInfo)

        if let errorInfo {
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown AppleScript error."
            throw NotesServiceError.appleScriptFailed(message)
        }

        return result.stringValue ?? ""
    }
}

enum NotesServiceError: Error, Equatable, LocalizedError {
    case noteNotFound(String)
    case ambiguousNoteTitle(String, Int)
    case appleScriptFailed(String)
    case accessibilityPermissionRequired
    case notesEditorUnavailable
    case nativeFormattingNotVerified

    var errorDescription: String? {
        switch self {
        case let .noteNotFound(title):
            return "Could not find a Notes note titled \"\(title)\"."
        case let .ambiguousNoteTitle(title, count):
            return "Found \(count) Notes notes titled \"\(title)\". Rename duplicates so exactly one remains."
        case let .appleScriptFailed(message):
            return "Notes automation failed: \(message)"
        case .accessibilityPermissionRequired:
            return "Accessibility permission is required so MLS Note Watcher can place native checklist items and hyperlinks in Apple Notes. Grant it in System Settings > Privacy & Security > Accessibility, then run Check Setup again."
        case .notesEditorUnavailable:
            return "Could not find the editable Apple Notes body area. Open Notes and try Check Setup again."
        case .nativeFormattingNotVerified:
            return "Native Apple Notes checklist and hyperlink formatting has not been verified yet. Listing writes are disabled to protect the shared note."
        }
    }
}

final class NotesService: NotesServicing {
    static let newMLSTitle = "NEW MLS Numbers"
    static let housesTitle = "Houses we like"
    static let formattingValidationTitle = "MLS Note Watcher Formatting Validation"

    private let scriptRunner: AppleScriptRunning
    private let writingMode: NotesWritingMode
    private let nativeWriter: NativeNotesWriting

    var supportsListingWrites: Bool {
        writingMode != .nativeFormattingRequired
    }

    init(
        scriptRunner: AppleScriptRunning = NSAppleScriptRunner(),
        writingMode: NotesWritingMode = .nativeUIAutomation,
        nativeWriter: NativeNotesWriting = AXNativeNotesWriter()
    ) {
        self.scriptRunner = scriptRunner
        self.writingMode = writingMode
        self.nativeWriter = nativeWriter
    }

    func verifyListingWriteSupport() async throws {
        switch writingMode {
        case .nativeFormattingRequired:
            throw NotesServiceError.nativeFormattingNotVerified
        case .nativeUIAutomation:
            try await nativeWriter.verifyWriteReadiness()
        case .htmlBodyFallback:
            return
        }
    }

    func checkRequiredNotes() async throws -> RequiredNotes {
        let newMLSID = try await findUniqueNoteID(titled: Self.newMLSTitle)
        let housesID = try await findUniqueNoteID(titled: Self.housesTitle)
        return RequiredNotes(newMLSID: newMLSID, housesID: housesID)
    }

    func readNewMLSBody() async throws -> String {
        let noteID = try await findUniqueNoteID(titled: Self.newMLSTitle)
        return try await readPlainText(noteID: noteID)
    }

    func readHousesBody() async throws -> String {
        let noteID = try await findUniqueNoteID(titled: Self.housesTitle)
        return try await readPlainText(noteID: noteID)
    }

    func addListingsToTop(_ listings: [PropertyListing]) async throws {
        guard !listings.isEmpty else { return }
        guard supportsListingWrites else {
            throw NotesServiceError.nativeFormattingNotVerified
        }

        if writingMode == .nativeUIAutomation {
            try await nativeWriter.prependListings(listings, toNoteTitled: Self.housesTitle)
            return
        }

        let noteID = try await findUniqueNoteID(titled: Self.housesTitle)
        let currentBody = try await readHTMLBody(noteID: noteID)
        let cleanedBody = NotesTextTransformer.removePreviousNewMarkers(from: currentBody)
        let newListingHTML = listings.map(noteHTML).joined(separator: "\n")
        let updatedBody = [newListingHTML, cleanedBody]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")

        try await setBody(noteID: noteID, html: updatedBody)
    }

    func writeFormattingValidationNote() async throws {
        switch writingMode {
        case .nativeFormattingRequired:
            throw NotesServiceError.nativeFormattingNotVerified
        case .nativeUIAutomation:
            try await nativeWriter.verifyWriteReadiness()
        case .htmlBodyFallback:
            break
        }

        let noteID = try await scriptRunner.run(.resetValidationNote(title: Self.formattingValidationTitle))
        let listing = Self.formattingValidationListing

        if writingMode == .nativeUIAutomation {
            try await nativeWriter.prependListings([listing], toNoteTitled: Self.formattingValidationTitle)
            return
        }

        let validationHTML = [
            "<div>\(htmlEscape(Self.formattingValidationTitle))</div>",
            noteHTML(for: listing)
        ].joined(separator: "\n")
        try await setBody(noteID: noteID, html: validationHTML)
    }

    func replaceNewMLSBody(_ body: String) async throws {
        let noteID = try await findUniqueNoteID(titled: Self.newMLSTitle)
        let html = body
            .components(separatedBy: .newlines)
            .map { "<div>\(htmlEscape($0))</div>" }
            .joined(separator: "\n")
        try await setBody(noteID: noteID, html: html)
    }

    private func findUniqueNoteID(titled title: String) async throws -> String {
        let output = try await scriptRunner.run(.findNoteIDs(title: title))
        let ids = output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if ids.isEmpty {
            throw NotesServiceError.noteNotFound(title)
        }

        if ids.count > 1 {
            throw NotesServiceError.ambiguousNoteTitle(title, ids.count)
        }

        return ids[0]
    }

    private func readPlainText(noteID: String) async throws -> String {
        try await scriptRunner.run(.plainText(noteID: noteID))
    }

    private func readHTMLBody(noteID: String) async throws -> String {
        try await scriptRunner.run(.body(noteID: noteID))
    }

    private func setBody(noteID: String, html: String) async throws {
        _ = try await scriptRunner.run(.setBody(noteID: noteID, html: html))
    }

    private func noteHTML(for listing: PropertyListing) -> String {
        let plainText = ListingFormatter.notePlainText(for: listing, includeNewMarker: true)
        let lines = plainText.components(separatedBy: .newlines)
        let title = lines.first.map(htmlEscape) ?? "MLS \(htmlEscape(listing.mlsNumber))"
        let detailLines = lines.dropFirst()
        let details = detailLines.map { line -> String in
            if MLSParser.extractMLSNumbers(from: line).contains(listing.mlsNumber) {
                return """
                <div><a href="\(htmlAttributeEscape(listing.realtracsURL.absoluteString))">\(htmlEscape(line))</a></div>
                """
            }
            return "<div>\(htmlEscape(line))</div>"
        }.joined(separator: "\n")

        return """
        <div>\(title)</div>
        \(details)
        """
    }

    private func htmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    private func htmlAttributeEscape(_ value: String) -> String {
        htmlEscape(value).replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static var formattingValidationListing: PropertyListing {
        PropertyListing(
            mlsNumber: "3260120",
            listingID: "7353146",
            address: "2789 Highway 12 N",
            city: "Chapmansboro",
            state: "TN",
            postalCode: "37035",
            listPrice: Decimal(349900),
            bedrooms: Decimal(4),
            bathrooms: Decimal(3),
            realtracsURL: URL(string: "https://www.realtracs.com/listings/7353146")!
        )
    }
}

private extension AppleScriptCommand {
    static func resetValidationNote(title: String) -> AppleScriptCommand {
        let titleLiteral = appleScriptLiteral(title)
        let bodyLiteral = appleScriptLiteral("<div>\(title)</div>")
        return AppleScriptCommand(
            script: """
            tell application "Notes"
                set matches to {}
                repeat with candidateNote in notes
                    if (name of candidateNote as text) is \(titleLiteral) then
                        set end of matches to candidateNote
                    end if
                end repeat
                if (count of matches) is greater than 1 then error "Found more than one Notes note titled \(title)."
                if (count of matches) is 0 then
                    set targetFolder to missing value
                    repeat with candidateAccount in accounts
                        repeat with candidateFolder in folders of candidateAccount
                            if (name of candidateFolder as text) is "Notes" then
                                set targetFolder to candidateFolder
                                exit repeat
                            end if
                        end repeat
                        if targetFolder is not missing value then exit repeat
                    end repeat
                    if targetFolder is missing value then error "Could not find a Notes folder named Notes."
                    set validationNote to make new note at targetFolder with properties {name:\(titleLiteral), body:\(bodyLiteral)}
                else
                    set validationNote to item 1 of matches
                    set body of validationNote to \(bodyLiteral)
                end if
                show validationNote
                activate
                return id of validationNote as text
            end tell
            """,
            testKey: "resetValidationNote:\(title)"
        )
    }

    static func findNoteIDs(title: String) -> AppleScriptCommand {
        let titleLiteral = appleScriptLiteral(title)
        return AppleScriptCommand(
            script: """
            tell application "Notes"
                set foundIDs to ""
                repeat with candidateNote in notes
                    if (name of candidateNote as text) is \(titleLiteral) then
                        set foundIDs to foundIDs & (id of candidateNote as text) & linefeed
                    end if
                end repeat
                return foundIDs
            end tell
            """,
            testKey: "findNoteIDs:\(title)"
        )
    }

    static func plainText(noteID: String) -> AppleScriptCommand {
        let noteIDLiteral = appleScriptLiteral(noteID)
        return AppleScriptCommand(
            script: noteLookupScript(noteIDLiteral: noteIDLiteral, property: "plaintext"),
            testKey: "plainText:\(noteID)"
        )
    }

    static func body(noteID: String) -> AppleScriptCommand {
        let noteIDLiteral = appleScriptLiteral(noteID)
        return AppleScriptCommand(
            script: noteLookupScript(noteIDLiteral: noteIDLiteral, property: "body"),
            testKey: "body:\(noteID)"
        )
    }

    static func setBody(noteID: String, html: String) -> AppleScriptCommand {
        let noteIDLiteral = appleScriptLiteral(noteID)
        let htmlLiteral = appleScriptLiteral(html)
        return AppleScriptCommand(
            script: """
            tell application "Notes"
                repeat with candidateNote in notes
                    if (id of candidateNote as text) is \(noteIDLiteral) then
                        set body of candidateNote to \(htmlLiteral)
                        return "ok"
                    end if
                end repeat
                error "Note not found for id \(noteID)."
            end tell
            """,
            testKey: "setBody:\(noteID):\(html)"
        )
    }

    private static func noteLookupScript(noteIDLiteral: String, property: String) -> String {
        """
        tell application "Notes"
            repeat with candidateNote in notes
                if (id of candidateNote as text) is \(noteIDLiteral) then
                    return \(property) of candidateNote as text
                end if
            end repeat
            error "Note not found."
        end tell
        """
    }

    private static func appleScriptLiteral(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\""))\""
    }
}

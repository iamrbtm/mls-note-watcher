import AppKit
import ApplicationServices
import Foundation

protocol NativeNotesWriting: Sendable {
    func verifyWriteReadiness() async throws
    func prependListings(_ listings: [PropertyListing], toNoteTitled title: String) async throws
}

protocol AccessibilityTrustChecking: Sendable {
    func isProcessTrusted(requestPrompt: Bool) -> Bool
}

struct SystemAccessibilityTrustChecker: AccessibilityTrustChecking {
    func isProcessTrusted(requestPrompt: Bool) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": requestPrompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}

final class AXNativeNotesWriter: NativeNotesWriting, @unchecked Sendable {
    private let scriptRunner: AppleScriptRunning
    private let accessibilityTrustChecker: AccessibilityTrustChecking
    private let delay: (TimeInterval) async -> Void

    init(
        scriptRunner: AppleScriptRunning = NSAppleScriptRunner(),
        accessibilityTrustChecker: AccessibilityTrustChecking = SystemAccessibilityTrustChecker(),
        delay: @escaping (TimeInterval) async -> Void = { seconds in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        }
    ) {
        self.scriptRunner = scriptRunner
        self.accessibilityTrustChecker = accessibilityTrustChecker
        self.delay = delay
    }

    func verifyWriteReadiness() async throws {
        guard accessibilityTrustChecker.isProcessTrusted(requestPrompt: false) else {
            _ = accessibilityTrustChecker.isProcessTrusted(requestPrompt: true)
            throw NotesServiceError.accessibilityPermissionRequired
        }
    }

    func prependListings(_ listings: [PropertyListing], toNoteTitled title: String) async throws {
        guard !listings.isEmpty else { return }
        try await verifyWriteReadiness()
        _ = try await scriptRunner.run(.showUniqueNote(title: title))
        await delay(1.0)

        let textArea = try notesBodyTextArea()
        try await removePreviousNewMarkers(in: textArea)
        for listing in listings.reversed() {
            try await insertListing(listing, into: textArea)
        }
    }

    private func removePreviousNewMarkers(in textArea: AXUIElement) async throws {
        guard let value = attribute(textArea, kAXValueAttribute) as? String else {
            throw NotesServiceError.notesEditorUnavailable
        }

        for range in NotesTextTransformer.previousNewMarkerRanges(in: value).reversed() {
            try setSelectedRange(location: range.location, length: range.length, in: textArea)
            pressDelete()
            await delay(0.1)
        }
    }

    private func insertListing(_ listing: PropertyListing, into textArea: AXUIElement) async throws {
        let lines = ListingFormatter.notePlainText(for: listing, includeNewMarker: true)
            .components(separatedBy: .newlines)
        guard let titleLine = lines.first else { return }
        let mlsLine = "MLS \(listing.mlsNumber)"
        let detailLines = lines.dropFirst().filter { $0 != mlsLine }

        try focus(textArea)
        try setInsertionAfterTitleLine(in: textArea)
        try await pressNotesMenuItem(menuName: "Format", itemName: "Checklist")
        paste(titleLine)
        pressReturn()
        try await pressNotesMenuItem(menuName: "Format", itemName: "Checklist")
        paste(mlsLine)
        try selectFirstOccurrence(of: mlsLine, in: textArea)
        pressKey(keyCode: 9, flags: .maskCommand)
        await delay(0.5)
        try setFirstLinkField(to: listing.realtracsURL.absoluteString)
        pressReturn()
        await delay(0.2)
        try setInsertionAfterFirstOccurrence(of: mlsLine, in: textArea)

        if detailLines.isEmpty {
            paste("\n\n")
        } else {
            paste("\n" + detailLines.joined(separator: "\n") + "\n\n")
        }
    }

    private func notesBodyTextArea() throws -> AXUIElement {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Notes").first else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let windows = attribute(appElement, kAXWindowsAttribute) as? [AXUIElement],
              let window = windows.first,
              let textArea = findElement(in: window, where: { element in
                  (attribute(element, kAXRoleAttribute) as? String) == kAXTextAreaRole as String
                      && (attribute(element, kAXIdentifierAttribute) as? String) == "Note Body Text View"
              }) ?? findElement(in: window, where: { (attribute($0, kAXRoleAttribute) as? String) == kAXTextAreaRole as String }) else {
            throw NotesServiceError.notesEditorUnavailable
        }

        return textArea
    }

    private func focus(_ element: AXUIElement) throws {
        let result = AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        guard result == .success else {
            throw NotesServiceError.notesEditorUnavailable
        }
    }

    private func setInsertionAfterTitleLine(in textArea: AXUIElement) throws {
        guard let value = attribute(textArea, kAXValueAttribute) as? String else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let nsValue = value as NSString
        let newlineRange = nsValue.range(of: "\n")
        let insertion = newlineRange.location == NSNotFound ? nsValue.length : newlineRange.location + newlineRange.length
        try setSelectedRange(location: insertion, length: 0, in: textArea)
    }

    private func selectFirstOccurrence(of text: String, in textArea: AXUIElement) throws {
        guard let value = attribute(textArea, kAXValueAttribute) as? String else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let range = (value as NSString).range(of: text)
        guard range.location != NSNotFound else {
            throw NotesServiceError.notesEditorUnavailable
        }

        try setSelectedRange(location: range.location, length: range.length, in: textArea)
    }

    private func setInsertionAfterFirstOccurrence(of text: String, in textArea: AXUIElement) throws {
        guard let value = attribute(textArea, kAXValueAttribute) as? String else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let range = (value as NSString).range(of: text)
        guard range.location != NSNotFound else {
            throw NotesServiceError.notesEditorUnavailable
        }

        try setSelectedRange(location: range.location + range.length, length: 0, in: textArea)
    }

    private func setSelectedRange(location: Int, length: Int, in textArea: AXUIElement) throws {
        var range = CFRange(location: location, length: length)
        guard let value = AXValueCreate(.cfRange, &range) else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let result = AXUIElementSetAttributeValue(textArea, kAXSelectedTextRangeAttribute as CFString, value)
        guard result == .success else {
            throw NotesServiceError.notesEditorUnavailable
        }
    }

    private func pressNotesMenuItem(menuName: String, itemName: String) async throws {
        _ = try await scriptRunner.run(.clickNotesMenuItem(menuName: menuName, itemName: itemName))
        await delay(0.15)
    }

    private func setFirstLinkField(to url: String) throws {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Notes").first else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let windows = attribute(appElement, kAXWindowsAttribute) as? [AXUIElement],
              let window = windows.first,
              let sheets = attribute(window, "AXSheets") as? [AXUIElement],
              let sheet = sheets.first,
              let linkField = textFields(in: sheet).first(where: { (attribute($0, kAXValueAttribute) as? String)?.isEmpty ?? true }) else {
            throw NotesServiceError.notesEditorUnavailable
        }

        let result = AXUIElementSetAttributeValue(linkField, kAXValueAttribute as CFString, url as CFString)
        guard result == .success else {
            throw NotesServiceError.notesEditorUnavailable
        }
    }

    private func paste(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        pressKey(keyCode: 9, flags: .maskCommand)
    }

    private func pressReturn() {
        pressKey(keyCode: 36, flags: [])
    }

    private func pressDelete() {
        pressKey(keyCode: 51, flags: [])
    }

    private func pressKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyDown?.flags = flags
        keyUp?.flags = flags
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private func textFields(in element: AXUIElement) -> [AXUIElement] {
        var fields: [AXUIElement] = []
        if (attribute(element, kAXRoleAttribute) as? String) == kAXTextFieldRole as String {
            fields.append(element)
        }

        for child in children(of: element) {
            fields.append(contentsOf: textFields(in: child))
        }

        return fields
    }

    private func findElement(in element: AXUIElement, where predicate: (AXUIElement) -> Bool) -> AXUIElement? {
        if predicate(element) {
            return element
        }

        for child in children(of: element) {
            if let found = findElement(in: child, where: predicate) {
                return found
            }
        }

        return nil
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value
    }
}

extension AppleScriptCommand {
    static func showUniqueNote(title: String) -> AppleScriptCommand {
        let titleLiteral = appleScriptLiteral(title)
        return AppleScriptCommand(
            script: """
            tell application "Notes"
                set matches to {}
                repeat with candidateNote in notes
                    if (name of candidateNote as text) is \(titleLiteral) then
                        set end of matches to candidateNote
                    end if
                end repeat
                if (count of matches) is 0 then error "Could not find a Notes note titled \(title)."
                if (count of matches) is greater than 1 then error "Found more than one Notes note titled \(title)."
                show item 1 of matches
                activate
                return id of item 1 of matches as text
            end tell
            """,
            testKey: "showUniqueNote:\(title)"
        )
    }

    static func clickNotesMenuItem(menuName: String, itemName: String) -> AppleScriptCommand {
        let menuLiteral = appleScriptLiteral(menuName)
        let itemLiteral = appleScriptLiteral(itemName)
        return AppleScriptCommand(
            script: """
            tell application "System Events"
                tell process "Notes"
                    set frontmost to true
                    click menu item \(itemLiteral) of menu \(menuLiteral) of menu bar 1
                    return "ok"
                end tell
            end tell
            """,
            testKey: "clickNotesMenuItem:\(menuName):\(itemName)"
        )
    }

    private static func appleScriptLiteral(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\""))\""
    }
}

import XCTest
@testable import MLSNoteWatcher

final class NotesNativeUIWriterTests: XCTestCase {
    func testVerifyWriteReadinessRequestsAccessibilityPromptWhenUntrusted() async {
        let trustChecker = FakeAccessibilityTrustChecker(isTrusted: false)
        let writer = AXNativeNotesWriter(accessibilityTrustChecker: trustChecker)

        do {
            try await writer.verifyWriteReadiness()
            XCTFail("Expected Accessibility permission error")
        } catch NotesServiceError.accessibilityPermissionRequired {
            XCTAssertEqual(trustChecker.requestPromptValues, [false, true])
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testVerifyWriteReadinessDoesNotRequestPromptWhenTrusted() async throws {
        let trustChecker = FakeAccessibilityTrustChecker(isTrusted: true)
        let writer = AXNativeNotesWriter(accessibilityTrustChecker: trustChecker)

        try await writer.verifyWriteReadiness()

        XCTAssertEqual(trustChecker.requestPromptValues, [false])
    }
}

private final class FakeAccessibilityTrustChecker: AccessibilityTrustChecking, @unchecked Sendable {
    private let isTrusted: Bool
    private(set) var requestPromptValues: [Bool] = []

    init(isTrusted: Bool) {
        self.isTrusted = isTrusted
    }

    func isProcessTrusted(requestPrompt: Bool) -> Bool {
        requestPromptValues.append(requestPrompt)
        return isTrusted
    }
}

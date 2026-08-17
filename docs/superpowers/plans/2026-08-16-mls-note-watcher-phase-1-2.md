# MLS Note Watcher Phase 1-2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Create the native macOS Xcode scaffold and tested core domain logic for MLS Note Watcher.

**Architecture:** Start with a minimal SwiftUI app target and XCTest target. Put pure behavior in small model, service, and utility files so future Apify, Keychain, and Apple Notes integrations can be attached behind protocols.

**Tech Stack:** Swift, SwiftUI, Foundation, XCTest, Xcode macOS app target.

## Global Constraints

- Build only from `/Users/rbtm2006/Documents/Projects/mls-note-watcher`.
- Do not reuse any previous Python implementation.
- Do not use Python, Flask, Node.js, Electron, Docker, browser automation, Google scraping, Safari scraping, background daemons, or a local web server.
- Do not hard-code or commit Apify API tokens.
- Do not touch the real shared Apple Notes during automated tests.

---

### Task 1: Xcode Scaffold

**Files:**
- Create: `MLSNoteWatcher.xcodeproj/project.pbxproj`
- Create: `MLSNoteWatcher/Info.plist`
- Create: `MLSNoteWatcher/App/MLSNoteWatcherApp.swift`
- Create: `MLSNoteWatcher/Features/Main/MainView.swift`
- Create: `.gitignore`

**Interfaces:**
- Produces: macOS app target named `MLS Note Watcher`
- Produces: test target named `MLSNoteWatcherTests`

- [x] **Step 1: Create the Xcode project and minimal SwiftUI app**
- [x] **Step 2: Add `NSAppleEventsUsageDescription` to `Info.plist`**
- [x] **Step 3: Add `.gitignore` for Xcode, build output, and secrets**
- [x] **Step 4: Verify command-line build reaches compilation**

### Task 2: Core Behavior Tests

**Files:**
- Create: `MLSNoteWatcherTests/MLSParserTests.swift`
- Create: `MLSNoteWatcherTests/DuplicateDetectionTests.swift`
- Create: `MLSNoteWatcherTests/ApifyDecodingTests.swift`
- Create: `MLSNoteWatcherTests/FormattingTests.swift`
- Create: `MLSNoteWatcherTests/NotesTransformationTests.swift`
- Create: `MLSNoteWatcherTests/PropertyProcessorTests.swift`

**Interfaces:**
- Consumes: empty app module
- Produces: failing tests for parser, formatter, decoder, transformer, duplicate detector, and processor

- [x] **Step 1: Write failing tests before production code**
- [x] **Step 2: Run `xcodebuild test` with local DerivedData**
- [x] **Step 3: Confirm red failure is missing production symbols**

### Task 3: Core Implementation

**Files:**
- Create: `MLSNoteWatcher/Models/PropertyListing.swift`
- Create: `MLSNoteWatcher/Models/ProcessingSummary.swift`
- Create: `MLSNoteWatcher/Utilities/MLSParser.swift`
- Create: `MLSNoteWatcher/Utilities/ListingFormatter.swift`
- Create: `MLSNoteWatcher/Utilities/NotesTextTransformer.swift`
- Create: `MLSNoteWatcher/Services/DuplicateDetector.swift`
- Create: `MLSNoteWatcher/Services/ApifyListingDecoder.swift`
- Create: `MLSNoteWatcher/Services/PropertyProcessor.swift`

**Interfaces:**
- Produces: `PropertyListing`
- Produces: `ProcessingSummary`
- Produces: `MLSParser.extractMLSNumbers(from:)`
- Produces: `MLSParser.extractUniqueMLSNumbers(from:)`
- Produces: `DuplicateDetector.partition(_:)`
- Produces: `ApifyListingDecoder.decodeExactListing(from:mlsNumber:)`
- Produces: `NotesTextTransformer.removeHandledMLSNumbers(from:handled:)`
- Produces: `PropertyProcessor.process()`

- [x] **Step 1: Implement the minimum code to satisfy the failing tests**
- [x] **Step 2: Run tests with `CODE_SIGNING_ALLOWED=NO`**
- [x] **Step 3: Confirm tests pass**

### Task 4: Documentation

**Files:**
- Create: `README.md`
- Create: `docs/superpowers/specs/2026-08-16-mls-note-watcher-design.md`
- Create: `docs/superpowers/plans/2026-08-16-mls-note-watcher-phase-1-2.md`

**Interfaces:**
- Produces: setup/status documentation and phase handoff.

- [x] **Step 1: Document current status and commands**
- [x] **Step 2: Document pending production integrations**
- [x] **Step 3: Keep manual Apple Notes write validation as a future phase gate**

## Verification

Run:

```bash
xcodebuild test -project MLSNoteWatcher.xcodeproj -scheme "MLS Note Watcher" -destination "platform=macOS" -derivedDataPath ./DerivedData CODE_SIGNING_ALLOWED=NO
```

Expected: `** TEST SUCCEEDED **`


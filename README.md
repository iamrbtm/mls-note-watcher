# MLS Note Watcher

MLS Note Watcher is a native macOS SwiftUI utility for processing Realtracs MLS numbers stored in Apple Notes.

The intended workflow is:

1. Add MLS numbers to an Apple Note named `NEW MLS Numbers`.
2. Open MLS Note Watcher.
3. Click `Process New Houses`.
4. The app resolves new listings through the Apify Realtracs actor.
5. Resolved houses are inserted at the top of `Houses we like`.
6. Handled MLS numbers are removed from `NEW MLS Numbers`; unresolved numbers remain.

## Current Status

Implemented and covered by XCTest:

- MLS number parsing and duplicate detection
- listing formatting and optional field omission
- Apify REST client for `getdataforme/realtracs-discovery-parser-spider`
- exact MLS match validation and Realtracs listing URL validation
- Keychain-backed Apify token storage
- Settings screen for save/test/remove token
- Apple Notes exact-title lookup/read/write through supported Apple Events
- processing orchestration and input cleanup rules
- main SwiftUI setup check and processing workflow
- native Apple Notes UI automation path for inserting checklist listings and applying Realtracs links
- setup gate that requires Accessibility permission before enabling listing writes

Remaining production gate:

- a controlled end-to-end run against the real `Houses we like` note after confirming the app has Apple Notes automation and Accessibility permissions. See `docs/notes-automation.md`.

## Requirements

- macOS 15 or newer deployment target; developed on macOS 26.6.1
- Xcode 26.5 or newer
- Apple Notes with notes titled exactly:
  - `NEW MLS Numbers`
  - `Houses we like`
- Apify account and API token
- Apify actor: `getdataforme/realtracs-discovery-parser-spider`
- Accessibility permission for MLS Note Watcher in macOS Privacy & Security settings

## Development

Open the project:

```bash
open MLSNoteWatcher.xcodeproj
```

Build from the command line:

```bash
xcodebuild build -project MLSNoteWatcher.xcodeproj -scheme "MLS Note Watcher" -destination "platform=macOS" -derivedDataPath ./DerivedData CODE_SIGNING_ALLOWED=NO
```

Run tests from the command line:

```bash
xcodebuild test -project MLSNoteWatcher.xcodeproj -scheme "MLS Note Watcher" -destination "platform=macOS" -derivedDataPath ./DerivedData CODE_SIGNING_ALLOWED=NO
```

In this Codex sandbox, the test command requires unsandboxed execution because macOS XCTest needs access to `testmanagerd`.

## First-Time Setup

1. Build/open the application.
2. Add the Apify token in Settings.
3. Grant Apple Notes automation permission when macOS prompts.
4. Run `Check Setup`; if macOS prompts for Accessibility, enable MLS Note Watcher in System Settings > Privacy & Security > Accessibility.
5. Confirm the two required notes exist uniquely.
6. Run `Check Setup` again and confirm all setup rows pass.
7. Click `Write Validation Note`.
8. Confirm the `MLS Note Watcher Formatting Validation` note formatting in Apple Notes, then enable `Validation note checked`.
9. Add a test MLS number to `NEW MLS Numbers`.
10. Click `Process New Houses`.

The app will not process unless the required notes are uniquely identifiable and an Apify token is stored.

The app uses native Apple Notes UI automation for listing writes. It refuses to process if Accessibility permission is missing, because that permission is required to place the cursor in the Notes body without rewriting the whole note.

The app also refuses to process until `Validation note checked` is enabled. Click `Write Validation Note`, then use the confirmation only after visually confirming the generated validation note has a native Apple Notes checklist row and the visible MLS number opens the direct Realtracs URL.

## Expected Notes Entry

The target Notes entry format is:

```text
🏠 NEW 2789 Highway 12 N - Chapmansboro
MLS 3260120
$349,900
4 bed / 3 bath
```

The target production format requires the first line to be a native Apple Notes checklist item and the visible `MLS 3260120` text to link to the direct Realtracs listing URL.

The supported-AppleScript implementation still includes an HTML-body fallback for isolated testing only. The production path uses native Notes UI automation because supported AppleScript HTML writes do not preserve enough evidence for native checklist items and hidden hyperlinks.

## Troubleshooting

- Apple Notes permission denied: grant automation permission for MLS Note Watcher in macOS Privacy & Security settings, then run `Check Setup` again.
- Accessibility permission denied: `Check Setup` should trigger the macOS prompt. Enable MLS Note Watcher in System Settings > Privacy & Security > Accessibility, quit and reopen the app, then run `Check Setup` again.
- Formatting confirmation required: click `Write Validation Note`, visually confirm the validation note checklist/link behavior in Apple Notes, then enable `Validation note checked`.
- Duplicate validation note: keep only one note titled `MLS Note Watcher Formatting Validation`, then click `Write Validation Note` again.
- Duplicate note names: rename duplicates so exactly one note is named `NEW MLS Numbers` and exactly one note is named `Houses we like`.
- Missing Apify token: open Settings, save the token, and use `Test Connection`.
- Apify authentication failure: update the token in Settings.
- Unresolved MLS: the app leaves unresolved MLS numbers in `NEW MLS Numbers`.
- Network failure: failed MLS numbers remain in `NEW MLS Numbers`.
- Hyperlink/checklist validation failure: stop processing and validate against a temporary note before retrying the real shared note.
- `Notes formatting` says `Verification required` after `Check Setup`: this is not an Apify-token problem. It means the app could not verify the native Notes write path, most commonly because Accessibility permission is missing.

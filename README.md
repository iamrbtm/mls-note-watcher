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
- runtime safety gate that disables listing writes until native Notes formatting is verified

Remaining production gate:

- Apple Notes native checklist entries and text-range Realtracs hyperlinks are not yet proven with supported Apple Events. See `docs/notes-automation.md`.

## Requirements

- macOS 15 or newer deployment target; developed on macOS 26.6.1
- Xcode 26.5 or newer
- Apple Notes with notes titled exactly:
  - `NEW MLS Numbers`
  - `Houses we like`
- Apify account and API token
- Apify actor: `getdataforme/realtracs-discovery-parser-spider`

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
4. Confirm the two required notes exist uniquely.
5. Run `Check Setup`.
6. Add a test MLS number to `NEW MLS Numbers`.
7. Click `Process New Houses`.

The app will not process unless the required notes are uniquely identifiable and an Apify token is stored.

The app also disables listing writes until native Apple Notes checklist and hyperlink formatting is verified. This prevents accidental HTML-body rewrites of the real shared `Houses we like` note.

## Expected Notes Entry

The target Notes entry format is:

```text
🏠 NEW 2789 Highway 12 N - Chapmansboro
MLS 3260120
$349,900
4 bed / 3 bath
```

The target production format requires the first line to be a native Apple Notes checklist item and the visible `MLS 3260120` text to link to the direct Realtracs listing URL.

The current supported-AppleScript implementation includes an HTML-body fallback for isolated testing only. The temporary-note spike showed that Apple Notes did not preserve `href` in returned note HTML and did not convert HTML lists into native checklist items. The default app configuration refuses listing writes until the native checklist/link formatting gate is resolved.

## Troubleshooting

- Apple Notes permission denied: grant automation permission for MLS Note Watcher in macOS Privacy & Security settings, then run `Check Setup` again.
- Duplicate note names: rename duplicates so exactly one note is named `NEW MLS Numbers` and exactly one note is named `Houses we like`.
- Missing Apify token: open Settings, save the token, and use `Test Connection`.
- Apify authentication failure: update the token in Settings.
- Unresolved MLS: the app leaves unresolved MLS numbers in `NEW MLS Numbers`.
- Network failure: failed MLS numbers remain in `NEW MLS Numbers`.
- Hyperlink/checklist validation failure: do not run against the real shared note until the native Notes formatting gate in `docs/notes-automation.md` is resolved.
- `Notes formatting` says `Verification required` after `Check Setup`: this is the current production safety gate, not an Apify-token problem. The app has proven it can find/read the required Notes, but it has not proven native Apple Notes checklist items plus hidden Realtracs hyperlinks. Processing remains disabled to avoid rewriting `Houses we like` with degraded formatting.

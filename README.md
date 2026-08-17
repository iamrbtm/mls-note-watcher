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

This repository currently contains the initial native Xcode scaffold and tested core domain logic:

- MLS number parsing
- duplicate detection
- listing formatting
- Apify response decoding for exact MLS matches
- pure text transformations for cleanup
- processor orchestration with fake Notes and resolver dependencies

The production Apify client, Keychain storage, Apple Notes automation, and full SwiftUI workflow are intentionally still pending. Apple Notes rich text/checklist writing must be validated against a temporary test note before production writes are implemented.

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

Pending implementation:

1. Build/open the application.
2. Add the Apify token in Settings.
3. Grant Apple Notes automation permission when macOS prompts.
4. Confirm the two required notes exist uniquely.
5. Run `Check Setup`.
6. Add a test MLS number to `NEW MLS Numbers`.
7. Click `Process New Houses`.

## Expected Notes Entry

The target Notes entry format is:

```text
🏠 NEW 2789 Highway 12 N - Chapmansboro
MLS 3260120
$349,900
4 bed / 3 bath
```

In production, the first line must be a native Apple Notes checklist item and the visible `MLS 3260120` text must link to the direct Realtracs listing URL.

## Troubleshooting

Pending production UI should distinguish:

- Apple Notes permission denied
- duplicate note names
- missing Apify token
- Apify authentication failure
- unresolved MLS numbers
- network failure
- Realtracs hyperlink validation failure


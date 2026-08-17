# MLS Note Watcher - Native macOS Application

You are building a new application from scratch.

## Critical starting instruction

The project directory is:

`/Users/rbtm2006/Documents/Projects/mls-note-watcher`

Start from the contents of that directory only.

This is a **brand-new implementation**. Do not locate, import, copy, reuse, translate, or depend upon any previous Python MLS Note Watcher implementation.

Do not attempt to recover an earlier implementation from Downloads, Application Support, Git history, previous repositories, caches, or other directories.

Build only the application described in this specification.

---

# 1. Project goal

Build a small native macOS application that helps process Realtracs MLS numbers stored in Apple Notes.

The application is for personal use on a Mac running:

**macOS 26.6.1 (25G76)**

The user and his mother are searching for houses.

The mother primarily uses an iPad and is not comfortable with complicated technology.

Apple Notes is therefore intentionally being used as the shared user interface.

The mother does **not** need this Mac application.

The Mac application processes MLS numbers and updates a shared Apple Note. The mother's iPad receives the changes automatically through iCloud Notes synchronization.

The final workflow should be:

1. User adds one or more MLS numbers to an Apple Note named `NEW MLS Numbers`.
2. User opens this native Mac application.
3. User clicks `Process New Houses`.
4. Application reads MLS numbers from `NEW MLS Numbers`.
5. Application skips duplicates.
6. Application obtains Realtracs listing information using the Apify Realtracs scraper described below.
7. Application inserts successfully resolved properties into the Apple Note `Houses we like`.
8. Application removes successfully handled MLS numbers from `NEW MLS Numbers`.
9. Unresolved MLS numbers remain in `NEW MLS Numbers`.
10. Application shows a clear processing summary.

There is **no background processing**.

---

# 2. Technology requirements

Build a real native macOS application.

Required technologies:

- Swift
- SwiftUI
- Foundation
- URLSession for HTTP communication
- macOS Keychain for storing the Apify API token
- supported macOS Apple Events / AppleScript / Scripting Bridge mechanisms for Apple Notes automation
- XCTest or Swift Testing for automated tests

Prefer Apple frameworks over third-party dependencies.

Avoid third-party packages unless there is a strong technical justification.

Do not use:

- Python
- Flask
- Node.js
- Electron
- Docker
- LaunchAgents
- launchd
- login items
- cron
- polling services
- background daemons
- Playwright
- Selenium
- Chromium automation
- Google scraping
- Google Search as a resolver
- Safari as the primary MLS resolver
- a local web server
- a browser-based UI
- SQLite or another database unless later proven absolutely necessary

This application should be a normal `.app` bundle that the user can place in `/Applications`.

---

# 3. Application identity

Use a sensible application name:

**MLS Note Watcher**

Suggested bundle identifier:

`com.jeremyguill.MLSNoteWatcher`

The application is currently intended for personal installation rather than Mac App Store distribution.

Do not introduce App Store-specific complexity unless it is necessary for the required functionality.

---

# 4. User interface

Create a small, clean SwiftUI macOS window.

The application should feel like a simple utility rather than a large application.

Suggested initial layout:

```
┌──────────────────────────────────────────────┐
│ 🏠 MLS Note Watcher                          │
│                                              │
│ NEW MLS Numbers                              │
│ 4 MLS numbers waiting                        │
│                                              │
│ Houses we like                               │
│ 27 properties currently listed               │
│                                              │
│        [ Process New Houses ]                 │
│                                              │
│ Last Result                                  │
│ ✓ 3 added                                    │
│ ↷ 1 duplicate                                │
│ ⚠ 1 unresolved                               │
└──────────────────────────────────────────────┘
```

The exact appearance can be polished, but do not overbuild the interface.

Required UI functionality:

- Display whether both required Apple Notes can be found.
- Display the approximate number of MLS numbers waiting.
- `Process New Houses` button.
- Disable the button while processing.
- Show processing progress.
- Show individual MLS results while processing when practical.
- Show final counts:
  - Added
  - Already existed / duplicate
  - Unresolved
  - Failed
- Settings button or Settings scene for Apify configuration.
- Optional buttons:
  - `Open NEW MLS Numbers`
  - `Open Houses we like`

Keep the app easy to understand without documentation.

---

# 5. Apple Notes

There are exactly two important notes.

Their titles are:

`NEW MLS Numbers`

and

`Houses we like`

Treat these names as exact defaults.

Do not silently select a note if more than one note has the same title.

For each required note:

- zero matches = configuration error
- one match = valid
- more than one match = ambiguity error

Explain the problem clearly in the UI.

Do not modify a note if the application cannot identify it unambiguously.

---

# 6. Notes permissions

The application will require permission to automate Apple Notes.

Use supported macOS Apple Events mechanisms.

Include an appropriate `NSAppleEventsUsageDescription` explaining why MLS Note Watcher needs Apple Notes access.

The application must detect permission failures and show the user useful instructions instead of crashing.

Do not require Accessibility permission unless empirical testing proves it is absolutely necessary.

Prefer direct Apple Events / scripting interfaces over UI scripting.

---

# 7. IMPORTANT: validate Apple Notes formatting before implementing production writes

Apple Notes rich text and checklist formatting is one of the highest-risk parts of this project.

Before implementing writes to the real `Houses we like` note, experimentally determine the safest supported way on this Mac to:

- read existing note content
- insert new rich text
- preserve existing formatting
- preserve existing checklist checked/unchecked state
- create an actual Notes checklist item
- create a hyperlink on only the MLS text
- optionally color the word `NEW` blue
- remove an old `NEW` marker without damaging the rest of an entry

Do not test destructive operations against the user's real shared note.

Create a temporary test note such as:

`MLS Note Watcher Test`

Use that test note to validate formatting behavior.

After the mechanism is proven, encode that behavior into `NotesService`.

Do not use undocumented/private Apple frameworks.

If Apple Notes scripting cannot safely create native checklist entries directly, investigate the smallest supported fallback.

If UI scripting becomes necessary:

1. isolate it entirely inside `NotesService`
2. document why it is necessary
3. request Accessibility permission only then
4. never rewrite the complete note using UI automation when a smaller edit is possible

Preservation of existing checked checklist items is more important than the blue `NEW` color.

---

# 8. NEW MLS Numbers note input

The input note contains new MLS numbers waiting to be processed.

Examples:

```
3171067
3260120
3302264
```

The parser should tolerate reasonable surrounding whitespace and ordinary text.

Extract MLS-looking numeric identifiers.

Do not treat dollar amounts, ZIP codes, or unrelated numbers as MLS entries when they can reasonably be distinguished.

Keep the parser simple and deterministic.

Normalize MLS numbers as strings.

Remove duplicate MLS numbers within the input note before performing network requests.

Example:

```
3171067
3171067
3260120
```

should result in only two MLS lookups.

---

# 9. Duplicate handling

The MLS number is the canonical duplicate identifier.

Before querying Apify, compare every input MLS number against:

1. all other MLS numbers in `NEW MLS Numbers`
2. all MLS numbers already present in `Houses we like`

If an MLS number is already present anywhere in `Houses we like`, do not call Apify for it again.

This remains true even if that property's checklist item is checked/completed.

A checked property is still considered previously processed.

Example:

`MLS 3171067`

already exists in `Houses we like`.

If `3171067` is later pasted into `NEW MLS Numbers`, the application should:

- identify it as an existing property
- make no Apify request
- remove that MLS number from the input note
- report it as a duplicate/already processed

Never resurrect a previously completed listing.

---

# 10. Realtracs lookup architecture

Do not scrape Google.

Do not scrape Realtracs directly from this application unless later required as an explicitly approved fallback.

Use the existing Apify Actor:

**Actor:**

`getdataforme/realtracs-discovery-parser-spider`

Before implementing the API client, inspect the Actor's current official Apify documentation and current input/output schema.

Do not blindly assume an old API schema.

The expected general process is:

Given:

`3171067`

construct the Realtracs search URL:

`https://www.realtracs.com/listings/search?mlsNumbers=3171067`

Submit that URL to the Apify Realtracs Actor.

The actor's input has previously been documented approximately as:

```json
{
  "Urls": [
    "https://www.realtracs.com/listings/search?mlsNumbers=3171067"
  ]
}
```

VERIFY the current input property names and casing against the Actor documentation before implementation.

Use Apify's normal REST API from Swift.

Do **not** embed or run an MCP client merely to call this Actor.

MCP is not needed inside this native application.

Use the documented Apify synchronous Actor/dataset REST mechanism if appropriate.

---

# 11. Apify credentials

The user will provide an Apify API token.

Never:

- hard-code the token
- commit it to Git
- place it in source code
- place it in an ordinary plaintext configuration file
- write it to logs

Store the token in macOS Keychain.

Provide a Settings screen where the user can:

- enter/update the Apify API token
- test the token/connection
- remove the token

The token input should use secure text entry.

Create a small `KeychainService` abstraction.

---

# 12. Apify result validation

Do not automatically trust the first returned result.

For an input MLS number:

`3171067`

only accept a property whose returned MLS number matches exactly:

`3171067`

If Apify returns multiple properties:

- search for an exact MLS match
- ignore unrelated results

If there is no exact match:

- classify that MLS as unresolved
- leave it in `NEW MLS Numbers`

The application must never attach the wrong house to an MLS number.

Correctness is more important than automatically resolving every listing.

---

# 13. Property model

Create a strongly typed Swift model, approximately:

```swift
struct PropertyListing: Identifiable, Equatable {
    let mlsNumber: String
    let listingID: String?
    let address: String?
    let city: String?
    let state: String?
    let postalCode: String?
    let listPrice: Decimal?
    let bedrooms: Decimal?
    let bathrooms: Decimal?
    let realtracsURL: URL
}
```

Adjust types to match the actual current Apify response.

Use Decodable DTOs separately from the internal domain model if that keeps the code cleaner.

Do not make every part of the application depend directly upon Apify JSON field names.

---

# 14. Required Realtracs URL

The most important returned field is the direct Realtracs listing URL.

It should resemble:

`https://www.realtracs.com/listings/7353146`

Validate that:

- scheme is HTTPS
- hostname belongs to `realtracs.com`
- URL represents an appropriate Realtracs listing link

Do not place arbitrary third-party URLs into the shared note.

---

# 15. Houses we like output format

Every successfully resolved property becomes one Apple Notes checklist entry.

The desired visual format is:

```
☐ 🏠 NEW 2789 Highway 12 N - Chapmansboro
   MLS 3260120
   $349,900
   4 bed / 3 bath
```

The square above represents an actual native Apple Notes checklist control, not a Unicode square character.

Requirements:

### First line

Actual Apple Notes checklist item.

Contents:

`🏠 NEW <street address> - <city>`

Example:

`🏠 NEW 2789 Highway 12 N - Chapmansboro`

Do not add a Maps hyperlink.

The Realtracs application already provides mapping information.

### NEW marker

`NEW` should preferably:

- be bold
- be blue

Blue is a visual enhancement.

If applying blue text risks breaking native checklist state, hyperlinks, note formatting, or text preservation, use bold `NEW` without color.

Functionality beats color.

### MLS line

Example:

`MLS 3260120`

The visible text itself must be a hyperlink to the direct Realtracs listing URL.

Example destination:

`https://www.realtracs.com/listings/7353146`

The hyperlink should encompass the useful MLS text, not expose the raw URL.

The reason this matters is that tapping the Realtracs HTTPS link from the mother's iPad opens the installed Realtracs application.

### Price

If available:

`$349,900`

Format prices appropriately for US currency with no unnecessary cents.

If price is unavailable, omit the entire price line.

Do NOT write:

- `N/A`
- `Unknown`
- `Price unavailable`
- `$0`

### Beds and baths

If both exist:

`4 bed / 3 bath`

Use sensible singular/plural grammar if easy to implement.

If only one exists, display only the known value.

Examples:

`4 bed`

or:

`3 bath`

If neither exists, omit the line.

Do not invent missing data.

---

# 16. New entries go to the top

Newly resolved houses must appear at the top of `Houses we like`.

Do not append them to the bottom.

When multiple houses are added in one batch, preserve a deterministic order.

Prefer the same order in which they appeared in `NEW MLS Numbers`.

---

# 17. NEW lifecycle

Only the most recently added batch should carry the `NEW` marker.

When a processing run successfully adds at least one new house:

1. remove the `NEW` marker from previously existing listings
2. preserve all other content and formatting
3. preserve checklist checked/unchecked states
4. insert the new batch with `NEW`

If a processing run adds zero new properties, do not unnecessarily remove the existing `NEW` markers.

This prevents an accidental empty click from clearing them.

---

# 18. Successful input cleanup

After processing, remove from `NEW MLS Numbers`:

- successfully added MLS numbers
- MLS numbers that were already in `Houses we like`
- repeated duplicates of those handled MLS numbers

Leave unresolved MLS numbers in the note.

Example input:

```
3171067
3260120
9999999
```

Suppose:

- 3171067 added
- 3260120 already exists
- 9999999 cannot be resolved

After processing, `NEW MLS Numbers` should contain:

```
9999999
```

Preserve unrelated user text whenever reasonably possible.

Do not simply blank the entire note and reconstruct it unless tests prove that is safe and appropriate.

---

# 19. Existing results must remain stable

This is an ingestion tool, not a listing-status monitoring system.

Once a property is in `Houses we like`, do not automatically:

- remove it because it goes off market
- change its price
- change beds/baths
- modify its status
- uncheck it
- re-add it

The user and his mother control the checklist manually.

The app only processes newly supplied MLS numbers.

---

# 20. Processing behavior

`Process New Houses` should run an explicit processing operation.

Suggested phases:

1. Validate configuration.
2. Find the two Apple Notes.
3. Read input MLS numbers.
4. Parse existing MLS numbers.
5. Deduplicate input.
6. Classify existing duplicates.
7. Resolve new MLS numbers through Apify.
8. Validate exact MLS matches.
9. Prepare all changes in memory.
10. Only after preparation succeeds, modify Notes.
11. Remove previous NEW markers if a new batch will be added.
12. Add new checklist entries.
13. Remove successfully handled MLS entries from inbox.
14. Present summary.

Do as much validation as possible before changing Notes.

Avoid leaving the two notes halfway modified if an error occurs.

---

# 21. Processing concurrency

Do not hammer Apify unnecessarily.

A small amount of concurrency is acceptable, but this is a human-scale house search, not a crawler.

Prefer simplicity.

Processing a handful of MLS numbers sequentially is completely acceptable.

Do not optimize prematurely.

---

# 22. Error handling

Differentiate errors clearly.

Possible outcomes include:

### Added

Property successfully resolved and added.

### Existing

Property was already in `Houses we like`.

### Unresolved

No exact MLS result was returned.

Keep MLS number in the input note.

### Network failure

Apify or the internet could not be reached.

Keep MLS number in the input note.

### API authentication failure

Explain that the Apify token needs attention.

Do not remove the MLS number.

### Apple Notes failure

Do not continue making changes if Notes cannot be safely accessed.

### Ambiguous note title

Do not modify either candidate note.

Tell the user exactly what needs to be corrected.

---

# 23. Logging

Use Apple's unified logging through `Logger`.

Log useful diagnostic events.

Never log:

- Apify API tokens
- Keychain secrets

Avoid logging unnecessarily sensitive note contents.

Log MLS numbers only where useful for troubleshooting.

---

# 24. Architecture

Use small, testable components.

A suggested structure is:

```
MLSNoteWatcher/
├── App/
│   ├── MLSNoteWatcherApp.swift
│   └── AppState.swift
│
├── Features/
│   ├── Main/
│   │   ├── MainView.swift
│   │   └── MainViewModel.swift
│   │
│   └── Settings/
│       ├── SettingsView.swift
│       └── SettingsViewModel.swift
│
├── Models/
│   ├── PropertyListing.swift
│   ├── ProcessingResult.swift
│   └── ProcessingSummary.swift
│
├── Services/
│   ├── NotesService.swift
│   ├── ApifyService.swift
│   ├── KeychainService.swift
│   └── PropertyProcessor.swift
│
└── Utilities/
    ├── MLSParser.swift
    └── Formatters.swift

MLSNoteWatcherTests/
├── MLSParserTests.swift
├── DuplicateDetectionTests.swift
├── ApifyDecodingTests.swift
├── PropertyProcessorTests.swift
├── FormattingTests.swift
└── NotesTransformationTests.swift
```

You may modify this structure if there is a clear architectural reason, but keep files focused.

Do not create a giant `Manager.swift` containing the whole application.

---

# 25. Protocols and testability

Use protocols where they provide useful dependency boundaries, especially:

```swift
protocol NotesServicing
protocol PropertyResolving
protocol CredentialStoring
```

This should allow `PropertyProcessor` to be tested without:

- touching real Apple Notes
- calling the real Apify API
- accessing the real Keychain

Do not add protocols merely for ceremony.

---

# 26. Testing requirements

Use test-driven development for important behavior.

At minimum, automated tests must cover:

### MLS parsing

- one MLS number
- multiple MLS numbers
- surrounding whitespace
- duplicate numbers
- unrelated text
- malformed values

### Duplicate detection

- duplicate within input
- listing already in Houses note
- checked existing listing still counts
- multiple duplicates

### Apify response decoding

Use committed JSON fixtures with fabricated/example data.

Test:

- complete result
- missing price
- missing beds
- missing baths
- missing optional address component
- multiple returned properties
- exact MLS selection
- no exact MLS match
- malformed URL
- unexpected JSON

### Formatting

Test:

- full listing
- missing price
- missing beds
- missing baths
- singular bed/bath
- proper currency formatting

### Processing

Use mocks/fakes.

Test:

- success
- existing duplicate
- unresolved MLS
- network failure
- mixed batch
- input cleanup rules
- NEW lifecycle rules

### Notes transformation

Test transformations independently wherever possible.

Never require the real shared `Houses we like` note for automated unit tests.

---

# 27. Manual integration test mode

Provide a developer/manual integration test process.

Use a temporary Apple Note rather than the real shared note.

The integration test must prove:

- app can obtain Notes permission
- app can find a note
- app can read body content
- app can create a native checklist item
- app can create the Realtracs hyperlink
- app preserves checked items
- app can remove the NEW marker safely
- rich formatting is preserved

Document these steps.

---

# 28. Build configuration

Create a normal Xcode project.

The project must build from the command line using `xcodebuild`.

Use an appropriate modern macOS deployment target compatible with macOS 26.6.1.

Do not require iOS.

Do not build an iPad application.

The mother consumes only the shared Notes output on iPad.

---

# 29. Git hygiene

Start with a clean Git repository.

Create an appropriate `.gitignore` for:

- Xcode user state
- DerivedData
- local secrets
- API credentials
- generated build output

Never commit the Apify token.

Make clear, focused commits during development.

Do not commit temporary Notes test data.

---

# 30. Documentation

Create a useful `README.md`.

It must include:

## What the app does

Brief overview.

## Requirements

- supported macOS version
- Apple Notes
- Apify account/token
- Realtracs behavior

## First-time setup

Exact user instructions.

Include:

1. Build/open application.
2. Add Apify token in Settings.
3. Grant Apple Notes automation permission.
4. Confirm notes named:
   - `NEW MLS Numbers`
   - `Houses we like`
5. Run configuration/connection check.
6. Add test MLS number.
7. Click Process.

## Expected output

Show an example Notes entry.

## Troubleshooting

Cover:

- Apple Notes permission denied
- duplicate note names
- Apify authentication failure
- unresolved MLS
- network failure
- hyperlink not opening Realtracs

## Development

Document:

- opening Xcode project
- building
- running tests
- command-line build/test commands

---

# 31. First-run experience

On initial launch, if configuration is incomplete, show a simple setup state.

Example:

```
MLS Note Watcher needs two things before processing houses:

✓ Apple Notes found
⚠ Apify API token required

[ Open Settings ]
```

Do not crash or display low-level errors.

---

# 32. Configuration health check

Provide a `Check Setup` button.

It should test:

- `NEW MLS Numbers` exists uniquely
- `Houses we like` exists uniquely
- Notes can be read
- Apify token exists
- Apify API authentication works

Do not modify the user's real Notes merely to run the setup check.

A separate explicit developer integration test can test writes against a temporary note.

---

# 33. Do not build these features

This scope restriction is important.

Do NOT implement:

- scheduled processing
- note monitoring
- automatic timers
- LaunchAgent installation
- start-at-login
- menu-bar-only app
- notifications
- Zillow integration
- Realtor.com integration
- Maps integration
- price tracking
- listing status tracking
- house photos
- favorites database
- local database
- cloud synchronization
- user accounts
- multi-user configuration
- iOS companion app
- website
- analytics
- Google Search fallback
- Safari scraping
- Playwright
- Selenium
- AI/LLM property analysis
- mortgage calculations

Only build what is specified here.

---

# 34. Safety rules

The shared `Houses we like` note is real user data.

Treat destructive edits carefully.

Before first production use:

1. prove transformations against a test note
2. create focused tests
3. ensure existing checklist state survives
4. ensure existing hyperlinks survive
5. ensure only intended MLS entries change

When uncertain, fail without modifying Notes.

A false negative is acceptable.

Corrupting the shared note is not.

---

# 35. Implementation workflow

Follow this order.

## Phase 1 - Project setup

Create:

- Xcode macOS SwiftUI application
- directory structure
- test target
- `.gitignore`
- README skeleton

Verify:

```bash
xcodebuild
```

works.

Commit.

## Phase 2 - Domain model and parser

Implement:

- property models
- MLS parsing
- duplicate logic
- formatting

Write tests first.

Commit.

## Phase 3 - Apify investigation

Before writing the production API client:

1. inspect the current official Apify Actor documentation
2. confirm current input schema
3. confirm current output schema
4. confirm correct REST endpoint
5. make one manual API request using a test MLS
6. save a sanitized response fixture
7. document what was learned

Do not commit the API token.

Commit documentation/fixtures.

## Phase 4 - Apify service

Implement:

- URLSession client
- request construction
- response decoding
- exact MLS validation
- Realtracs URL validation
- typed errors

Write tests.

Commit.

## Phase 5 - Keychain

Implement secure Apify token storage.

Write appropriate tests where feasible.

Commit.

## Phase 6 - Apple Notes research spike

Inspect the Notes scripting capabilities available on this exact Mac.

Create a temporary test note.

Prove:

- read
- rich-text write
- hyperlink
- native checklist
- preservation of checked state

Document results in:

`docs/notes-automation.md`

Do not touch the production shared note during the spike.

Commit.

## Phase 7 - NotesService

Implement the proven mechanism.

Add tests around all pure transformations.

Commit.

## Phase 8 - PropertyProcessor

Connect:

- parser
- duplicates
- Apify
- Notes
- cleanup
- NEW lifecycle

Use dependency injection and fakes.

Write comprehensive tests.

Commit.

## Phase 9 - SwiftUI

Build the small utility interface.

Connect processing state and Settings.

Commit.

## Phase 10 - integration verification

Run all tests.

Run a temporary-note integration test.

Verify the Apify integration.

Only after those pass, perform a controlled test against the real notes with one MLS number supplied by the user.

---

# 36. Completion criteria

Do not claim the project is complete until all of these are true:

- application builds successfully
- automated tests pass
- Apify integration works
- token is stored in Keychain
- no secrets exist in Git
- Apple Notes can be read
- native checklist entries work
- existing checked states are preserved
- Realtracs MLS hyperlink works
- duplicate logic works
- handled MLS numbers are removed from input
- unresolved MLS numbers remain
- optional missing fields are omitted
- newest successful batch receives NEW
- previous NEW markers are safely removed
- application has no background daemon
- application does not depend on Python
- application does not depend on Safari or Google
- README contains exact installation/setup instructions

At completion, provide:

1. concise implementation summary
2. test results
3. build command and result
4. final project file tree
5. exact steps for the user to install/run the `.app`
6. exact steps to configure the Apify token
7. any macOS permission steps required
8. any known limitations

If a requirement cannot be implemented safely with public macOS APIs, stop and explain the technical limitation before replacing it with a materially different design.

Do not silently change the requirements.
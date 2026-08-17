# Apple Notes Automation

Research date: 2026-08-17.

## Supported AppleScript Surface

The Notes scripting dictionary exposes accounts, folders, and notes. A note exposes:

- `name`
- `id`
- `body` as HTML
- `plaintext` as read-only text
- `container`

The dictionary does not expose a checklist creation command or a rich-text selection API for applying a hyperlink to only a text range.

## Temporary Note Spike

A unique temporary note was created in `folder "Notes" of account "iCloud"` using AppleScript:

```text
MLS Note Watcher Test 2026-08-17 0004
```

Confirmed:

- Notes can be enumerated by exact title.
- Note `id`, `body`, and `plaintext` can be read.
- Note `body` can be set with HTML.
- A temporary note can be created without touching `NEW MLS Numbers` or `Houses we like`.

Observed limitations:

- `default folder` was not scriptable on this Mac (`-1728`), so the spike targeted the iCloud `Notes` folder explicitly.
- Writing `<a href="...">MLS 3171067</a>` returned underlined visible text in `body`, but the returned HTML did not preserve the `href`.
- Writing `<ul><li>Checklist candidate</li></ul>` produced a normal list, not a native Apple Notes checklist item.

## Current Production Implementation

`NotesService` uses supported Apple Events for:

- exact-title lookup of `NEW MLS Numbers`
- exact-title lookup of `Houses we like`
- zero-match and duplicate-title rejection
- reading note plaintext for parsing
- reading note HTML for existing output content
- writing note HTML after the target note is uniquely identified, only when `NotesWritingMode.htmlBodyFallback` is explicitly selected

The implementation intentionally does not silently claim native checklist support. The default production path is `NotesWritingMode.nativeUIAutomation`, which requires Accessibility readiness plus manual validation-note confirmation before listing writes. `NotesWritingMode.nativeFormattingRequired` remains available as a safety mode that refuses listing writes with `NotesServiceError.nativeFormattingNotVerified`. The HTML writer can prepend formatted listing content and include an anchor in the source HTML, but it is an isolated fallback path for testing or explicit user acceptance, not the production default.

## Remaining Production Gate

The master prompt requires all of these before real shared-note production use:

- actual Apple Notes checklist items
- preserved existing checked state
- visible `MLS <number>` text linked to the Realtracs listing URL
- existing rich formatting and links preserved

Those are not exposed by the supported Notes AppleScript dictionary. To satisfy the exact requirement, the next investigation must either:

1. prove a supported Apple Events or Scripting Bridge mechanism that creates native checklist entries and text-range hyperlinks, or
2. add an isolated Accessibility/UI-scripting path inside `NotesService`, document why it is necessary, request Accessibility permission, and validate against a temporary note before touching the real shared note.

Do not run the HTML fallback against the real `Houses we like` note as the final production mechanism unless the user explicitly accepts HTML-body formatting as a fallback.

## Accessibility/UI Scripting Spike

Additional spike date: 2026-08-17.

Confirmed:

- `System Events` reports `UI elements enabled` as `true` on this Mac.
- Notes exposes `Format > Checklist` through the menu bar.
- Notes exposes `Edit > Add Link...` through the menu bar.
- UI scripting can create and edit uniquely named temporary notes without touching the production notes.

Temporary notes used:

- `MLS Note Watcher Test 2026-08-17 0004`
- `MLS Note Watcher UI Test 2026-08-17 0019`
- `MLS Note Watcher Link Dialog Test 2026-08-17 0020`
- `MLS Note Watcher CmdK Link Test 2026-08-17 0021`
- `MLS Note Watcher Focus Probe 2026-08-17 0022`
- `MLS Note Watcher Paste Probe 2026-08-17 0023`
- `MLS Note Watcher HTML Paste Test 2026-08-17 0027`
- `MLS Note Watcher UI New Note HTML Test 2026-08-17 0029`
- `MLS Note Watcher UI Checklist Test 2026-08-17 0030`
- `MLS Note Watcher RTF Link Test 2026-08-17 0034`
- `MLS Note Watcher Formatting Validation 2026-08-17 1045`

Observed limitations:

- Notes exposes menu bar items through Accessibility, but reported zero Accessibility windows in this shell-driven session. The editor view was not addressable as a normal window/control tree.
- Raw `System Events` `keystroke` input did not preserve the house emoji; future UI scripts should paste Unicode text through the pasteboard instead of typing it.
- `Format > Checklist` produced list-like HTML when read through the Notes `body` property. The `body` representation alone is not enough evidence that the item is a native checklist with preserved checked state.
- `Edit > Add Link...` and `Command-K` attempts did not produce an `href` in the returned Notes `body`; focus/selection did not land reliably in the editor.
- A focus probe showed keystrokes can land in the active note body, but AppleScript-created notes do not reliably focus the desired editing position.
- Creating a new note through `File > New Note` gave more reliable editor focus than `make new note` plus `show`.
- Pasting a rich HTML payload through the macOS pasteboard into a UI-created note produced underlined `MLS 3260120`, but the Notes `body` still did not expose an `href`.
- A read-only scan of the local Notes database files found the temporary note title and MLS text, but did not find the Realtracs URL. This is evidence against treating the underlined text as a verified working link.
- Pasting RTF generated from `NSAttributedString` with a native `.link` attribute preserved Unicode text correctly, but still did not expose an `href` in Notes `body` and did not leave the Realtracs URL visible in a read-only database string scan.
- A visible UI scripting validation created `MLS Note Watcher Formatting Validation 2026-08-17 1045`, used `Format > Checklist` for the house line, and used `Command-K` for `MLS 3260120`. AppleScript readback showed the house line as `<ul><li>...</li></ul>`, but the MLS line returned as plain `<div>MLS 3260120<br></div>` with no `href`. A read-only scan of the Notes store found the temporary note title and MLS text, but did not find `https://www.realtracs.com/listings/7353146`.
- User visual validation confirmed that `MLS 3260120` in `MLS Note Watcher Formatting Validation 2026-08-17 1045` opened/showed the expected Realtracs link despite the URL not appearing in AppleScript `body` readback or plain database strings.
- A body-position probe showed that using only keyboard navigation (`Command-Up`, then Down Arrow) can insert text into the note title and rename the note. Do not use that as the production insertion method.
- A Swift Accessibility probe found the Notes editor as an `AXTextArea` with identifier `Note Body Text View`. Setting `AXSelectedTextRange` to the character after the first newline and then pasting with System Events inserted text into the note body after the title without renaming the note.
- Earlier temporary validation notes were deleted from active folders after testing; deleted copies may remain in Notes' `Recently Deleted` folder. The newest validation/probe notes from this run may still be visible and can be deleted manually after verification.

Implemented production path:

1. `NotesService` defaults to `NotesWritingMode.nativeUIAutomation`.
2. `AXNativeNotesWriter` verifies Accessibility permission, opens the exact target note through Notes Apple Events, targets the `AXTextArea`, removes previous `NEW ` marker text by selecting only the marker ranges and pressing Delete, places the insertion point after the note title, inserts a native checklist line, and applies the Realtracs URL through Notes' own Add Link UI.
3. `Write Validation Note` resets or creates the dedicated `MLS Note Watcher Formatting Validation` note, writes the known sample MLS `3260120` through the same native UI path, and clears the persisted confirmation.
4. The SwiftUI workflow requires the persisted `Validation note checked` confirmation before processing live notes, because Notes does not expose enough rich formatting state for a reliable automated checklist assertion.
5. The HTML-body writer remains available only as an explicit fallback mode for isolated testing.

Next validation path:

1. Run `Check Setup` from the built app and confirm `Notes formatting` reports `Write enabled`; if Accessibility permission is missing, the app now requests the macOS prompt before failing that row.
2. Click `Write Validation Note`.
3. Visually confirm the generated validation note has a native checklist item. The earlier validation note, `MLS Note Watcher Formatting Validation 2026-08-17 1045`, was user-confirmed to open the direct Realtracs URL from the visible `MLS 3260120` text.
4. Enable `Validation note checked` in the app.
5. Run one controlled end-to-end pass with a known test MLS number in `NEW MLS Numbers`.
6. Visually confirm the inserted real-note entry is below the note title and is a native checklist item.
7. Confirm older entries no longer show `NEW`, and existing checked/unchecked items plus existing links in `Houses we like` remain intact.

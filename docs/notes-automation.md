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

The implementation intentionally does not silently claim native checklist support. The default `NotesWritingMode.nativeFormattingRequired` refuses listing writes with `NotesServiceError.nativeFormattingNotVerified`. The HTML writer can prepend formatted listing content and include an anchor in the source HTML, but it is an isolated fallback path for testing or explicit user acceptance, not the production default.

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

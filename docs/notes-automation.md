# Apple Notes Automation

Production Apple Notes writes are intentionally not implemented yet.

Before writing to the real `Houses we like` note, validate against a temporary note named:

```text
MLS Note Watcher Test
```

The spike must prove:

1. Apple Events permission can be requested and failure can be reported cleanly.
2. Notes can be found by exact title and duplicate titles are treated as ambiguous.
3. Note body content can be read.
4. A native Notes checklist item can be created or a supported fallback is documented.
5. The visible `MLS <number>` text can be hyperlinked to a direct Realtracs HTTPS listing URL.
6. Existing checked checklist items remain checked.
7. Existing hyperlinks and rich formatting survive.
8. Old `NEW` markers can be removed without rewriting unrelated note content.

Do not use the real shared notes for destructive testing.


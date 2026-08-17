# MLS Note Watcher Design

## Goal

Build a small native macOS SwiftUI utility that reads MLS numbers from the Apple Note `NEW MLS Numbers`, resolves new Realtracs listings through Apify, and safely writes resolved houses to the Apple Note `Houses we like`.

## Scope

The app is explicit-run only. It does not monitor Notes, install LaunchAgents, run background jobs, scrape Google, scrape Safari, use a browser UI, or maintain a database.

## Architecture

The implementation is split into small testable units:

- `MLSParser` extracts seven-digit MLS-looking identifiers while ignoring common non-MLS numbers.
- `DuplicateDetector` compares unique input MLS numbers against all MLS numbers already present in `Houses we like`.
- `ApifyListingDecoder` maps Apify dataset items into `PropertyListing` only when the MLS number matches exactly and the Realtracs URL is valid.
- `ListingFormatter` creates the plain text representation used by Notes insertion.
- `NotesTextTransformer` holds pure text cleanup behavior that can be tested without touching Apple Notes.
- `PropertyProcessor` orchestrates parsing, duplicate classification, resolving, note insertion, and input cleanup through protocols.

Production integration remains behind protocols:

- `NotesServicing`
- `PropertyResolving`
- future `CredentialStoring`

## Apple Notes Safety

Production Notes writes are not implemented until a separate research spike proves the safest supported mechanism for reading rich text, adding native checklist items, applying the MLS hyperlink, preserving checked state, and removing old `NEW` markers. The spike must use a temporary note named `MLS Note Watcher Test`, not the real shared note.

When Notes behavior is uncertain, the app must fail without modifying user notes.

## Apify

The Realtracs actor is `getdataforme/realtracs-discovery-parser-spider`. Current docs indicate the input key is `Urls` and the synchronous dataset endpoint is:

```text
POST https://api.apify.com/v2/acts/getdataforme~realtracs-discovery-parser-spider/run-sync-get-dataset-items
Authorization: Bearer <TOKEN>
```

Before production client work, make a token-backed manual request, save a sanitized fixture, and update the decoder for the actual response fields.

## Testing

Automated tests cover the pure and orchestrated behavior first:

- parsing
- duplicate detection
- Apify decoding
- formatting
- Notes text transformations
- processor mixed-batch behavior

Real Notes and real Apify calls are excluded from unit tests. Integration tests must be manual and documented.

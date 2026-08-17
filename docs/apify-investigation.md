# Apify Investigation

Initial documentation check performed on 2026-08-16.
Refreshed against the official Apify Actor API pages on 2026-08-17.

Actor:

```text
getdataforme/realtracs-discovery-parser-spider
```

Current documented input shape:

```json
{
  "Urls": [
    "https://www.realtracs.com/listings/search?mlsNumbers=3171067"
  ]
}
```

Current documented synchronous dataset endpoint:

```text
POST https://api.apify.com/v2/acts/getdataforme~realtracs-discovery-parser-spider/run-sync-get-dataset-items?token=<TOKEN>
```

Sources:

- https://apify.com/getdataforme/realtracs-discovery-parser-spider/api/openapi
- https://apify.com/getdataforme/realtracs-discovery-parser-spider/api

Next phase:

1. Add a real Apify token through Keychain-backed settings.
2. Make one manual request with a test MLS number.
3. Save a sanitized JSON fixture without secrets.
4. Update `ApifyListingDecoder` to match all confirmed field names.

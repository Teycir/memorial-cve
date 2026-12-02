# Anchor verification — memorial-cve

- Captured locally (UTC): 2026-12-02T23:29:51Z
- Source: Wayback raw capture `id_` — <https://web.archive.org/web/20261202202543id_/https://github.com/Teycir/memorial-cve>
- Archived bytes: `wayback-20261202202543.html` (49922 bytes), sha256 `a7bc2b2316a2f8c3704437272c58000448d4b7c924d4cecdf690e211c2965202`
- CDX row: `wayback-20261202202543.cdx.json`, sha256 `47ffbf999203ded02a9049fa2e83073b4771af6c35a61d1f3cfa245515e8f2cc`
- Integrity: SHA-1 of the archived bytes, Base32-encoded, equals the CDX `digest`: `XS64P7DR22BOCB5MJTU4P5P2AXDH57EO` — **match**
- Capture timestamp was chosen by the Internet Archive (2026-12-02), independent of the reporter.

## Software Heritage

- Full visit 2026-12-02T21:00:15Z — `swh:1:snp:5b5bbab0c8340be760500c80ecf4942dd2822a06`
- <https://archive.softwareheritage.org/swh:1:snp:5b5bbab0c8340be760500c80ecf4942dd2822a06>
- Origin save request: <https://archive.softwareheritage.org/api/1/origin/save/2718650/>

## Reproduce

```sh
curl -sSL https://web.archive.org/web/20261202202543id_/https://github.com/Teycir/memorial-cve | sha1sum
# expect XS64P7DR22BOCB5MJTU4P5P2AXDH57EO (Base32 of the SHA-1) and the sha256 above
```

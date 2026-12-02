# Priority record — Metorial OAuth egress-policy bypasses

Citation-ready statement of authorship and first disclosure. Cite this file with the
public repository URL; the CVE assigning body should reference it so credit follows
the research even if the same issue is reported again.

| Field | Value |
|---|---|
| Finding | MTR-002: `refreshAccessToken` skips the tenant egress assertion. MTR-003: `exchangeCodeForTokens` follows redirects without a per-hop policy check |
| Finding ID | MTR-002, MTR-003 |
| Affected | `metorial/metorial-platform` `dev` `981990d00bc1cdd249825a50760da1c4df65ae92` (no tagged release) |
| Reporter | Teycir (<https://github.com/Teycir>) |
| Public report | https://github.com/Teycir/memorial-cve |
| Vendor notified | 2026-11-24T17:19:47Z and 2026-11-24T17:27:28Z — Metorial, Inc. (`security@metorial.com`, rejected; `hey@metorial.com`) |
| This repository public | 2026-11-28 |
| CVE | none assigned |
| CNA | VulnCheck case `9b27e637-75ff-4845-815a-59a7ae298671`; submission acknowledged ("logged for review"), no CVE ID reserved |
| CNA status request | 2026-12-02 email to `disclosure@vulncheck.com`, reply deadline 2026-12-04T12:00:00Z |
| Advisory source | `REPORT.md` — sha256 `2ab2a54358f877661a93dfc69eede077a4fab80060f3d16180a9c3efda1956d1` |

## Basis for priority

- The vendor notice predates every public artifact and is archived as raw `.eml` with its
  Message-ID in `disclosure/contact-log.md` or `cna/`.
- The advisory and reproduction package were public before any CVE record for this finding
  existed; no CVE ID has been reserved or published.
- The commit history of this repository carries the disclosure timeline, and the advisory
  hash above pins the text a CNA can reference.

## Independent timestamps

- Wayback Machine snapshot 2026-12-02T20:25:43Z: <https://web.archive.org/web/20261202202543/https://github.com/Teycir/memorial-cve>
- Software Heritage full visit 2026-12-02T21:00:15Z: `swh:1:snp:5b5bbab0c8340be760500c80ecf4942dd2822a06` — <https://archive.softwareheritage.org/swh:1:snp:5b5bbab0c8340be760500c80ecf4942dd2822a06>
- Archived Wayback capture committed under `priority-anchors/` (sha256 pinned in `priority-anchors/VERIFY.md`); its SHA-1 Base32 equals the CDX digest `XS64P7DR22BOCB5MJTU4P5P2AXDH57EO`.

## Not claimed

- No CVE ID, no GHSA, and no vendor acknowledgement of the finding itself.
- Severity ratings are the reporter's own and are not vendor-confirmed.

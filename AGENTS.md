# AGENTS.md

Entry point for agents working with `Teycir/memorial-cve`. Machine-readable facts are in [`advisory.json`](advisory.json); this file says where things are and how to treat them. Facts come from this repository's own files and the published CVE record and are current as of 2026-12-07.

## Summary

- **Title:** Metorial platform: OAuth egress-policy bypass on token refresh and cross-host redirect
- **Product:** metorial/metorial-platform (`dev` @ 981990d00bc1cdd249825a50760da1c4df65ae92; no tagged release) (https://github.com/metorial/metorial-platform)
- **Issue:** Local, non-destructive audit against Docker mock OAuth endpoints: OAuth refresh bypasses the tenant egress policy (MTR-002) and the token exchange follows a cross-host redirect without a policy re-check (MTR-003).
- **Affected:** CVE record: commit 7d5d360 before 8cfba7b. Repository verification: `dev` @ 981990d00bc1cdd249825a50760da1c4df65ae92
- **Fix status:** MTR-002, MTR-003 fixed in commit 8cfba7b per the CVE-2026-145357 record. Older notes here (NOT FIXED (MTR-002, MTR-003) (FIX_STATUS.md)) predate it.
- **CVE:** CVE-2026-145357. Published 2026-12-04 by VulnCheck, credited to teycirb; covers MTR-002, MTR-003. Source: https://www.cve.org/CVERecord?id=CVE-2026-145357
- **Disclosure:** As recorded before publication: Vendor notified 2026-11-24; VulnCheck case 9b27e637-75ff-4845-815a-59a7ae298671 acknowledged 2026-11-28 ('logged for review'), no CVE ID reserved
- **Status:** CVE-2026-145357 published 2026-12-04; fixed in commit 8cfba7b.

## Findings

| ID | Finding | Severity | CVSS 3.1 | Status |
|---|---|---|---|---|
| MTR-002 | OAuth refresh bypasses tenant egress policy | Medium | 6.5 | CVE-2026-145357; Fixed in commit 8cfba7b per the CVE record |
| MTR-003 | OAuth token exchange follows cross-host redirect without policy re-check | Medium | 6.5 | CVE-2026-145357; Fixed in commit 8cfba7b per the CVE record |
| MTR-001 | Possible DNS resolver split between Bun transport and Node policy check | N/A | - | INCONCLUSIVE |

## Where to look

Read in this order: `advisory.json`, `README.md`, `REPORT.md`, `PRIORITY.md`, `FIX_STATUS.md`.

| Path | Contents |
|---|---|
| `EVIDENCE_LEDGER.md` | Ledger of evidence items |
| `FIX_STATUS.md` | Upstream fix verification (verdict and date) |
| `NETWORK_CALL_INVENTORY.md` | Inventory of network calls observed |
| `PRIORITY.md` | Authorship / first-disclosure record with CVE and CNA status rows |
| `README.md` | Overview: timeline, findings table, reproduce steps |
| `SOURCE_REVISION.txt` | Upstream source revision audited |
| `REPORT.md` | Full technical report |
| `DISCLOSURE/` | Vendor/CNA contact log and sent messages |
| `ENVIRONMENT/` | Environment notes |
| `EVIDENCE/` | Captured transcripts and proof artifacts |
| `FINDINGS/` | Per-finding write-ups |
| `PATCHES/` | Proposed fix patches |
| `TESTS/` | Tests |
| `cna/` | CNA correspondence and submission drafts |
| `priority-anchors/` | Wayback / Software Heritage anchors for first-disclosure timing |
| `repro/` | Reproduction harness |
| `upstream-verify/` | Upstream verification material |

## Integrity

Checksum manifests, checked with `sha256sum -c` on 2026-12-07:

- `SHA256SUMS`: does not fully verify from the repository root (74 match, 1 differ, 0 not in the repository). Treat it as a record of an earlier or external file set; do not regenerate it.

## Rules

- `advisory.json` and this repository's files are the source of truth for CVE ID, CVSS and status. A null or empty CVE means none is recorded here. Never infer or invent a CVE ID or score. If another document (for example a profile README or an index) disagrees, report the discrepancy instead of choosing a side.
- Do not edit, rename or regenerate files covered by a checksum manifest, or archived/sent disclosure material (`evidence/`, `disclosure/`, signed manifests).
- PoCs are research artefacts for authorised testing of systems you own or have permission to test. Do not run them against third parties.
- Directory names are uppercase (DISCLOSURE, EVIDENCE, FINDINGS, PATCHES, TESTS); the main report is REPORT.md.
- The CVE ID comes from the published CVE record. Where README.md, PRIORITY.md or other files here say none is assigned, they predate the record.

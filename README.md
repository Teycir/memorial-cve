# Metorial OAuth egress audit — proof pack

**Target:** `metorial/metorial-platform` at `981990d00bc1cdd249825a50760da1c4df65ae92` (`dev`)  
**Findings:** 2 reproduced (MTR-002, MTR-003), 1 inconclusive (MTR-001)  
**Severity:** both reproduced findings rated Medium, CVSS 3.1 6.5 as stated in `REPORT.md`  
**Status:** disclosed to the vendor on 2026-11-24; submitted to VulnCheck on 2026-11-28, tracking ID `9b27e637-75ff-4845-815a-59a7ae298671`, receipt acknowledged and logged for review; no CVE ID assigned; awaiting a response  
**Scope:** local, non-destructive audit against Docker mock OAuth endpoints. No production or third-party requests.

## Contents

- [Timeline](#timeline)
- [Findings](#findings)
- [Reproduce](#reproduce)
- [What is and is not verifiable here](#what-is-and-is-not-verifiable-here)
- [Repository contents](#repository-contents)
- [Disclosure record](#disclosure-record)
- [Suggested remediation](#suggested-remediation)

## Timeline

All times are UTC. Each row names the artifact that records it. The repository itself stayed private until the VulnCheck submission was filed.

| Date (UTC) | Event | Source |
|---|---|---|
| 2026-11-24 12:47 | Upstream `dev` commit `981990d0` created — the revision under audit (authored `13:47:16+01:00`) | `SOURCE_REVISION.txt` |
| 2026-11-24 14:11 | Source tree captured at that commit and cloned for the harness | `SOURCE_REVISION.txt` |
| 2026-11-24 14:34 | **MTR-002 reproduced:** refresh request delivered `client_secret` and `refresh_token` to a host the tenant egress policy blocks | `EVIDENCE/mtr002-clean-20261124T143434Z.log`, `EVIDENCE/mtr002-b-received.jsonl` |
| 2026-11-24 14:35 | **MTR-003 reproduced:** allowed token endpoint returned `307` to a disallowed host, which received the authorization code and client secret | `EVIDENCE/mtr003-clean-20261124T143508Z.log`, `EVIDENCE/mtr003-a-received.jsonl` |
| 2026-11-24 14:39 | MTR-001 exercised in simulation only — not reproduced, recorded as inconclusive | `EVIDENCE_LEDGER.md` |
| 2026-11-24 14:44 | Report generated | `REPORT.md` |
| 2026-11-24 16:39 | Re-run under the declared dependency profile (`axios@1.21.1`, `follow-redirects@1.16.3`): both findings reproduced, all assertions passed | `EVIDENCE/assertions-20261124T163905Z.log` |
| 2026-11-24 16:39 | Re-run under the upstream lockfile profile (`axios@1.20.0`, `follow-redirects@1.16.0`): both findings reproduced, all assertions passed | `EVIDENCE/assertions-20261124T163924Z.log` |
| 2026-11-24 17:02 | Report updated with both profiles | `REPORT.md` |
| 2026-11-24 17:03 | Third verified run (run ID carries a random suffix) | `EVIDENCE/assertions-20261124T170312Z-2541320498.log` |
| 2026-11-24 17:19 | Disclosure email sent to `security@metorial.com` from `teycir@protonmail.com`; attachment delivery failed, so a text-only message was sent | [`cna/vendor-notice-20261124T171947Z.eml`](cna/vendor-notice-20261124T171947Z.eml) |
| 2026-11-24, between 17:19:47 and 17:25:07 | `security@metorial.com` rejected as an unknown mailbox; `https://metorial.com/support` directs security reports to `hey@metorial.com` | `EVIDENCE_LEDGER.md`; bounded by the commit that first recorded the bounce |
| 2026-11-24 17:27:28 | Report re-sent to `hey@metorial.com` — delivered, **text-only**: the archived message carries no attachment | [`cna/vendor-notice-20261124T172728Z.eml`](cna/vendor-notice-20261124T172728Z.eml) |
| 2026-11-28 | Pack reviewed; this README, the contents index and the stored emails added | this README |
| 2026-11-28 11:53 | Submitted to VulnCheck from this pack; tracking ID `9b27e637-75ff-4845-815a-59a7ae298671` | [`cna/vulncheck-acknowledgement-20261128.md`](cna/vulncheck-acknowledgement-20261128.md) |
| 2026-11-28 | VulnCheck acknowledged receipt — "logged for review", investigation pending. No CVE ID assigned | [`cna/vulncheck-acknowledgement-20261128.md`](cna/vulncheck-acknowledgement-20261128.md) |
| 2026-11-28 | Report repository made public — **a manual visibility change by the reporter, made only after the VulnCheck form was submitted**; nothing was published automatically. The repo was private for the whole audit and the vendor correspondence, so none of this pack existed publicly before the submission | GitHub repository visibility; reporter |

The bounce row carries a window rather than an instant: no message was archived for it, so its time is bounded by the commit that first recorded the bounce. The resend is stored in full — see the correction under [Disclosure record](#disclosure-record).

## Findings

| ID | Severity | CVSS 3.1 | Status | Title |
|---|---|---|---|---|
| MTR-002 | Medium | 6.5 | REPRODUCED | OAuth refresh bypasses tenant egress policy |
| MTR-003 | Medium | 6.5 | REPRODUCED | OAuth token exchange follows cross-host redirect without policy re-check |
| MTR-001 | N/A | N/A | INCONCLUSIVE | Possible DNS resolver split between Bun transport and Node policy check |

- **MTR-002** — `refreshAccessToken` never calls `assertUrlAllowedByEgressPolicy`. A refresh sends the OAuth client secret and refresh token to a policy-disallowed public host. Negative control: a direct policy check of the same URL throws `egress_policy_blocked`. Details: `FINDINGS/MTR-002-oauth-refresh-policy-bypass/README.md`, `DISCLOSURE/MTR-002.md`.
- **MTR-003** — `exchangeCodeForTokens` validates only the initial token endpoint; axios follows a cross-host `307` (`maxRedirects: 5`) and forwards the authorization code and client secret without re-checking policy. Negative control: the redirect target is policy-blocked when checked directly. `getUserProfile()` shows the same pattern but was not exercised. Details: `FINDINGS/MTR-003-oauth-redirect-policy-bypass/README.md`, `DISCLOSURE/MTR-003.md`.
- **MTR-001** — transport resolves with `Bun.dns.lookup`, policy with `node:dns/promises`; a harness-only resolver patch demonstrated the impact shape, but real divergence was never produced. Not counted as a finding. `FINDINGS/MTR-001-dns-resolver-mismatch/README.md`.

Both reproduced findings require attacker influence over the OAuth endpoint or redirect, plus direct/cloud egress mode. In on-prem gateway mode the gateway is expected to enforce the signed grant policy.

## Reproduce

```bash
cd repro
./run-all.sh              # declared profile: axios@1.21.1, follow-redirects@1.16.3
./run-all.sh --upstream-deps   # upstream lockfile: axios@1.20.0, follow-redirects@1.16.0
```

`run-all.sh` rebuilds the harness at the pinned commit, refuses to run if tracked files outside `package.json`/`bun.lock` are modified, starts run-scoped Docker mock endpoints on isolated bridge networks, runs the three PoCs, asserts only records carrying the current `run_id`, writes `EVIDENCE/assertions-<UTC>.log`, and prints a verdict. Expected: `ALL ASSERTIONS PASSED`.

The harness variant is deliberately non-destructive: the mocks sit on `198.51.100.0/24` (TEST-NET-2) and no third-party or production endpoint is contacted.

## What is and is not verifiable here

- **Re-runnable:** `repro/` regenerates every result from the pinned commit; the harness modifications are limited to installability and are described in `REPORT.md`.
- **Log-backed:** every claim is tied to a run log and a mock-server JSONL request record; `SHA256SUMS` covers the pack's own files.
- **Source-verified only:** the production caller path for MTR-002 (why the policy context is null on refresh) was read, not exercised end to end.
- **Not established:** behaviour of Metorial's hosted service, whether the vendor considers the allowlist attacker-controllable, MTR-001, and `getUserProfile()`.
- **Not covered by `SHA256SUMS`:** `upstream-verify/`, which is an unmodified copy of the vendor source at the pinned commit, included for offline comparison.

## Repository contents

- `REPORT.md` — main technical report: summary, scope, findings, impact, remediation.
- `EVIDENCE_LEDGER.md` — per-finding observations, negative controls, and the disclosure timeline in full prose.
- `FINDINGS/` — one writeup per finding (MTR-001, MTR-002, MTR-003).
- `DISCLOSURE/MTR-002.md`, `DISCLOSURE/MTR-003.md` — submission-ready drafts.
- `NETWORK_CALL_INVENTORY.md` — inventory of the OAuth/egress call sites reviewed.
- `EVIDENCE/` — run transcripts, mock-server JSONL records, assertion and dependency-version logs.
- `TESTS/pocs/` — the four PoC scripts; `TESTS/mock/mock-oauth-server.js` — the mock OAuth server.
- `repro/` — self-contained harness: `run-all.sh`, `setup-harness.sh`, `assert-results.sh`, `docker-compose.yml`.
- `PATCHES/` — harness-only patches needed to make the monorepo installable.
- `ENVIRONMENT/` — pinned runtime and dependency versions.
- `upstream-verify/` — unmodified vendor source at `981990d0`, for offline diffing.
- `cna/vendor-notice-20261124T171947Z.eml`, `cna/vendor-notice-20261124T172728Z.eml` — both disclosure emails as sent (the first send and the resend to `hey@metorial.com`); linked from the [timeline](#timeline).
- `cna/vulncheck-submission.md` — the answer given to each VulnCheck submission-form field, so the filing can be reproduced.
- `cna/vulncheck-acknowledgement-20261128.md` — the VulnCheck receipt acknowledgement, transcribed from the email (no `.eml` archived).
- `SHA256SUMS` — integrity hashes for every pack file except itself and `upstream-verify/`.

## Disclosure record

- **2026-11-24 17:19 UTC** — email to `security@metorial.com` from `teycir@protonmail.com`, subject "Responsible disclosure: OAuth egress policy bypass in token refresh and token exchange (2 findings, reproducible)", message ID `<r1wu4eXBlGhfx5onA-gDeWD51SGcRuRamCqO9b7kIZx0lHGi85hv6bbWy3L0MQnMXRYSX5L-9Cg1uVWSYL2FoQGOTZ0tnN6oJMHxvcqDIOk=@protonmail.com>`. The attachment `memorial-cve.zip` was carried by the message stored here; delivery of the attachment failed, so a text-only version was sent.
- **2026-11-24, between 17:19:47 and 17:25:07 UTC** — that mailbox rejected as unknown. The channel published at `https://metorial.com/support` is `hey@metorial.com`.
- **2026-11-24 17:27:28 UTC** — report re-sent to `hey@metorial.com`, message ID `<CCOqtU6CZG1FHVO6EVSIMKozOx1mcjN0f093rjYJC2QW1rD2krn8Yo0cuLcF43pFCPgpo-LCrqNKZBOLgNqPDZj7bu8WFvMzTDaZ2_fIrb4=@protonmail.com>`, delivered.
- **2026-11-28** — no reply, acknowledgement or advisory recorded in this pack.

**Correction.** The evidence ledger and earlier revisions of this README stated that the resend carried the full `memorial-cve.zip`. The archived message shows a `multipart/mixed` body containing only `text/html` — **no attachment, and no repository link**. The vendor received the write-up; the evidence bundle has not been delivered to `hey@metorial.com` as far as this pack can show. The vendor received the write-up only; no evidence bundle was delivered.

Note: the repository, directory and attachment names use `memorial-cve` where the vendor is **Metorial**. The sent attachment cannot be renamed; the public repository name can.

## Suggested remediation

1. Call `assertUrlAllowedByEgressPolicy` in `refreshAccessToken` using the connection's persisted `serverInstanceConfiguration`/policy.
2. Set `maxRedirects: 0` for OAuth token requests; if redirects are required, re-validate every `Location`, reject cross-origin redirects and strip credentials on them.
3. Centralise OAuth HTTP calls behind a wrapper that enforces policy for refresh, registration, discovery and profile alike.
4. Add regression tests: allowed A, request to B → blocked; allowed A redirects to B → blocked; refresh to B → blocked.
5. Treat `getAxiosEgressOptions` as transport-only; do not rely on the SSRF filter for tenant policy.

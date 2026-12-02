# VulnCheck submission — Metorial OAuth egress policy bypasses

Submission ID `9b27e637-75ff-4845-815a-59a7ae298671`, filed 2026-11-28 11:53 and acknowledged as logged for review (see `vulncheck-acknowledgement-20261128.md`). Fields below are the values entered in the submission form.

## Vendor

Metorial, Inc. — 2261 Market Street STE 85961, San Francisco, CA 94114 (per `metorial.com/legal/imprint`); trading as Metorial, YC F25.

## Product

Metorial Platform (`metorial/metorial-platform`, monorepo package `@metorial/oss`), affected component the `mcp-runtime` OAuth client: `packages/oauth-utils` (`refreshAccessToken`, `exchangeCodeForTokens`) and `modules/oauth/src/services/oauth/remote` (`authToken.ts`, `authorization.ts`).

- Version: no tagged release and no `version` field in the monorepo; identifier is commit `981990d00bc1cdd249825a50760da1c4df65ae92` on `dev` (authored 2026-11-24).
- Configuration: direct/cloud egress mode (`isGatewayEgress() === false`) with a tenant egress allowlist. On-prem gateway mode is not claimed affected.
- Repository: https://github.com/metorial/metorial-platform

## Vulnerability type

Authorization bypass / missing enforcement of the tenant egress policy in OAuth client paths; credential disclosure (CWE-22-adjacent path handling is not involved — the gap is a missing policy call and unvalidated redirect).

## Description

Two paths skip the tenant egress policy. `refreshAccessToken` never calls `assertUrlAllowedByEgressPolicy`, and its caller builds the egress context without `serverInstanceConfiguration`, so `egressPolicy` is null: a refresh sends the client secret and refresh token to any `token_endpoint`, including a blocked public host. `exchangeCodeForTokens` validates only the initial token endpoint, then lets axios follow up to 5 redirects; a `307` from an allowlisted endpoint forwards the authorization code and client secret to a host outside the allowlist without re-checking policy.

## Impact

Disclosure of OAuth client secrets, refresh tokens, authorization codes and access tokens to an attacker-influenced host. MTR-002 CVSS 3.1 6.5 `AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:N/A:N`; MTR-003 CVSS 3.1 6.5 `AV:N/AC:L/PR:N/UI:R/S:U/C:H/I:N/A:N`. No account takeover or persistence demonstrated.

## Tested versions

Commit `981990d0` under two dependency profiles — declared `axios@1.21.1` / `follow-redirects@1.16.3`, and upstream lockfile `axios@1.20.0` / `follow-redirects@1.16.0` — on Linux 6.14.0-37-generic, Bun 1.3.9, Node 24.18.0, against Docker mock endpoints on `198.51.100.0/24`. Both findings reproduced under both profiles; a third verified run on 2026-11-24 17:03 UTC passed all assertions. MTR-001 (DNS resolver split) was simulated only and is reported as inconclusive.

## Reproduction

`git clone https://github.com/Teycir/memorial-cve && cd repro`, then `./run-all.sh` and `./run-all.sh --upstream-deps`; expected `ALL ASSERTIONS PASSED`. PoCs in `TESTS/pocs/`, mocks in `TESTS/mock/mock-oauth-server.js`, transcripts in `EVIDENCE/`.

## Supplier correspondence

- 2026-11-24 17:19:47 UTC — sent to `security@metorial.com` (`cna/vendor-notice-20261124T171947Z.eml`); attachment delivery failed, text-only sent.
- 2026-11-24, between 17:19:47 and 17:25:07 UTC — rejected as an unknown mailbox; `metorial.com/support` directs reports to `hey@metorial.com`.
- 2026-11-24 17:27:28 UTC — re-sent to `hey@metorial.com`, delivered, text-only; no evidence bundle attached (`cna/vendor-notice-20261124T172728Z.eml`).
- 2026-11-24 → 2026-11-28 — no reply, acknowledgement, fix or advisory recorded.
- 2026-11-28 — submitted to VulnCheck.

## CVE status

- 2026-11-28 11:53 — submitted; case `9b27e637-75ff-4845-815a-59a7ae298671` covers both MTR-002 and MTR-003; intake acknowledgement only. No CVE ID reserved.
- 2026-12-02 — status/deadline email sent to `disclosure@vulncheck.com`: the case has no CVE reservation and no written status; reply requested by **2026-12-04T12:00:00Z** to confirm/decline/redirect. Assignment only — vendor notification and coordination were handled by the reporter. **Reply received 2026-12-02** — see next entry.
- 2026-12-02 — **VulnCheck replied 2026-12-02** (Josh Bressers, Vulnerability Analyst): substantial backlog; "We will issue IDs for your submissions when we get to them in our queue"; asked that no deadlines be set. No reservation, no ETA, no decline — the case is claimed, no reply will be sent; the MITRE CNA-LR submission proceeds at 2026-12-04T12:00Z with this reply quoted. No reply will be sent to VulnCheck; the MITRE CNA-LR submission proceeds at 2026-12-04T12:00Z with this reply quoted.

## Reporter

Teycir ([github.com/Teycir](https://github.com/Teycir))

## References

- Proof pack: https://github.com/Teycir/memorial-cve
- Report: `REPORT.md`; ledger: `EVIDENCE_LEDGER.md`; drafts: `DISCLOSURE/`

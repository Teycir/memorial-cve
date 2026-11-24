# Metorial OAuth Egress Audit — Report

- Generated (UTC): 2026-11-24T14:44:08Z
- Updated (UTC): 2026-11-24T17:02:56Z
- Target: `metorial/metorial-platform`
- Revision: `981990d00bc1cdd249825a50760da1c4df65ae92` (`dev`)
- Scope: local, non-destructive audit of OAuth token refresh/exchange egress enforcement. Docker mock endpoints only. No third-party or production requests.
- Status: 2 reproduced findings, 1 inconclusive hypothesis.

## Release metadata (0.12)

- Pinned source: `metorial/metorial-platform@981990d00bc1cdd249825a50760da1c4df65ae92`, verified on every `repro/run-all.sh` invocation (including `--quick`) via `git rev-parse HEAD`; tracked modifications outside `package.json`/`bun.lock` abort the run.
- Latest validated runs (both `ALL ASSERTIONS PASSED`, transcripts in `EVIDENCE/assertions-<run>.log`):
  - `20261124T163905Z` — declared profile: `axios@1.21.1`, `follow-redirects@1.16.3`
  - `20261124T163924Z` — upstream lockfile profile: `axios@1.20.0`, `follow-redirects@1.16.0`
- Run IDs carry a random suffix and `run-all.sh` refuses to reuse an existing run log directory.

## 1. Executive Summary

Two reproducible policy-enforcement gaps exist in the OAuth client paths when Metorial runs in direct/cloud egress mode:

1. **MTR-002 (Medium, reproduced):** `refreshAccessToken` never calls `assertUrlAllowedByEgressPolicy`. A refresh request sends the OAuth client secret and refresh token to a policy-disallowed public host.
2. **MTR-003 (Medium, reproduced):** `exchangeCodeForTokens` validates only the initial token endpoint. Axios follows a cross-host redirect (`maxRedirects: 5`) and forwards the authorization code and client secret to the redirect target without re-checking policy.

A third hypothesis, **MTR-001**, concerns a possible resolver split between `Bun.dns.lookup` (transport) and `node:dns/promises` (policy). It was simulated successfully but not reproduced with real resolver divergence; it is recorded as inconclusive.

## 2. Scope and Methodology

- Static review of the pinned source tree: OAuth service, `oauth-utils`, `network` egress helpers, shared SSRF library, and Go gateway policy compiler.
- Dynamic verification against local Docker mock OAuth servers on isolated bridge networks.
- Harness-only patches to make the monorepo installable; `upstream-verify/` remains unmodified.
- Every claim is backed by a run log and/or mock-server JSONL request record. Hashes are in `SHA256SUMS`.

## 3. Findings

| ID | Severity | CVSS 3.1 | Status | Title |
|---|---|---|---|---|
| MTR-002 | Medium | 6.5 | REPRODUCED | OAuth refresh bypasses tenant egress policy |
| MTR-003 | Medium | 6.5 | REPRODUCED | OAuth token exchange follows cross-host redirect without policy re-check |
| MTR-001 | N/A | N/A | INCONCLUSIVE | Potential DNS resolver split between Bun transport and Node policy check |

### MTR-002 — OAuth refresh bypasses tenant egress policy

- Affected: `authToken.ts:86-94`, `oauthUtils.ts:206-272`, `egress/axios.ts:6-7`.
- Policy allowlist: `198.51.100.10/32:80`. Attacker endpoint: `http://198.51.100.20/token`.
- Result: refresh returned `{"access_token":"B",...}`; the disallowed host received `grant_type=refresh_token&refresh_token=...&client_id=...&client_secret=...`.
- Negative control: direct policy check of the attacker URL throws `egress_policy_blocked`; `exchangeCodeForTokens` to the same URL is blocked.
- Evidence: `EVIDENCE/mtr002-clean-20261124T143434Z.log`, `EVIDENCE/mtr002-b-received.jsonl`, plus run-scoped reruns `20261124T163905Z` (declared `axios@1.21.1`) and `20261124T163924Z` (upstream lockfile `axios@1.20.0`): `EVIDENCE/mtr002-rerun-<run>.log`, `EVIDENCE/mtr002b-rerun-<run>.log`, `EVIDENCE/mtr-b-<run>.jsonl`, `EVIDENCE/assertions-<run>.log`, `EVIDENCE/dependency-versions-<run>.log`. The `mtr002b` PoC is function-level: it supplies the tightened policy directly to `refreshAccessToken`; the production caller gap is source-verified.

### MTR-003 — OAuth token exchange follows cross-host redirect without policy re-check

- Affected: `oauthUtils.ts:159-170`, `authorization.ts:296-334`, `egress/axios.ts:6-7`.
- Allowed endpoint `http://198.51.100.10/redirect-token` returns `307` to `http://198.51.100.20/token`.
- Result: initial policy check `ALLOWED`; redirect target policy check `egress_policy_blocked`; exchange returned `{"access_token":"B",...}` and the redirect target received the code and client secret.
- Evidence: `EVIDENCE/mtr003-clean-20261124T143508Z.log`, `EVIDENCE/mtr003-a-received.jsonl`, `EVIDENCE/mtr003-b-received.jsonl`, plus run-scoped reruns `20261124T163905Z` (declared `axios@1.21.1`) and `20261124T163924Z` (upstream lockfile `axios@1.20.0`): `EVIDENCE/mtr003-rerun-<run>.log`, `EVIDENCE/mtr-a-<run>.jsonl`, `EVIDENCE/mtr-b-<run>.jsonl`, `EVIDENCE/assertions-<run>.log`, `EVIDENCE/dependency-versions-<run>.log`. Demonstrated redirect status: `307`; `getUserProfile()` has the same pattern but was not independently exercised.

### MTR-001 — Potential DNS resolver split (inconclusive)

- Transport uses `Bun.dns.lookup`; policy uses `node:dns/promises`.
- A harness-only resolver patch demonstrated the impact shape, but real divergence was not produced.
- Not counted as a reproduced finding. See `FINDINGS/MTR-001-dns-resolver-mismatch/README.md`.

## 4. Impact

- MTR-002: OAuth client secret and refresh token disclosure to a host outside the tenant allowlist; policy bypass. No account takeover or persistence demonstrated. CVSS `6.5` `CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:N/A:N`.
- MTR-003: authorization code and client secret disclosure to a `307` redirect target outside the allowlist; policy bypass. Token redemption depends on the provider's PKCE enforcement. `getUserProfile()` is a related untested exposure. CVSS `6.5` `CVSS:3.1/AV:N/AC:L/PR:N/UI:R/S:U/C:H/I:N/A:N`; `PR:N` models an attacker who already operates/compromises an allowlisted endpoint.
- Both require attacker influence over the OAuth endpoint/redirect and direct/cloud egress mode. In on-prem gateway mode the gateway is expected to enforce the signed grant policy.

## 5. Remediation

1. Add `assertUrlAllowedByEgressPolicy` to `refreshAccessToken`, using the connection's persisted `serverInstanceConfiguration`/policy.
2. Set `maxRedirects: 0` for OAuth token requests. If redirects are required, re-validate every `Location` and reject cross-origin redirects; strip credentials on cross-origin redirects.
3. Centralize OAuth HTTP calls behind a wrapper that enforces policy for every request, including refresh, registration, discovery, and profile.
4. Add regression tests: policy allows A, request targets B → blocked; allowed A redirects to B → blocked; refresh to B → blocked.
5. Treat `getAxiosEgressOptions` as transport-only; do not rely on the SSRF filter for policy.

## 6. Appendix

- `EVIDENCE_LEDGER.md` — per-finding timestamps, observations, negative controls.
- `NETWORK_CALL_INVENTORY.md` — call-site inventory.
- `DISCLOSURE/MTR-002.md`, `DISCLOSURE/MTR-003.md` — submission-ready drafts.
- `SHA256SUMS` — artifact hashes.
- `FINDINGS/` — per-finding writeups.
- `TESTS/pocs/` — PoC scripts.
- `TESTS/mock/mock-oauth-server.js` — mock OAuth server.
- `repro/` — self-contained reproduction: `run-all.sh` rebuilds the harness at
  the pinned commit, selects a dependency profile (`declared` = `axios@1.21.1`/
  `follow-redirects@1.16.3`, or `--upstream-deps` = upstream lockfile
  `axios@1.20.0`/`follow-redirects@1.16.0`), starts run-scoped Docker mocks,
  runs the three PoCs, asserts only records carrying the current `run_id`, saves
  `EVIDENCE/assertions-<UTC>.log`, and prints a verdict. Re-verified under both
  profiles on 2026-11-24 (`163905Z` declared, `163924Z` upstream): both findings
  reproduced.
- `SOURCE_REVISION.txt`, `ENVIRONMENT/versions.txt` — revision and runtime.

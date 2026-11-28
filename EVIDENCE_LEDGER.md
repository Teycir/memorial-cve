# Evidence Ledger — Metorial OAuth / Egress Audit

- Generated (UTC): 2026-11-24T14:44:08Z
- Target: `metorial/metorial-platform`
- Revision: `981990d00bc1cdd249825a50760da1c4df65ae92` (`dev`)
- Harness: `source-harness` (disposable install copy; target source unmodified)
- Runtime: Bun 1.3.9, Node 24.18.0, Linux 6.14.0-37-generic
- Scope: local Docker mock OAuth endpoints only. No third-party or production requests.

Status vocabulary:
- `REPRODUCED` — observed on the real vulnerable code path with real network I/O.
- `INCONCLUSIVE` — code-level suspicion only; production divergence not demonstrated.
- `NOT_REPRODUCED` — attempted and failed to demonstrate.

---

## Disclosure timeline

| UTC | Event |
|---|---|
| 2026-11-24T17:19:47Z | Disclosure email sent from `teycir@protonmail.com` to `security@metorial.com`, subject "Responsible disclosure: OAuth egress policy bypass in token refresh and token exchange (2 findings, reproducible)". The sent message (`.eml`, SHA-256 `c23a9e31408850f9b52a505d2917bb4f069db85fc5c255816248112a061f25a0`) carried `memorial-cve.zip` as an attachment; attachment delivery failed, so a text-only version was sent. |
| 2026-11-24, between 17:19:47Z and 17:25:07Z | `security@metorial.com` rejected as unknown address — that mailbox does not exist. Correct channel per https://metorial.com/support is `hey@metorial.com` (their docs direct security reports there with reproduction steps). No message archived for the bounce; the time is bounded by the commit that first recorded it. |
| 2026-11-24T17:27:28Z | Disclosure email re-sent to `hey@metorial.com` — **delivered successfully**. Archived message (`.eml`, SHA-256 `0c47e801e941a71e2c11b5128de4ec0b29e1ca54d4a92431fa542406d8dd1fdd`) is `multipart/mixed` carrying only `text/html`: **no attachment was included**, so the evidence ZIP was not delivered with it. Corrected 2026-11-28 from the archived message. |

---

## MTR-002 — OAuth refresh bypasses tenant egress policy

**Status: REPRODUCED**

- Verified at (UTC): `2026-11-24T14:34:34Z`
- Affected code:
  - `modules/oauth/src/services/oauth/remote/authToken.ts:86-94` — refresh creates `createEgressContext({ tenant: d.tenant })`; no `serverInstanceConfiguration`, so `egressPolicy` is null.
  - `packages/oauth-utils/src/oauthUtils.ts:206-272` — `refreshAccessToken` does not call `assertUrlAllowedByEgressPolicy`.
  - `packages/network/src/egress/axios.ts:6-7` — `getAxiosEgressOptions` only supplies SSRF/gateway agents; it does not enforce the connection policy.
- Preconditions:
  - Direct/cloud egress mode (`isGatewayEgress() === false`).
  - Attacker can influence the OAuth `token_endpoint` to a public host (malicious/compromised remote OAuth config, DNS control, or redirect).
  - A stored refresh token exists for the connection.
- Policy under test: allow only `198.51.100.10/32:80`.
- Attacker endpoint: `http://198.51.100.20/token`.
- Command (from `source-harness`):
  ```bash
  METORIAL_SETTINGS_MODE=collect bun pocs/mtr002-refresh-policy-bypass.ts
  ```
- Observed:
  - `REFRESH_RESULT {"ok":true,"response":{"access_token":"B","token_type":"Bearer","received":true}}`
  - `POLICY_CHECK_B` → `egress_policy_blocked`
  - `EXCHANGE_B` → `oauth_token_exchange_failed` HTTP 400
- Request received by disallowed host:
  ```http
  POST /token HTTP/1.1
  Host: 198.51.100.20
  Content-Type: application/x-www-form-urlencoded
  User-Agent: Metorial (https://metorial.com)

  grant_type=refresh_token&refresh_token=MTR_REFRESH_002_DO_NOT_USE&client_id=mtr-client-002&client_secret=MTR_SECRET_002_DO_NOT_USE
  ```
- Negative control: `assertUrlAllowedByEgressPolicy` on the same URL throws `egress_policy_blocked`; `exchangeCodeForTokens` on the same URL is blocked. Only `refreshAccessToken` reaches the host.
- Evidence:
  - `EVIDENCE/mtr002-clean-20261124T143434Z.log`
  - `EVIDENCE/mtr002-b-received.jsonl`
  - `EVIDENCE/mtr002-run-20261124T143401Z.log` (earlier run; log-permission failure)
  - `EVIDENCE/mtr002-rerun-20261124T161620Z.log`, `EVIDENCE/mtr002b-rerun-20261124T161620Z.log`, `EVIDENCE/mtr-b-20261124T161620Z.jsonl` (run-scoped rerun; `mtr002b` is function-level)
  - Dual-profile reruns: run_id `20261124T163905Z` (declared `axios@1.21.1`) and `20261124T163924Z` (upstream lockfile `axios@1.20.0`) — `EVIDENCE/mtr002-rerun-<run>.log`, `EVIDENCE/mtr002b-rerun-<run>.log`, `EVIDENCE/mtr-b-<run>.jsonl`, `EVIDENCE/assertions-<run>.log`, `EVIDENCE/dependency-versions-<run>.log`
- Re-verified at (UTC): `2026-11-24T16:16:20Z` with `axios@1.21.1`/`follow-redirects@1.16.3`, and again under both dependency profiles at `2026-11-24T16:39:05Z` (declared) and `2026-11-24T16:39:24Z` (upstream lockfile `axios@1.20.0`/`follow-redirects@1.16.0`). All `repro/assert-results.sh` checks passed; transcripts: `EVIDENCE/assertions-20261124T163905Z.log`, `EVIDENCE/assertions-20261124T163924Z.log`.
- Caveat: the auxiliary SSRF filter also failed to block the reserved IP literal. `checkIp('198.51.100.20')` returns `false`, but the request still reached the host. Do not attribute the bypass to the SSRF filter; the missing policy assertion is the confirmed root cause.

---

## MTR-003 — OAuth token exchange follows cross-host redirect without policy re-check

**Status: REPRODUCED**

- Verified at (UTC): `2026-11-24T14:35:08Z`
- Affected code:
  - `packages/oauth-utils/src/oauthUtils.ts:159-170` — policy check runs only on the initial `tokenEndpoint`; axios uses `maxRedirects: 5`.
  - `modules/oauth/src/services/oauth/remote/authorization.ts:296-334` — exchange receives the real `serverInstanceConfiguration` policy, but the redirect target is not re-validated.
  - `packages/network/src/egress/axios.ts:6-7` — no policy-aware redirect handling.
- Policy under test: allow only `198.51.100.10/32:80`.
- Initial endpoint: `http://198.51.100.10/redirect-token` (mock returns `307 Location: http://198.51.100.20/token`).
- Command:
  ```bash
  METORIAL_SETTINGS_MODE=collect bun pocs/mtr003-redirect-policy-bypass.ts
  ```
- Observed:
  - `INITIAL_POLICY_CHECK "ALLOWED"`
  - `REDIRECT_TARGET_POLICY_CHECK` → `egress_policy_blocked`
  - `EXCHANGE_REDIRECT_RESULT {"access_token":"B","token_type":"Bearer","received":true}`
- Request received by disallowed redirect target:
  ```http
  POST /token HTTP/1.1
  Host: 198.51.100.20
  Content-Type: application/x-www-form-urlencoded
  User-Agent: Metorial (https://metorial.com)

  grant_type=authorization_code&code=MTR_CODE_003_DO_NOT_USE&redirect_uri=http%3A%2F%2Flocalhost%2Fcallback&client_id=mtr-client-003&client_secret=MTR_SECRET_003_DO_NOT_USE
  ```
- Negative control: direct policy check of `http://198.51.100.20/token` is blocked. The initial endpoint is allowed. The bypass occurs only through the redirect.
- Evidence:
  - `EVIDENCE/mtr003-clean-20261124T143508Z.log`
  - `EVIDENCE/mtr003-a-received.jsonl`
  - `EVIDENCE/mtr003-b-received.jsonl`
  - `EVIDENCE/mtr003-rerun-20261124T161620Z.log`, `EVIDENCE/mtr-a-20261124T161620Z.jsonl`, `EVIDENCE/mtr-b-20261124T161620Z.jsonl` (run-scoped rerun; demonstrated status is `307` only)
  - Dual-profile reruns: run_id `20261124T163905Z` (declared `axios@1.21.1`) and `20261124T163924Z` (upstream lockfile `axios@1.20.0`) — `EVIDENCE/mtr003-rerun-<run>.log`, `EVIDENCE/mtr-a-<run>.jsonl`, `EVIDENCE/mtr-b-<run>.jsonl`, `EVIDENCE/assertions-<run>.log`, `EVIDENCE/dependency-versions-<run>.log`
- Re-verified at (UTC): `2026-11-24T16:16:20Z` with `axios@1.21.1`/`follow-redirects@1.16.3`, and again under both dependency profiles at `2026-11-24T16:39:05Z` (declared) and `2026-11-24T16:39:24Z` (upstream lockfile `axios@1.20.0`/`follow-redirects@1.16.0`). All `repro/assert-results.sh` checks passed; transcripts: `EVIDENCE/assertions-20261124T163905Z.log`, `EVIDENCE/assertions-20261124T163924Z.log`.

---

## MTR-001 — Potential resolver split between Bun transport and Node policy check

**Status: INCONCLUSIVE / NOT REPRODUCED**

- Verified at (UTC): `2026-11-24T14:39:22Z` (simulated run only)
- Code-level suspicion:
  - `source/src/lib/http/ssrf/src/index.ts` uses `Bun.dns.lookup` for transport resolution/pinning.
  - `packages/network/src/network/egressPolicy.ts:5` imports `lookup` from `node:dns/promises` for policy resolution.
  - Bun's resolver has its own cache (`Bun.dns`); Node's resolver is independent. Divergence could allow policy to approve one IP while the transport connects to another.
- What was demonstrated:
  - A harness-only patch toggled `Bun.dns.lookup('localhost')` between `127.0.0.1` (policy view) and `1.1.1.2` (transport view).
  - Simulated run produced:
    - `NODE_POLICY_RESOLUTION [{"address":"127.0.0.1","family":4}]`
    - `TRANSPORT_IP 1.1.1.2 IS_PUBLIC true`
    - `POLICY_CHECK_TRANSPORT_IP` → `egress_policy_blocked`
    - `POLICY_CHECK_POLICY_IP "ALLOWED"`
    - `SAFEFETCH_STATUS 200`
    - `SAFEFETCH_BODY {"access_token":"C","token_type":"Bearer","received":true}`
- Why this is not `REPRODUCED`:
  - The divergence was injected by patching the resolver, not produced by real Bun vs Node resolver behavior.
  - No real DNS server/cache divergence was demonstrated. `Bun.dns.setServers` port syntax could not be established in this environment; `dnslib` is unavailable.
  - The result is a code-path hypothesis, not a production exploit.
- Negative control: with both resolvers returning the same IP, policy and transport agree and `safeFetch` blocks the disallowed IP.
- Evidence:
  - `EVIDENCE/mtr001-clean-20261124T143922Z.log` (simulated success)
  - `EVIDENCE/mtr001-clean-20261124T143837Z.log` (failed control; policy saw transport IP)
  - `EVIDENCE/mtr001-c-received.jsonl`

---

## Cross-cutting observations

- `getAxiosEgressOptions` is not a policy enforcement point. In direct mode it returns `getAxiosSsrfFilter`, whose `checkIp` rejects non-`unicast` ranges, but the filter did not stop the reserved IP literal used here. The actual policy assertion is the control that `refreshAccessToken` omits.
- `exchangeCodeForTokens` sets `maxRedirects: 5`; `follow-redirects` follows cross-host redirects without invoking the policy assertion again. The reproduced redirect status is `307`; other statuses were not separately exercised.
- MTR-003 was verified under both dependency profiles: declared `axios@1.21.1`/`follow-redirects@1.16.3` (run_id `20261124T163905Z`) and upstream lockfile `axios@1.20.0`/`follow-redirects@1.16.0` (run_id `20261124T163924Z`). Both reproduced the `307` credential-forwarding path. Upstream `bun.lock`/root override resolve the latter pair while workspace packages declare `axios@^1.21.1`; see `PATCHES/README.md` and `ENVIRONMENT/dependencies.txt`.
- In on-prem gateway mode (`isGatewayEgress() === true`), the gateway is expected to enforce the signed grant policy. These findings are specific to direct/cloud mode and to code paths that bypass the gateway.
- No files in `upstream-verify/` were modified. Only the disposable harness and mock servers were used.

## Artifact hashes

See `SHA256SUMS` (generated after this ledger). Key hashes:

| Artifact | SHA-256 |
|---|---|
| `EVIDENCE/mtr002-clean-20261124T143434Z.log` | `235c7be20f35e9dc19b050bf352663d884ecc87d0e9ed1c625d622ded206e7b3` |
| `EVIDENCE/mtr002-b-received.jsonl` | `d6ee75bed09a7419cf89a52e083dea07687898772fa210dbfecfd8adef87b530` |
| `EVIDENCE/mtr003-clean-20261124T143508Z.log` | `017f4076d206d4bfc073616e5d72ff3ce5f47a1c6ea4d6215b7426e08e346570` |
| `EVIDENCE/mtr003-a-received.jsonl` | `874c5611c5501e2d282609bdb9291f503fb63551396fdb265dabf63f4bba09b6` |
| `EVIDENCE/mtr003-b-received.jsonl` | `61181ece869cfd1a33a4288e00567bc376db3175ea77db6a8828aae72646f243` |
| `EVIDENCE/mtr001-clean-20261124T143922Z.log` | `1d03864a27b98608d84e2dda56210aa2db12811572e02b0a8f37d92562f41fc2` |
| `EVIDENCE/mtr001-c-received.jsonl` | `45c8d6f0cf456509659683c97674e4a9e581a6d44be15cbdfc49292dcec0bd3b` |
| `EVIDENCE/dependency-versions-20261124T161620Z.log` | `aa55485f55721d4143d21a13aeec35278a9149a5d5ed38a4d9e2822aa5d41b9c` |
| `EVIDENCE/mtr002-rerun-20261124T161620Z.log` | `513fa7c2a5668c5554755ae09bba6b309e9969333e4c9bab43f042a7a0b9e486` |
| `EVIDENCE/mtr002b-rerun-20261124T161620Z.log` | `ab79352f356247b6aa2540d43705eaba87fec8227c4069ae48cea00c43e3f1dc` |
| `EVIDENCE/mtr003-rerun-20261124T161620Z.log` | `6d42e1ae1e81fb014996cd019b73930a4b1c790d21083e7535b568cbfb33dd06` |
| `EVIDENCE/mtr-a-20261124T161620Z.jsonl` | `affb3853f235bd1178dfc923415453b98fe33467be8130c315f8715bb27efa04` |
| `EVIDENCE/mtr-b-20261124T161620Z.jsonl` | `7e605b6b477b2bb08787e9594ad5e9dd9264404f4988f1fa9b13881e4e94e34e` |
| `EVIDENCE/assertions-20261124T163905Z.log` | `a57328d216b10902282d02403c079832526bed46fb73a2bc7cbc276c000ac201` |
| `EVIDENCE/assertions-20261124T163924Z.log` | `e80cdae5c8ede66f74e690b372560d4a66bf2c7c6657c3a7307578e769dcf4c1` |
| `EVIDENCE/dependency-versions-20261124T163905Z.log` | `783790bcd9741849a2a0ebef05fc2dbd0e379d2b0fff40eb3840bdabbb1df358` |
| `EVIDENCE/dependency-versions-20261124T163924Z.log` | `fe10b6a12c8b7d8cd6f23aad24e61d9fbfff750cf21d0d9ccfbb8cb1c26e7b47` |
| `EVIDENCE/mtr002-rerun-20261124T163905Z.log` | `513fa7c2a5668c5554755ae09bba6b309e9969333e4c9bab43f042a7a0b9e486` |
| `EVIDENCE/mtr002-rerun-20261124T163924Z.log` | `513fa7c2a5668c5554755ae09bba6b309e9969333e4c9bab43f042a7a0b9e486` |
| `EVIDENCE/mtr002b-rerun-20261124T163905Z.log` | `ab79352f356247b6aa2540d43705eaba87fec8227c4069ae48cea00c43e3f1dc` |
| `EVIDENCE/mtr002b-rerun-20261124T163924Z.log` | `ab79352f356247b6aa2540d43705eaba87fec8227c4069ae48cea00c43e3f1dc` |
| `EVIDENCE/mtr003-rerun-20261124T163905Z.log` | `6d42e1ae1e81fb014996cd019b73930a4b1c790d21083e7535b568cbfb33dd06` |
| `EVIDENCE/mtr003-rerun-20261124T163924Z.log` | `6d42e1ae1e81fb014996cd019b73930a4b1c790d21083e7535b568cbfb33dd06` |
| `EVIDENCE/mtr-a-20261124T163905Z.jsonl` | `d04151c4cacf689d3525ceeaf7778832046d47c315b2cc2617f00f3fcea4a7a6` |
| `EVIDENCE/mtr-a-20261124T163924Z.jsonl` | `5b17bb206f80c6f31ea66acec8db93bb13badb2142ce43ee1f48eb128f2dc48c` |
| `EVIDENCE/mtr-b-20261124T163905Z.jsonl` | `bd9948682edb15bfd3db5d5a4cb4f4fa8719edc19b7c9ebd86e41d641f08deb1` |
| `EVIDENCE/mtr-b-20261124T163924Z.jsonl` | `499c4b51e560f3643dac6c39231a0b2fde06f5e99a14555275291a8e69eef992` |

# MTR-003 — OAuth token exchange follows cross-host redirect without policy re-check

**Status:** REPRODUCED  
**Severity:** Medium (CVSS 3.1 6.5: `AV:N/AC:L/PR:N/UI:R/S:U/C:H/I:N/A:N`)  
**Target:** `metorial/metorial-platform` @ `981990d00bc1cdd249825a50760da1c4df65ae92`

## Summary

`exchangeCodeForTokens` validates the initial `tokenEndpoint` against the egress policy, then calls axios with `maxRedirects: 5`. A `307` redirect to a different host is followed without re-validating the redirect target; the demonstrated case preserves the POST body. The client secret and authorization code are forwarded to the disallowed host. Other redirect statuses were not separately exercised.

## Root cause

- `packages/oauth-utils/src/oauthUtils.ts:159-170`:
  ```ts
  await assertUrlAllowedByEgressPolicy({ url: tokenEndpoint, egressPolicy: egress.egressPolicy });
  let response = await axios.post<TokenResponse>(tokenEndpoint, body.toString(), {
    headers,
    maxRedirects: 5,
    ...
    ...getAxiosEgressOptions(tokenEndpoint, egress)
  });
  ```
  The assertion covers only the first URL. `follow-redirects` handles the rest.
- `modules/oauth/src/services/oauth/remote/authorization.ts:296-334`:
  The exchange receives the real `serverInstanceConfiguration` policy, so the initial check is meaningful; the redirect is the gap.
- `packages/network/src/egress/axios.ts:6-7`:
  No policy-aware redirect hook.

## Preconditions

1. Direct/cloud egress mode.
2. Attacker controls the allowed token endpoint (or can make it return a redirect).
3. The exchange request contains an authorization code and client secret (standard OAuth code exchange).

## Proof

Policy: allow only `198.51.100.10/32:80`. Initial endpoint `http://198.51.100.10/redirect-token` returns `307 Location: http://198.51.100.20/token`.

```bash
cd /home/teycir/Repos/memorial-cve/source-harness
METORIAL_SETTINGS_MODE=collect bun pocs/mtr003-redirect-policy-bypass.ts
```

Observed:

```text
INITIAL_POLICY_CHECK "ALLOWED"
REDIRECT_TARGET_POLICY_CHECK {"name":"Error","code":"egress_policy_blocked","message":"Metorial Magic Network: Remote URL is not allowed by the connection egress policy"}
EXCHANGE_REDIRECT_RESULT {"access_token":"B","token_type":"Bearer","received":true}
```

Disallowed redirect target received:

```http
POST /token HTTP/1.1
Host: 198.51.100.20
Content-Type: application/x-www-form-urlencoded
User-Agent: Metorial (https://metorial.com)

grant_type=authorization_code&code=MTR_CODE_003_DO_NOT_USE&redirect_uri=http%3A%2F%2Flocalhost%2Fcallback&client_id=mtr-client-003&client_secret=MTR_SECRET_003_DO_NOT_USE
```

The allowed initial endpoint also received the same body before returning the redirect.

Negative controls:
- Direct policy check of the redirect target is blocked.
- The initial endpoint is allowed.
- The bypass occurs only through the redirect.

Evidence:
- `EVIDENCE/mtr003-clean-20261124T143508Z.log`
- `EVIDENCE/mtr003-a-received.jsonl`
- `EVIDENCE/mtr003-b-received.jsonl`
- `EVIDENCE/mtr003-rerun-20261124T161620Z.log`, `EVIDENCE/mtr-a-20261124T161620Z.jsonl`, `EVIDENCE/mtr-b-20261124T161620Z.jsonl` — run-scoped rerun; demonstrated status is `307` only
- Dual-profile reruns: run_id `20261124T163905Z` (declared `axios@1.21.1`) and `20261124T163924Z` (upstream lockfile `axios@1.20.0`) — `EVIDENCE/mtr003-rerun-<run>.log`, `EVIDENCE/mtr-a-<run>.jsonl`, `EVIDENCE/mtr-b-<run>.jsonl`, `EVIDENCE/assertions-<run>.log`, `EVIDENCE/dependency-versions-<run>.log`.

Verified at (UTC): `2026-11-24T14:35:08Z`; reruns `2026-11-24T16:16:20Z`, `2026-11-24T16:39:05Z` (declared), `2026-11-24T16:39:24Z` (upstream lockfile).

## Impact

A tenant egress policy that allowlists a single OAuth endpoint can be bypassed by that endpoint returning a `307` redirect to a different host. The authorization code and client secret are forwarded. This enables credential theft, code interception, and communication with internal or policy-disallowed services if the redirect target is reachable.

The CVSS `PR:N` score models an attacker who operates or compromises an endpoint already allowed by the tenant policy; that attacker needs no Metorial account or tenant role. It does not model an attacker who must convince a tenant administrator to add a new malicious endpoint; that prerequisite would change the assessment. The attack requires the victim user to complete the OAuth authorization flow (UI:R).

`getUserProfile()` has the same assert-then-redirect pattern and is a credible related exposure for Bearer-token forwarding, but it was not independently exercised in the supplied PoC.

## Fix

1. Set `maxRedirects: 0` for OAuth token requests; OAuth token endpoints should not redirect.
2. If redirects are required, implement a `beforeRedirect` hook that runs `assertUrlAllowedByEgressPolicy` on every `Location` before following it, and reject cross-origin redirects.
3. Strip credentials on cross-origin redirects (do not forward `client_secret`, code, or refresh token).
4. Add a regression test with an allowed endpoint returning `307` to a disallowed host; expect `egress_policy_blocked` and no request to the target.
5. Apply the same redirect policy to `refreshAccessToken`, `getUserProfile`, and any other axios OAuth calls.

# Network Call Inventory — OAuth / Egress Paths

Generated (UTC): 2026-11-24T14:44:08Z  
Revision: `981990d00bc1cdd249825a50760da1c4df65ae92`

| Call site | Method / target | Policy assertion | Redirects | Credentials in body | Notes |
|---|---|---|---|---|---|
| `OAuthUtils.exchangeCodeForTokens` | `POST {token_endpoint}` | Yes, initial URL only (`oauthUtils.ts:159-170`) | `maxRedirects: 5` | `client_secret` (post auth), code | MTR-003: redirect target not re-checked |
| `OAuthUtils.refreshAccessToken` | `POST {token_endpoint}` | **No** (`oauthUtils.ts:206-272`) | `maxRedirects: 5` | `client_secret`, `refresh_token` | MTR-002: policy omitted; egress context has no policy |
| `OAuthUtils.getUserProfile` | `GET {userinfo_endpoint}` | Yes (`oauthUtils.ts:284`) | `maxRedirects: 5` | Bearer token in header | Not tested for redirect bypass |
| `OAuthUtils.registerClient` | `POST {registration_endpoint}` | No | default | registration payload | Not in scope |
| `safeFetch` (fetch path) | `fetch(input)` | Yes via `assertUrl` (`fetchSsrf.ts:70-79`) | `maxRedirects` option | caller-defined | Resolver split hypothesis (MTR-001) |
| `getAxiosEgressOptions` | N/A | No | N/A | N/A | Returns SSRF agent or gateway agents only (`egress/axios.ts:6-7`) |

## Egress context construction

- Exchange: `authorization.ts:296-299` passes `tenant` + `serverInstanceConfiguration` → policy present.
- Refresh: `authToken.ts:93` passes `tenant` only → `egressPolicy` null.
- `createEgressContext` maps `tenantId = functionBayTenantId ?? identifier` and optional `serverInstanceConfiguration`; see `packages/network/src/egress/context.ts`.

## Transport behavior

- Direct/cloud mode: `isGatewayEgress() === false`; axios uses `getAxiosSsrfFilter`.
- On-prem gateway mode: `isGatewayEgress() === true`; axios uses `getGatewayAxiosAgents`; gateway enforces the signed grant policy.
- `axios` installed version: `1.20.0` (package range `^1.21.1`; lockfile stale).
- Bun adapter: `http` (`getAdapter(...).name === "http"`).

## Mock topology

- `mtr-net` `198.51.100.0/24`: `mtr-a` `.10`, `mtr-b` `.20`.
- `mtr-net-unicast` `1.1.1.0/24`: host `1.1.1.1`, `mtr-c` `1.1.1.2`.
- Mock server roles: A returns `307` for `/redirect-token*`; B/C return `200` with `access_token` equal to role.

# Fix status — verified 2026-12-02T17:58:34Z

**Verdict: NOT FIXED** (MTR-002, MTR-003)

- Upstream `dev`: `ea271a91e66d73ce9b14fe5fe4bb90ba7676a7bd`; audited revision `981990d0`.
- MTR-002: `refreshAccessToken` still has no `assertUrlAllowedByEgressPolicy`; only `getAxiosEgressOptions` → `getAxiosSsrfFilter` (unicast-range filter, not tenant allowlist).
- MTR-003: `exchangeCodeForTokens` still sends with `maxRedirects: 5` and no per-hop policy hook.
- No commits to `oauthUtils.ts` after the audited revision (last: `e9a593cc`, 2026-11-20).

Evidence: `$HOME/BugBounty/fix-status/20261202/175756/evidence/metorial-oauthUtils-main.ts`.

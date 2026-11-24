# MTR-001 — Potential DNS resolver split (INCONCLUSIVE)

**Status:** INCONCLUSIVE / NOT REPRODUCED  
**Severity:** Not assigned  
**Target:** `metorial/metorial-platform` @ `981990d00bc1cdd249825a50760da1c4df65ae92`

## Hypothesis

The transport SSRF layer resolves hostnames with `Bun.dns.lookup` (and pins the result), while the egress policy layer resolves with `node:dns/promises`. If the two resolvers diverge — for example through Bun's DNS cache, a cache-poisoning/rebinding condition, or different resolver configuration — policy could approve IP A while the transport connects to IP B.

## Code evidence

- `source/src/lib/http/ssrf/src/index.ts`: `safeFetch` resolves with `Bun.dns.lookup` and connects to the pinned address.
- `packages/network/src/network/egressPolicy.ts:5`: imports `lookup` from `node:dns/promises`; `assertUrlAllowedByEgressPolicy` resolves independently at line ~63 and throws at line ~100.
- `packages/network/src/http/fetchSsrf.ts:70-79`: passes `assertUrl` into `ssrfSafeFetch`, so policy and transport each resolve.

## What was demonstrated

A harness-only patch toggled `Bun.dns.lookup('localhost')` between `127.0.0.1` (policy view) and `1.1.1.2` (transport view). With the policy allowing only `127.0.0.1/32:80`:

```text
NODE_POLICY_RESOLUTION [{"address":"127.0.0.1","family":4}]
TRANSPORT_IP 1.1.1.2 IS_PUBLIC true
POLICY_CHECK_TRANSPORT_IP {"name":"Error","code":"egress_policy_blocked",...}
POLICY_CHECK_POLICY_IP "ALLOWED"
SAFEFETCH_STATUS 200
SAFEFETCH_BODY {"access_token":"C","token_type":"Bearer","received":true}
```

The transport reached `1.1.1.2` while policy approved `127.0.0.1`.

## Why this is not REPRODUCED

- The divergence was injected by patching the resolver. It was not produced by real Bun vs Node resolver behavior.
- No real DNS server/cache divergence was demonstrated. `Bun.dns.setServers` port syntax could not be established in this environment; `dnslib` is unavailable.
- The result is a code-path hypothesis, not a production exploit.
- With both resolvers returning the same IP, policy and transport agree and the request is blocked.

## Evidence

- `EVIDENCE/mtr001-clean-20261124T143922Z.log` (simulated success)
- `EVIDENCE/mtr001-clean-20261124T143837Z.log` (failed control; policy saw the transport IP)
- `EVIDENCE/mtr001-c-received.jsonl`

Verified at (UTC): `2026-11-24T14:39:22Z` (simulated only).

## Next step to prove or disprove

Run two local DNS servers on separate ports, point Bun's resolver at one and Node's at the other, and use a hostname (not `localhost`) that returns different A records. If Bun and Node can be configured independently and the divergence is stable, rerun the harness without patching `Bun.dns.lookup`. Until then, keep this as an unproven hypothesis.

## Fix (defense in depth)

- Use a single resolution result for both policy and transport: resolve once, validate the resolved IP, then connect to that pinned IP with the original Host/SNI.
- If that is not possible, make the policy resolver authoritative and pass its resolved address to the transport.
- Disable or tightly bound Bun's DNS cache for security-sensitive egress; treat cache entries as untrusted.

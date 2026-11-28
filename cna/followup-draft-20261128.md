# Follow-up draft — evidence bundle for the 2026-11-24 disclosure

Status: **draft, not sent.** The resend stored at `vendor-notice-20261124T172728Z.eml` carried no attachment, so Metorial has the write-up but not the reproduction material. This closes that gap.

## Facts to keep straight

- Original report sent 2026-11-24 17:19:47Z to `security@metorial.com` (bounced, unknown mailbox).
- Re-sent 2026-11-24 17:27:28Z to `hey@metorial.com` — delivered, **text only**.
- Evidence bundle referenced in both messages: `memorial-cve.zip` (the repository as a ZIP, `.git/` excluded).
- Package contents: `REPORT.md`, `EVIDENCE_LEDGER.md`, `FINDINGS/`, `DISCLOSURE/`, `EVIDENCE/`, `TESTS/pocs/`, `repro/`, `SHA256SUMS`.

## Draft email

> **To:** hey@metorial.com
> **Subject:** Re: Responsible disclosure: OAuth egress policy bypass in token refresh and token exchange (2 findings, reproducible) — evidence bundle
>
> Hello Metorial Security Team,
>
> Following up on my report of 24 November (two findings: MTR-002, OAuth refresh bypassing the tenant egress policy; MTR-003, token exchange following a cross-host redirect without re-checking the policy).
>
> The message I sent to this address was text only — the attachment did not go with it — so the reproduction material never reached you. It is attached now as `memorial-cve.zip`, and the same material is published at https://github.com/Teycir/memorial-cve (README, per-finding write-ups, PoCs, run logs, and SHA-256 manifests).
>
> The bundle contains:
>
> - `REPORT.md` — summary, scope, findings, impact, remediation
> - `EVIDENCE_LEDGER.md` — per-finding observations and negative controls
> - `FINDINGS/` and `DISCLOSURE/` — one write-up and one submission draft per finding
> - `TESTS/pocs/`, `repro/` — the PoCs and the harness that rebuilds them (`./repro/run-all.sh`, verified end to end)
> - `EVIDENCE/` — run transcripts and mock-server records
> - `SHA256SUMS` — hashes for every file in the pack
>
> Both findings were reproduced against `metorial-platform` at `981990d00bc1cdd249825a50760da1c4df65ae92` using local Docker mock endpoints only; no production or third-party system was contacted, and the mocks sit on TEST-NET-2 (`198.51.100.0/24`).
>
> The suggested fixes are: call `assertUrlAllowedByEgressPolicy` in `refreshAccessToken`; set `maxRedirects: 0` for OAuth token requests (or re-validate every `Location` and strip credentials on cross-origin redirects); and route all OAuth HTTP calls through a wrapper that enforces policy for refresh, registration, discovery and profile alike.
>
> Happy to provide anything else that helps you reproduce it. If a fixed release ships, I would appreciate a note so the record can be updated.
>
> Regards,
> Teycir

## Before sending

1. Rebuild the ZIP from the repository at its current commit so the attachment matches the published tree, and check it against `SHA256SUMS`.
2. Confirm the attachment survives; the earlier failure suggests size or Protonmail handling. If it fails again, send the repository link alone rather than nothing.
3. After sending, store the message as `cna/vendor-notice-<UTC>.eml` here and add it to the timeline and `SHA256SUMS`.

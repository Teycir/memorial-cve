# Local Reproduction

All endpoints are local Docker mocks. No third-party or production traffic.

## Topology

- `mtr-net` `198.51.100.0/24`: `mtr-a` `.10`, `mtr-b` `.20`.
- `mtr-net-unicast` `1.1.1.0/24`: host `1.1.1.1`, `mtr-c` `1.1.1.2` (MTR-001 only).
- Mock server: `TESTS/mock/mock-oauth-server.js`; `ROLE=A|B|C`, `PORT`, `LOG_PATH`, `RUN_ID`.

## Run

Self-contained reproduction (builds the harness, starts mocks, runs the PoCs,
prints a verdict, tears down):

```bash
./repro/run-all.sh                  # declared profile: axios 1.21.1
./repro/run-all.sh --upstream-deps  # upstream lockfile profile: axios 1.20.0
```

Runs three PoCs (`mtr002`, function-level `mtr002b` policy-tightening, `mtr003`),
then `repro/assert-results.sh` verifies every expected condition — refresh
reaching the disallowed host, redirect forwarding credentials, negative controls,
and exact credential pairs present in this run's mock request logs — and exits
non-zero on any failure. Each run writes mock records to `repro/logs/run-<UTC>/`
with a `run_id`, then copies them to `EVIDENCE/mtr-{a,b,c}-<UTC>.jsonl`; assertions
only accept records carrying that run's `run_id`, so stale logs cannot satisfy
them. The assertion transcript is saved to `EVIDENCE/assertions-<UTC>.log`, and
the resolved dependency check to `EVIDENCE/dependency-versions-<UTC>.log`.

This clones `metorial/metorial-platform` at the pinned commit into
`source-harness/` (or verifies an existing checkout is at that commit before
reusing it), applies the harness-only patches described in
`PATCHES/README.md` (automated by `repro/setup-harness.sh` +
`repro/strip_deps.py`), runs `bun install` and Prisma generate, brings up the
Docker mocks via `repro/docker-compose.yml`, and executes the PoCs. Requires
`git`, `bun`, `python3`, `docker compose`, and registry access. Use
`./repro/run-all.sh --quick` to skip harness setup on reruns; use
`--upstream-deps`/`--declared-deps` to select the dependency profile. With
`--quick`, setup is skipped and the dependency check fails if the existing
harness does not match the selected profile.

Manual equivalent, if the harness already exists:

```bash
cd source-harness
export METORIAL_SETTINGS_MODE=collect
bun pocs/mtr002-refresh-policy-bypass.ts | tee ../EVIDENCE/mtr002-rerun.log
bun pocs/mtr002b-policy-tightening.ts | tee ../EVIDENCE/mtr002b-rerun.log
bun pocs/mtr003-redirect-policy-bypass.ts | tee ../EVIDENCE/mtr003-rerun.log
```

The original runs used a disposable `source-harness` checkout of commit
`981990d00bc1cdd249825a50760da1c4df65ae92`. Recorded logs are in `EVIDENCE/`;
do not overwrite them — reruns write `*-rerun-<UTC>.log`,
`mtr-{a,b,c}-<UTC>.jsonl`, `dependency-versions-<UTC>.log`, and
`assertions-<UTC>.log` files.

MTR-001 is a simulation only; see `FINDINGS/MTR-001-dns-resolver-mismatch/README.md`. Do not mark it reproduced.

## Expected

- MTR-002: `REFRESH_RESULT` has `ok:true` and `access_token:"B"`; `POLICY_CHECK_B` is `egress_policy_blocked`.
- MTR-002b (function-level): `POLICY_AT_CONNECT` is `ALLOWED`; `POLICY_AFTER_TIGHTEN` is `egress_policy_blocked`; `REFRESH_AFTER_TIGHTEN` has `ok:true` and `access_token:"B"`.
- MTR-003: `INITIAL_POLICY_CHECK` is `ALLOWED`; `REDIRECT_TARGET_POLICY_CHECK` is `egress_policy_blocked`; `EXCHANGE_REDIRECT_RESULT` has `access_token:"B"`.
- MTR-001: simulated `SAFEFETCH_STATUS 200` only; not a production proof.

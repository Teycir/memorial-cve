# Harness-Only Changes

No files in `upstream-verify/` were modified. The disposable `source-harness`
copy is rebuilt by `repro/setup-harness.sh`; harness-only changes there include
manifest/lockfile edits and dependency stripping, detailed below. All are
automated:

- Sparse checkout limited to `src/lib`, `src/metorial`, `src/control`,
  `src/tooling`, `src/slates`, `src/platform`, `src/products/integrations`,
  `src/products/runtime` — the directories in the PoC import graph.
- Root `workspaces` pruned to glob patterns plus directories that exist in the
  sparse checkout (removes stale `clients/metorial-node/packages/util-endpoint`
  and absent `clients/*`, `src/platform/*` literal entries).
- `repro/strip_deps.py` removes dependency entries that cannot resolve in this
  checkout — enterprise/submodule packages (`@metorial-outpost/*`,
  `@metorial-subspace/*`, `@fixture/*`, `object-storage-client`,
  `@metorial/consumer-sdk`, `@metorial/dashboard-sdk`, and similar) — iterating
  `bun install` until it succeeds. Declarations only; no source edits.
- `repro/run-all.sh`/`repro/setup-harness.sh` support
  `DEPENDENCY_PROFILE=declared|upstream` (CLI: default or `--upstream-deps`).
  The `declared` profile pins `axios@1.21.1` and `follow-redirects@1.16.3`,
  satisfying the `^1.21.1` ranges declared by `oauth-utils` and `network`.
  The `upstream` profile pins `axios@1.20.0` and `follow-redirects@1.16.0`,
  matching the upstream root override/`bun.lock` resolution. Both profiles were
  executed and reproduced MTR-002/MTR-003.
- The upstream root manifest/lockfile are internally inconsistent for this
  dependency: workspace packages declare `axios@^1.21.1`, while the upstream
  root override and `bun.lock` resolve `axios@1.20.0` /
  `follow-redirects@1.16.0`. Testing both profiles covers the declared range
  and the exact upstream-resolved versions.
- Upstream `bun.lock` is `lockfileVersion: 3`; bun 1.3.9 does not consume it
  for this sparse harness and regenerates a `lockfileVersion: 1` file during
  install. `run-all.sh` verifies the installed `axios`/`follow-redirects`
  versions for the selected profile before running the PoCs and writes
  `EVIDENCE/dependency-versions-<UTC>.log`.
- Generated Prisma Client 7.10.1 into `mcp-runtime/db/prisma/generated`.
- Added `pocs/mtr00{1,2,3}-*.ts` (from `TESTS/pocs/`) and `mock/` (from
  `TESTS/mock/`).

These changes are not part of the vulnerability and are not proposed as
upstream fixes.

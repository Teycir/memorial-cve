#!/usr/bin/env bash
# One-command reproduction for MTR-002 and MTR-003.
#
#   ./repro/run-all.sh                  # declared-range deps: axios 1.21.1
#   ./repro/run-all.sh --upstream-deps  # upstream lockfile deps: axios 1.20.0
#   ./repro/run-all.sh --quick          # skip setup if harness already built
#
# Exits non-zero if any expected condition is not met. Brings up local Docker
# mocks only. No third-party or production traffic.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
HARNESS="$ROOT/source-harness"
EVIDENCE="$ROOT/EVIDENCE"

QUICK=0
DEPENDENCY_PROFILE="${DEPENDENCY_PROFILE:-declared}"
for arg in "$@"; do
  case "$arg" in
    --quick) QUICK=1 ;;
    --upstream-deps) DEPENDENCY_PROFILE=upstream ;;
    --declared-deps) DEPENDENCY_PROFILE=declared ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done
case "$DEPENDENCY_PROFILE" in
  declared) EXPECTED_AXIOS="1.21.1"; EXPECTED_FOLLOW="1.16.3" ;;
  upstream) EXPECTED_AXIOS="1.20.0"; EXPECTED_FOLLOW="1.16.0" ;;
  *) echo "unknown DEPENDENCY_PROFILE: $DEPENDENCY_PROFILE" >&2; exit 2 ;;
esac
export DEPENDENCY_PROFILE EXPECTED_AXIOS EXPECTED_FOLLOW

TS="$(date -u +%Y%m%dT%H%M%SZ)-$RANDOM$RANDOM"
mkdir -p "$EVIDENCE" "$HERE/logs"

if [ ! -d "$HARNESS/src/products/integrations/services/mcp-runtime" ] || [ "$QUICK" != "1" ]; then
  bash "$HERE/setup-harness.sh" "$HARNESS" || exit 1
fi

COMMIT="981990d00bc1cdd249825a50760da1c4df65ae92"
ACTUAL_COMMIT="$(git -C "$HARNESS" rev-parse HEAD)" || exit 1
if [ "$ACTUAL_COMMIT" != "$COMMIT" ]; then
  echo "Wrong source revision: $ACTUAL_COMMIT (expected $COMMIT)" >&2
  exit 1
fi
echo "source revision verified: $ACTUAL_COMMIT"
# Documented harness modifications are limited to package manifests and the
# lockfile (workspace pruning, dep stripping, profile pins). Any other tracked
# modification means the checkout no longer matches the audited source.
for f in $(git -C "$HARNESS" ls-files -m -d); do
  case "$f" in
    package.json|*/package.json|bun.lock|bun.lockb) ;;
    *) echo "unexpected harness modification: $f" >&2; exit 1 ;;
  esac
done

echo "== dependency versions (profile=$DEPENDENCY_PROFILE) =="
(cd "$HARNESS" && bun -e 'const a=require("axios/package.json").version; const f=require("follow-redirects/package.json").version; console.log(`profile=${process.env.DEPENDENCY_PROFILE} axios=${a} follow-redirects=${f}`); if (a !== process.env.EXPECTED_AXIOS || f !== process.env.EXPECTED_FOLLOW) process.exit(1)') \
  | tee "$EVIDENCE/dependency-versions-$TS.log" || exit 1

echo "== mock endpoints =="
RUN_ID="$TS"
LOG_DIR="run-$TS"
RUN_LOG_DIR="$HERE/logs/$LOG_DIR"
if [ -e "$RUN_LOG_DIR" ]; then
  echo "run log dir already exists: $RUN_LOG_DIR" >&2
  exit 1
fi
mkdir "$RUN_LOG_DIR"
export RUN_ID LOG_DIR

docker compose -f "$HERE/docker-compose.yml" up -d --wait || exit 1
trap 'docker compose -f "$HERE/docker-compose.yml" down' EXIT
sleep 1

cd "$HARNESS" || exit 1
export METORIAL_SETTINGS_MODE=collect
STATUS=0

echo "== MTR-002 (refresh policy bypass) =="
bun pocs/mtr002-refresh-policy-bypass.ts | tee "$EVIDENCE/mtr002-rerun-$TS.log" || STATUS=1

echo "== MTR-002 scenario 3 (policy tightened after connect) =="
bun pocs/mtr002b-policy-tightening.ts | tee "$EVIDENCE/mtr002b-rerun-$TS.log" || STATUS=1

echo "== MTR-003 (redirect policy bypass) =="
bun pocs/mtr003-redirect-policy-bypass.ts | tee "$EVIDENCE/mtr003-rerun-$TS.log" || STATUS=1

for f in "$RUN_LOG_DIR"/*.jsonl; do
  [ -e "$f" ] || continue
  base="$(basename "$f" .jsonl)"
  cp "$f" "$EVIDENCE/${base}-$TS.jsonl"
done

echo
echo "== assertions =="
{
  echo "run_id=$TS"
  echo "dependency_profile=$DEPENDENCY_PROFILE"
  bash "$HERE/assert-results.sh" "$EVIDENCE" \
    "$EVIDENCE/mtr002-rerun-$TS.log" \
    "$EVIDENCE/mtr002b-rerun-$TS.log" \
    "$EVIDENCE/mtr003-rerun-$TS.log" \
    "$TS"
} 2>&1 | tee "$EVIDENCE/assertions-$TS.log" || STATUS=1

echo
if [ "$STATUS" -eq 0 ]; then
  echo "REPRODUCTION: BOTH FINDINGS REPRODUCED"
else
  echo "REPRODUCTION: FAILED (see assertions above)"
fi
exit "$STATUS"

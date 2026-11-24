#!/usr/bin/env bash
# Reconstruct the disposable source-harness for MTR-002 / MTR-003 reproduction.
#
# Clones metorial/metorial-platform at the pinned audited commit, checks out
# only the directories needed by the PoC import graph, removes workspace
# entries/dependencies that reference code absent from this checkout
# (enterprise/submodule packages), installs with bun, and generates the
# Prisma client. Target source files are never modified.
#
# Requirements: git, bun >= 1.2, python3, network access to github.com and
# registry.npmjs.org.
set -euo pipefail

REPO_URL="https://github.com/metorial/metorial-platform.git"
COMMIT="981990d00bc1cdd249825a50760da1c4df65ae92"
DEPENDENCY_PROFILE="${DEPENDENCY_PROFILE:-declared}"
case "$DEPENDENCY_PROFILE" in
  declared) AXIOS_VERSION="1.21.1"; FOLLOW_REDIRECTS_VERSION="1.16.3" ;;
  upstream) AXIOS_VERSION="1.20.0"; FOLLOW_REDIRECTS_VERSION="1.16.0" ;;
  *) echo "unknown DEPENDENCY_PROFILE: $DEPENDENCY_PROFILE" >&2; exit 2 ;;
esac
export DEPENDENCY_PROFILE AXIOS_VERSION FOLLOW_REDIRECTS_VERSION
HARNESS="${1:-source-harness}"
case "$HARNESS" in
  /*) ;;
  *) HARNESS="$PWD/$HARNESS" ;;
esac
HERE="$(cd "$(dirname "$0")" && pwd)"
AUDIT_ROOT="$(dirname "$HERE")"

if [ -d "$HARNESS/src/products/integrations/services/mcp-runtime" ]; then
  echo "harness already exists at $HARNESS"
else
  echo "== clone =="
  git clone --filter=blob:none "$REPO_URL" "$HARNESS"
  cd "$HARNESS"
  git sparse-checkout init --cone
  git sparse-checkout set \
    src/lib \
    src/metorial \
    src/control \
    src/tooling \
    src/slates \
    src/platform \
    src/products/integrations \
    src/products/runtime
  git checkout "$COMMIT"
fi
cd "$HARNESS"

ACTUAL_COMMIT="$(git rev-parse HEAD)"
if [ "$ACTUAL_COMMIT" != "$COMMIT" ]; then
  echo "Wrong source revision: $ACTUAL_COMMIT (expected $COMMIT)" >&2
  exit 1
fi
echo "source revision verified: $ACTUAL_COMMIT"

echo "== prune missing literal workspace dirs =="
python3 - <<'PY'
import json, os
pkg = json.load(open('package.json'))
keep = []
for w in pkg['workspaces']:
    if '*' in w or os.path.isdir(w):
        keep.append(w)
pkg['workspaces'] = keep
json.dump(pkg, open('package.json', 'w'), indent=2)
PY

echo "== pin dependency versions (profile=$DEPENDENCY_PROFILE) =="
python3 - <<'PY'
import json, os
pkg = json.load(open('package.json'))
pkg.setdefault('overrides', {}).update({
    'axios': os.environ['AXIOS_VERSION'],
    'follow-redirects': os.environ['FOLLOW_REDIRECTS_VERSION'],
})
json.dump(pkg, open('package.json', 'w'), indent=2)
PY

echo "== strip unresolvable workspace deps (iterative bun install) =="
python3 "$HERE/strip_deps.py"

echo "== prisma generate =="
cd src/products/integrations/services/mcp-runtime/db
bun run prisma:generate
cd "$HARNESS"

echo "== install PoCs and mock server =="
mkdir -p pocs mock
cp "$AUDIT_ROOT"/TESTS/pocs/*.ts pocs/
cp "$AUDIT_ROOT"/TESTS/mock/* mock/

echo "harness ready: $HARNESS"

#!/usr/bin/env bash
# Assert every expected condition from the MTR-002/MTR-003 reproduction logs.
# Exits 1 if any check fails. Usage:
#   assert-results.sh <evidence-dir> <mtr002-log> <mtr002b-log> <mtr003-log> <run-id>
set -uo pipefail

EVID="$1"; L2="$2"; L2B="$3"; L3="$4"; RUN_ID="$5"
MOCK_A="$EVID/mtr-a-$RUN_ID.jsonl"
MOCK_B="$EVID/mtr-b-$RUN_ID.jsonl"
fails=0

check() { # name, haystack-file, pattern
  if grep -q "$3" "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=$((fails+1)); fi
}

check_count() { # name, haystack-file, pattern, minimum-count
  local c
  c=$(grep -c "$3" "$2" 2>/dev/null) || c=0
  if [ "${c:-0}" -ge "$4" ]; then echo "PASS  $1 ($c)"; else echo "FAIL  $1 ($c < $4)"; fails=$((fails+1)); fi
}

# MTR-002: refresh reached disallowed host; policy check blocks; exchange blocked
check "mtr002 refresh ok"            "$L2"  'REFRESH_RESULT {"ok":true'
check "mtr002 refresh got token B"   "$L2"  '"access_token":"B"'
check "mtr002 policy check blocked"  "$L2"  'POLICY_CHECK_B {"name":"Error","code":"egress_policy_blocked"'
check "mtr002 exchange blocked"      "$L2"  'EXCHANGE_B {"name":"Error","code":"oauth_token_exchange_failed"'

# MTR-002b: endpoint allowed at connect, blocked after tightening, refresh still succeeds
check "mtr002b allowed at connect"        "$L2B" 'POLICY_AT_CONNECT "ALLOWED"'
check "mtr002b refresh at connect ok"     "$L2B" 'REFRESH_AT_CONNECT {"ok":true'
check "mtr002b blocked after tighten"     "$L2B" 'POLICY_AFTER_TIGHTEN {"name":"Error","code":"egress_policy_blocked"'
check "mtr002b refresh after still ok"    "$L2B" 'REFRESH_AFTER_TIGHTEN {"ok":true'
check "mtr002b refresh after got token B" "$L2B" 'REFRESH_AFTER_TIGHTEN {"ok":true,"response":{"access_token":"B"'

# MTR-003: initial allowed, redirect target blocked by policy, exchange followed redirect
check "mtr003 initial allowed"        "$L3" 'INITIAL_POLICY_CHECK "ALLOWED"'
check "mtr003 redirect target blocked" "$L3" 'REDIRECT_TARGET_POLICY_CHECK {"name":"Error","code":"egress_policy_blocked"'
check "mtr003 exchange got token B"   "$L3" 'EXCHANGE_REDIRECT_RESULT {"access_token":"B"'

# Mock-server records from THIS run only: run_id is embedded by mock-oauth-server.js.
# Credential checks require the exact refresh/code and client_secret in the same JSONL record.
check "mtr-a current run saw redirect endpoint" "$MOCK_A" "\"run_id\":\"$RUN_ID\".*redirect-token"
check "mtr-b current run saw mtr002 pair"        "$MOCK_B" "\"run_id\":\"$RUN_ID\".*refresh_token=MTR_REFRESH_002_DO_NOT_USE.*client_secret=MTR_SECRET_002_DO_NOT_USE"
check_count "mtr-b current run saw mtr002b pair" "$MOCK_B" "\"run_id\":\"$RUN_ID\".*refresh_token=MTR_REFRESH_002B_DO_NOT_USE.*client_secret=MTR_SECRET_002B_DO_NOT_USE" 2
check "mtr-b current run saw mtr003 pair"        "$MOCK_B" "\"run_id\":\"$RUN_ID\".*code=MTR_CODE_003_DO_NOT_USE.*client_secret=MTR_SECRET_003_DO_NOT_USE"

if [ "$fails" -gt 0 ]; then
  echo "ASSERTIONS FAILED: $fails"
  exit 1
fi
echo "ALL ASSERTIONS PASSED"

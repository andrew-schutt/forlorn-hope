#!/usr/bin/env bash
# Prints the balance report for the numbers currently in src/.
# To try other numbers, edit the constants in src/Game/Battle.elm,
# src/Game/Unit.elm or src/Game/Levels.elm, run this, then put them back.
set -euo pipefail
cd "$(dirname "$0")/../.."

target=tests/BalanceReport.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
cp tools/balance/BalanceReport.elm "$target"
trap 'rm -f "$target"' EXIT

# The report arrives as a test "failure", so elm-test's exit code is ignored.
output=$(npx elm-test "$target" 2>&1 || true)
# One failure per level, in any order: print them in order, and fail if
# any level is missing.
if ! awk '
  /BALANCE LEVEL [0-9]+ OF [0-9]+/ { level = $3; total = $5; next }
  /^ *$/ { level = 0 }
  level { sub(/^ */, ""); block[level] = block[level] $0 "\n" }
  END {
    if (!total) exit 1
    for (i = 1; i <= total; i++) if (block[i] == "") exit 1
    print "BALANCE REPORT (seed 2026 result, then wins over seeds 1-50)"
    for (i = 1; i <= total; i++) printf "%s", block[i]
  }' <<<"$output"; then
  echo "$output" >&2
  exit 1
fi

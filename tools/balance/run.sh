#!/usr/bin/env bash
# Prints the balance report for the numbers currently in src/.
# To try other numbers, edit the constants in src/Game.elm, src/Game/Unit.elm
# or src/Game/Level.elm, run this, then put them back.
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
if grep -q "BALANCE REPORT" <<<"$output"; then
  sed -n '/BALANCE REPORT/,/^ *$/p' <<<"$output" | sed 's/^ *//'
else
  echo "$output" >&2
  exit 1
fi

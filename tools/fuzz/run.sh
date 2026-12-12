#!/usr/bin/env bash
# The long fuzz run (Phase 7, item 3): weekly in CI (.github/workflows/
# long-fuzz.yml), or by hand. Runs every test with many more fuzz runs
# than the normal check (default 2000 a test, for the tests that don't
# set their own), plus LongFuzzTest.elm's longer, more crowded games.
#
# usage: tools/fuzz/run.sh [runs]
#
# elm-test prints the seed it used at the top; to replay a failure, copy
# LongFuzzTest.elm into tests/ and run the command it prints.
set -euo pipefail
cd "$(dirname "$0")/../.."
runs="${1:-2000}"
if ! [[ "$runs" =~ ^[1-9][0-9]*$ ]]; then
  echo "runs must be a positive whole number, not '$runs'" >&2
  exit 2
fi

target=tests/LongFuzzTest.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
cp tools/fuzz/LongFuzzTest.elm "$target"
trap 'rm -f "$target"' EXIT

npx elm-test --fuzz "$runs"

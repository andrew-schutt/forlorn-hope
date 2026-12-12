#!/usr/bin/env bash
# The quick local subset of elm-test, for `npm run check:quick`: every
# test file except the slow ones below (measured 2026-12-12, each run
# alone: GameFuzzTest 85 s before it was split out of GameTest,
# AllLevelsFuzzTest 22 s, ParArmyTest 11 s; every other file under 3 s).
# It is not the definition of done: `npm run check` runs everything.
set -euo pipefail
cd "$(dirname "$0")/.."

slow=(
  tests/GameFuzzTest.elm
  tests/Game/AllLevelsFuzzTest.elm
  tests/Game/ParArmyTest.elm
)
for file in "${slow[@]}"; do
  if [ ! -f "$file" ]; then
    echo "quick-tests: $file is gone; update the slow list in tools/quick-tests.sh" >&2
    exit 1
  fi
done

quick=()
while IFS= read -r file; do
  quick+=("$file")
done < <(find tests -name '*Test.elm' | sort | grep -vxF -f <(printf '%s\n' "${slow[@]}"))

echo "quick-tests: ${#quick[@]} files, leaving out ${#slow[@]} slow ones (${slow[*]})"
npx elm-test "${quick[@]}"

#!/usr/bin/env bash
# Army search: plays random armies on every level (or one) and prints the
# best found, the cheapest winner, and any army of a single kind that won.
#
# usage: tools/balance/search.sh [level name] [armies per level]
#   e.g. tools/balance/search.sh "Kill Zone" 150
#
# About 3 minutes for every level at 80 armies each.
set -euo pipefail
cd "$(dirname "$0")/../.."

only=${1:-}
count=${2:-80}

target=tests/ArmySearch.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
trap 'rm -f "$target"' EXIT

# Fill in the level and the count (the Elm file can't read arguments).
node -e '
const fs = require("fs");
const [only, count, from, to] = process.argv.slice(1);
let source = fs.readFileSync(from, "utf8");
const level = "onlyLevel : String\nonlyLevel =\n    \"\"\n";
const armies = "armiesPerLevel : Int\narmiesPerLevel =\n    80\n";
if (!source.includes(level) || !source.includes(armies)) {
  console.error("ArmySearch.elm no longer has the onlyLevel and armiesPerLevel lines this script fills in.");
  process.exit(1);
}
source = source
  .replace(level, "onlyLevel : String\nonlyLevel =\n    " + JSON.stringify(only) + "\n")
  .replace(armies, "armiesPerLevel : Int\narmiesPerLevel =\n    " + Number(count) + "\n");
fs.writeFileSync(to, source);
' "$only" "$count" tools/balance/ArmySearch.elm "$target"

# The report arrives as a test "failure", so elm-test's exit code is ignored.
output=$(npx elm-test "$target" 2>&1 || true)
if grep -q "ARMY SEARCH" <<<"$output"; then
  sed -n '/ARMY SEARCH/,$p' <<<"$output" | sed -n '1,/^TEST RUN/p' | grep -v "^TEST RUN" | sed 's/^    //'
else
  echo "$output" >&2
  exit 1
fi

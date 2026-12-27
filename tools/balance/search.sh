#!/usr/bin/env bash
# Army search: plays random armies on every level (or one) and prints the
# best found, the cheapest winner, and any army of a single kind that won.
#
# It also prints what each level's goals (budget left, survivors) could be.
#
# usage: tools/balance/search.sh [level name] [armies per level] [training]
#   e.g. tools/balance/search.sh "Kill Zone" 150
#        tools/balance/search.sh "" 80 "former latter"   (every kind trained so)
#
# About a minute for every level at 80 armies each, on 10 cores.
set -euo pipefail
cd "$(dirname "$0")/../.."

only=${1:-}
count=${2:-80}
trained=${3:-}

target=tests/ArmySearch.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
trap 'rm -f "$target"' EXIT

# Fill in the level and the count (the Elm file can't read arguments).
node -e '
const fs = require("fs");
const [only, count, trained, from, to] = process.argv.slice(1);
let source = fs.readFileSync(from, "utf8");
const level = "onlyLevel : String\nonlyLevel =\n    \"\"\n";
const armies = "armiesPerLevel : Int\narmiesPerLevel =\n    80\n";
const training = "trainedAs : String\ntrainedAs =\n    \"\"\n";
if (!source.includes(level) || !source.includes(training) || !source.includes(armies)) {
  console.error("ArmySearch.elm no longer has the onlyLevel, armiesPerLevel and trainedAs lines this script fills in.");
  process.exit(1);
}
source = source
  .replace(level, "onlyLevel : String\nonlyLevel =\n    " + JSON.stringify(only) + "\n")
  .replace(training, "trainedAs : String\ntrainedAs =\n    " + JSON.stringify(trained) + "\n")
  .replace(armies, "armiesPerLevel : Int\narmiesPerLevel =\n    " + Number(count) + "\n");
fs.writeFileSync(to, source);
' "$only" "$count" "$trained" tools/balance/ArmySearch.elm "$target"

# The report arrives as a test "failure", so elm-test's exit code is ignored.
output=$(npx elm-test "$target" 2>&1 || true)
# One failure per level, in any order: print them in order, and fail if any
# level is missing.
if ! awk '
  /ARMY SEARCH LEVEL [0-9]+ OF [0-9]+/ { level = $4; total = $6; next }
  /^ *$/ { level = 0 }
  level { sub(/^    /, ""); block[level] = block[level] $0 "\n" }
  END {
    if (!total) exit 1
    for (i = 1; i <= total; i++) if (block[i] == "") exit 1
    for (i = 1; i <= total; i++) printf "%s\n", block[i]
  }' <<<"$output"; then
  echo "$output" >&2
  exit 1
fi

#!/usr/bin/env bash
# Part of `npm run check`: keeps tools/ from rotting.
#
# - The balance report is formatted, compiles against the current game, and
#   still produces its table (it is run for real).
# - The long fuzz run's tests (tools/fuzz) are formatted and compile.
# - The browser scripts need Chrome and a running dev server, so they are
#   only syntax-checked here (and par-armies.json parsed). Run them by hand
#   after changing the HUD. Their shared helper, cdp.mjs, has tests of its
#   own that need no Chrome, which are run.
set -euo pipefail
cd "$(dirname "$0")/.."

npx elm-format --validate tools/balance tools/fuzz > /dev/null

node -e 'JSON.parse(require("fs").readFileSync("tools/browser/par-armies.json", "utf8"))'

for script in tools/browser/*.mjs tools/browser/scenarios/*.js; do
  node --check "$script"
done
# The browser scripts' shared helpers, tested with a stand-in for Chrome.
node --test tools/browser/cdp.test.mjs tools/browser/shard.test.mjs > /dev/null
# What is outdated, on made-up versions (no network).
node --test tools/deps/outdated.test.mjs > /dev/null
for script in tools/*.sh tools/*/*.sh; do
  bash -n "$script"
done

# The deploy to GitHub Pages runs only after every part of both checks
# passes, and only for pushes to main (Phase 9). The guard's own tests break
# each of its rules.
node tools/ci/deploy-guard.mjs
node --test tools/ci/deploy-guard.test.mjs tools/ci/check-part.test.mjs > /dev/null

tools/balance/run.sh > /dev/null

# The long fuzz run's own tests compile against the current game (running
# them takes minutes; CI does that weekly).
target=tests/LongFuzzTest.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
cp tools/fuzz/LongFuzzTest.elm "$target"
trap 'rm -f "$target"' EXIT
npx elm-test make "$target" > /dev/null
rm -f "$target"

# The army search compiles against the current game (running it takes
# minutes; run tools/balance/search.sh by hand after changing a level).
target=tests/ArmySearch.elm
if [ -e "$target" ]; then
  echo "$target already exists; remove it first." >&2
  exit 1
fi
cp tools/balance/ArmySearch.elm "$target"
trap 'rm -f "$target"' EXIT
npx elm-test make "$target" > /dev/null

echo "tools: ok"

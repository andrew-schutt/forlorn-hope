#!/usr/bin/env bash
# Part of `npm run check`: keeps tools/ from rotting.
#
# - The balance report is formatted, compiles against the current game, and
#   still produces its table (it is run for real; about 15 seconds).
# - The browser scripts need Chrome and a running dev server, so they are
#   only syntax-checked here (and par-armies.json parsed). Run them by hand
#   after changing the HUD.
set -euo pipefail
cd "$(dirname "$0")/.."

npx elm-format --validate tools/balance > /dev/null

node -e 'JSON.parse(require("fs").readFileSync("tools/browser/par-armies.json", "utf8"))'

for script in tools/browser/*.mjs tools/browser/scenarios/*.js; do
  node --check "$script"
done
for script in tools/*.sh tools/*/*.sh; do
  bash -n "$script"
done

tools/balance/run.sh > /dev/null
echo "tools: ok"

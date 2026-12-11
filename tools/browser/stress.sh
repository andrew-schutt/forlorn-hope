#!/usr/bin/env bash
# The 200-unit performance check.
#
# Temporarily changes src/ (spawn spacing 0.05 m, and a campaign of just Two
# Roads with budget 5000 and no towers) so 200 units can be on the field at
# once, lets the running dev server reload,
# runs the stress scenario, and always restores src/ from git afterwards.
#
# usage: tools/browser/stress.sh [out.png] [priests]
#        GL=--use-angle=metal tools/browser/stress.sh   # GPU instead of software
#
# With "priests", it plays 200 war priests on The Gauntlet instead (budget
# 7000, one archer left so the heal step has hurt units to heal), the case
# that once took frames to 39 ms.
#
# Exits 1 if the frames sampled average more than 18 ms (60 fps is 16.7 ms).
# Use the GPU: software rendering alone can be slower than that.
#
# Refuses to run if src/ has uncommitted changes, because it restores src/
# with `git checkout`.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:-stress.png}
mode=${2:-units}
if [ "$mode" != units ] && [ "$mode" != priests ]; then
  echo "the second argument must be \"priests\" or nothing" >&2
  exit 2
fi

if ! git diff --quiet -- src || ! git diff --cached --quiet -- src; then
  echo "src/ has uncommitted changes; commit or stash them first." >&2
  exit 1
fi
if ! curl -s -o /dev/null http://localhost:5173/; then
  echo "Start the dev server first: npm run dev" >&2
  exit 1
fi

trap 'git checkout -- src/Game.elm src/Main.elm; echo "src/ restored."' EXIT

MODE="$mode" python3 - <<'PY'
import os
import re
campaign = {
    "units": "startCampaign [ Level.withBudget 5000 (Level.keepTowers (always False) Level.level) ] ",
    "priests": "startCampaign [ Level.withBudget 7000 (Level.keepTowers (\\\\site -> site.tile == ( 2, 6 )) Level.gauntlet) ] ",
}[os.environ["MODE"]]
p = "src/Game.elm"
s = open(p).read()
s, n2 = re.subn(r"Length\.meters 0\.75", "Length.meters 0.05", s)
open(p, "w").write(s)
p = "src/Main.elm"
s = open(p).read()
s, n1 = re.subn(
    r"startCampaign Level\.all ",
    campaign,
    s,
)
open(p, "w").write(s)
if (n1, n2) != (1, 1):
    raise SystemExit(f"stress edits did not apply cleanly: {(n1, n2)}")
PY

sleep 3 # let Vite recompile
if [ "$mode" = priests ]; then
  # Priests walk slower: wait 12 s so nearly all 200 are on the field.
  report=$(node tools/browser/drive.mjs tools/browser/scenarios/stress-priests.js 12000 "$out")
else
  # Wait 4 s so units have spread out and 60 frames have been sampled.
  report=$(node tools/browser/drive.mjs tools/browser/scenarios/stress.js 4000 "$out")
fi
echo "$report"
average=$(grep -o 'Frame time: [0-9.]* ms average' <<<"$report" | grep -o '[0-9.]*' | head -1)
if [ -z "$average" ]; then
  echo "FAIL: no frame-time reading" >&2
  exit 1
fi
if awk -v a="$average" 'BEGIN { exit !(a > 18) }'; then
  echo "FAIL: frames average $average ms, over 18 ms" >&2
  exit 1
fi
echo "ok: frames average $average ms"

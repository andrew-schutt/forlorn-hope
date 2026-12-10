#!/usr/bin/env bash
# The 200-unit performance check.
#
# Temporarily changes src/ (spawn spacing 0.05 m, and a campaign of just Two
# Roads with budget 5000 and no towers) so 200 units can be on the field at
# once, lets the running dev server reload,
# runs the stress scenario, and always restores src/ from git afterwards.
#
# usage: tools/browser/stress.sh [out.png]
#        GL=--use-angle=metal tools/browser/stress.sh   # GPU instead of software
#
# Refuses to run if src/ has uncommitted changes, because it restores src/
# with `git checkout`.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:-stress.png}

if ! git diff --quiet -- src || ! git diff --cached --quiet -- src; then
  echo "src/ has uncommitted changes; commit or stash them first." >&2
  exit 1
fi
if ! curl -s -o /dev/null http://localhost:5173/; then
  echo "Start the dev server first: npm run dev" >&2
  exit 1
fi

trap 'git checkout -- src/Game.elm src/Main.elm; echo "src/ restored."' EXIT

python3 - <<'PY'
import re
p = "src/Game.elm"
s = open(p).read()
s, n2 = re.subn(r"Length\.meters 0\.75", "Length.meters 0.05", s)
open(p, "w").write(s)
p = "src/Main.elm"
s = open(p).read()
s, n1 = re.subn(
    r"startCampaign Level\.all ",
    "startCampaign [ Level.withBudget 5000 (Level.keepTowers (always False) Level.level) ] ",
    s,
)
open(p, "w").write(s)
if (n1, n2) != (1, 1):
    raise SystemExit(f"stress edits did not apply cleanly: {(n1, n2)}")
PY

sleep 3 # let Vite recompile
# Wait 4 s so units have spread out and 60 frames have been sampled.
node tools/browser/drive.mjs tools/browser/scenarios/stress.js 4000 "$out"

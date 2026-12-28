#!/usr/bin/env bash
# The 200-unit performance check.
#
# Temporarily changes src/ (spawn spacing 0.05 m, and a campaign of just Two
# Roads with budget 5000 and no towers) so 200 units can be on the field at
# once, lets the running dev server reload,
# runs the stress scenario, and always restores src/ from git afterwards.
#
# usage: tools/browser/stress.sh [out.png] [priests|last-keep]
#        GL=--use-angle=metal tools/browser/stress.sh   # GPU instead of software
#
# With "priests", it plays 200 war priests on The Gauntlet instead (budget
# 7000, one archer left so the heal step has hurt units to heal), the case
# that once took frames to 39 ms.
#
# With "last-keep", it plays 200 rams on The Last Keep with every tower it
# can ever have (23) standing from the start, 32 more rams held outside, and
# rallies all of those on the field: the most the game draws.
#
# SPEED=2 runs the assault at 2× speed (twice the simulation work a frame).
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
if [ "$mode" != units ] && [ "$mode" != priests ] && [ "$mode" != last-keep ]; then
  echo "the second argument must be \"priests\", \"last-keep\" or nothing" >&2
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

trap 'git checkout -- src/Game/Battle.elm src/Main.elm src/Game/Command.elm; echo "src/ restored."' EXIT

MODE="$mode" python3 - <<'PY'
import os
import re
# The priests' level keeps one archer (so some priests are hurt and the
# heal step does its full work) and gets a keep that can't fall: with The
# Gauntlet's 60 HP, a dozen priests reaching it would end the game before
# the frames are read.
campaign = {
    "units": "startCampaign [ Level.withBudget 5000 (Level.keepTowers (always False) Levels.twoRoads) ] ",
    "priests": "startCampaign [ Level.definition Levels.gauntlet |> (\\definition -> Level.fromDefinition { definition | budget = 7000, keepHp = 1000000, towers = List.take 1 definition.towers }) |> Result.withDefault Levels.gauntlet ] ",
    "last-keep": "startCampaign [ Level.definition Levels.lastKeep |> (\\definition -> Level.fromDefinition { definition | budget = 7000, keepHp = 1000000, waves = [], towers = definition.towers ++ List.concatMap Level.waveSites definition.waves }) |> Result.withDefault Levels.lastKeep ] ",
}[os.environ["MODE"]]
if os.environ["MODE"] == "last-keep":
    # A rally that reaches the whole board, so every unit is hurried.
    p = "src/Game/Command.elm"
    s = open(p).read()
    s, n = re.subn(r"Length\.meters 2\.5", "Length.meters 100", s)
    open(p, "w").write(s)
    if n != 1:
        raise SystemExit(f"the rally edit did not apply cleanly: {n}")
p = "src/Game/Battle.elm"
s = open(p).read()
s, n2 = re.subn(r"Length\.meters 0\.75", "Length.meters 0.05", s)
open(p, "w").write(s)
p = "src/Main.elm"
s = open(p).read()
# A function as the replacement, so the backslash in the Elm lambda is
# taken literally.
s, n1 = re.subn(
    r"startCampaign Levels\.all ",
    lambda _: campaign,
    s,
)
open(p, "w").write(s)
if (n1, n2) != (1, 1):
    raise SystemExit(f"stress edits did not apply cleanly: {(n1, n2)}")
PY

sleep 3 # let Vite recompile
# At 2× the game gets as far in half the time, so wait half as long: the
# field is then the same as at 1× (and the assault hasn't ended).
speed=${SPEED:-1}
if [ "$mode" = priests ]; then
  # Priests walk slower: 12 s of game time puts nearly all 200 on the field.
  report=$(SPEED=$speed node tools/browser/drive.mjs tools/browser/scenarios/stress-priests.js $((12000 / speed)) "$out")
elif [ "$mode" = last-keep ]; then
  report=$(SPEED=$speed node tools/browser/drive.mjs tools/browser/scenarios/stress-last-keep.js $((2400 / speed)) "$out")
else
  # 4 s of game time: units have spread out and 60 frames have been sampled.
  report=$(SPEED=$speed node tools/browser/drive.mjs tools/browser/scenarios/stress.js $((4000 / speed)) "$out")
fi
echo "$report"
if ! grep -q "Assault in progress" <<<"$report"; then
  echo "FAIL: the assault wasn't running when the frames were read (over, stalled or paused), so they don't measure the simulation" >&2
  exit 1
fi
if [ "$speed" = 2 ] && ! grep -q "Slow down (1×)" <<<"$report"; then
  echo "FAIL: SPEED=2 was asked for but the game isn't at 2× speed" >&2
  exit 1
fi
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

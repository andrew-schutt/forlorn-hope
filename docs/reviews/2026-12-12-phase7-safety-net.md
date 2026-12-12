# Review: Phase 7 safety net, 2026-12-12

Independent review of branch `phase7-safety-net`, from commit `85cd4bc`
(where the Phase 6 review ended) to `d085180`. That range holds the
Phase 6 review fixes (`2f5e040`..`1f6686b`), the 2026-12-12 audit and
the roadmap it produced, and Phase 7's items: every shipped level
fuzzed, CI, the quick local check, the weekly long fuzz run, the player
review prompt and the playtest log.

Written for a reader who knows TypeScript but not Elm. Where Elm needs a
gloss: a "custom type" is a discriminated union, a `type alias` of a
record is a plain object type, and an "opaque" type is like a class with
private fields: other modules can only use the functions it exports.

## How this was checked

- Read in full: `src/Main.elm`, `src/Game.elm`, `src/Game/Clock.elm`,
  `src/LevelInPlay.elm`, `src/FrameReadout.elm`, `src/Render/*.elm`
  (Board, Units, Shots, Structures), and the stats in
  `src/Game/Unit.elm`, `src/Game/Tower.elm` and the built-in levels in
  `src/Game/Level.elm`.
- Compared `docs/STATE.md` line by line with that code, including every
  number it quotes (unit and tower stats, keep HP and budget per level,
  tick order, caps).
- `git diff 85cd4bc..d085180` over `tests/`, `review/`, `tools/`,
  `package.json` and `.github/`, and read every commit message in the
  range that touches them.
- For the two commits that say tests were "moved unchanged", diffed the
  old and new text mechanically:
  - `ef06ad7`: the `invariants` and `waveInvariants` groups in
    `tests/GameTest.elm` (at `ef06ad7^`) against `tests/GameFuzzTest.elm`.
    The only differences are helpers that stayed behind in `GameTest`
    (`newGame`, `quietGame`, `gameWithBudget`, `metersPerTick`, `north`,
    `south`, `laneNamed`). Every test, run count and distribution floor
    is identical.
  - `d085180`: `tests/Game/AllLevelsFuzzTest.elm` at `464a9c1` against
    `tests/Support/Invariants.elm`. The only code change is the new
    `ticksPerWave` field, and `AllLevelsFuzzTest` passes 3000, the old
    hard-coded value.
- Searched `src/`, `tests/` and `tools/fuzz/` for `Debug.`, `port`,
  `Test.skip`, `Test.only` and `Test.todo` (none found), checked
  `review/suppressed/` (empty), and checked the `Game*` modules' imports
  for `Scene3d`, `WebGL`, `Browser`, `Html` and `Render` (none).
- Ran `npm run check` on `d085180`; the result is at the end of this
  file.
- I did not play the game in a browser, or run `levels.mjs`, `stress.sh`
  or the long fuzz run.

## Summary

The phase does what the roadmap asked and doesn't loosen anything. No
test, fuzzer or review rule was removed, skipped or narrowed in the
range; the two test moves really are moves (checked line by line); the
only thresholds that changed got tighter. The new all-levels fuzz test is
a real gain: it checks more invariants than the old one ("a finished
game never changes at all", gates never gaining HP, the keep never
healing, the level's limits and lanes), on every shipped level, with a
distribution check so it can't pass by never reaching combat.

The code changes in range are the Phase 6 review fixes (the wave number
moved inside `Phase`, a `Defences` record for the break, a
`BetweenWaves` status). They are sound and `docs/STATE.md` now matches
the code closely. I found no game bug.

What needs attention, most important first:

1. `.github/workflows/check.yml` says in its header that a red run
   blocks merges through branch protection. It doesn't: DECISIONS and
   OPEN-QUESTIONS both record that GitHub refused branch protection on
   this repo (finding 7.1).
2. The weekly long run's `--fuzz 2000` doesn't reach the tests that set
   their own run count, which includes all ten wave invariants at 30
   runs (finding 3.3).
3. The approved-check-changes table in DECISIONS was not updated for
   Phase 7's additions to the check (finding 3.4).
4. Some docs are stale: `CLAUDE.md` says Phase 7 isn't started, and
   OPEN-QUESTIONS still says there's no pause button (finding 7.3).

## 1. STATE.md against the code

I checked the `Model`, `Screen`, `Session`, `Msg`, `Game`, `Phase`,
`Defences`, `Battle`, `Status`, `Clock`, `FrameReadout`, `Tower`,
`Gate`, `Unit`, `UnitAction` and `Shot` shapes, every row of the `Msg`
table against `Main.updateModel` and `Main.updateSession`, the
subscription rules against `Main.wantsAnimationFrames`, the ten tick
steps against `Game.step`, and every number STATE quotes. The types and
`update` behavior match. The previous review's STATE findings are all
fixed.

Remaining mismatches and gaps, all small:

1.1 **Unit ids start at 0 in a real game, at 1 in the fixture.**
`Game.startAssault` (PlanningPhase branch) sets `nextUnitId = 0`, so the
first unit of a real game has id 0. `Game.assaultUnderWay` numbers units
1, 2, 3 and sets `nextUnitId` to the count plus 1. STATE describes only
the fixture's numbering ("units are numbered 1, 2, 3, ...") and says
`nextUnitId` "numbers units", which leaves a reader assuming ids start at
1 everywhere. Nothing depends on it today (ids only break ties: lowest
id wins), but a test that set up a battle with the fixture and compared
ids with a real game's would be off by one. Either start real games at
1 or say so in STATE.

1.2 **`SelectUnitType` accepts any kind.** STATE's row says only the
units the level offers get a button, which is true, but
`Main.updateSession` sets `selectedUnit` to whatever kind the message
carries without checking the level. A `SelectUnitType Catapult` on The
Approach (only reachable from a test or a future keyboard shortcut)
would show the catapult's description and leave no unit button pressed.
`Game.deploy` refuses it, so no rule is broken. STATE should say the
message isn't validated, or `update` should ignore kinds the level
doesn't offer (see 2.3).

1.3 **`Battle.towers` "are created from the level's towers when the
assault starts".** True for wave 1. From wave 2 on they come from
`Defences.towers` (`Game.startAssault`, RegroupPhase branch). STATE
says so in the `RegroupPhase` bullet, but the `towers` bullet in the
`Battle` list reads as if it were always so. Add "(from wave 2, from
the break's `Defences`)".

1.4 **Comment in `Main.updateSession`, `TabVisibilityChanged Hidden`:**
"Nothing is moving while planning or after the end". The code also
ignores the break between waves (the `_` branch covers `BetweenWaves`),
and STATE says so correctly. The code comment is the stale one.

No other mismatch found. In particular the `Phase` block, the `Defences`
record, the four-case `Status`, the "Start wave N" button, the break's
status line (towers mentioned only when the coming wave adds some), the
2x cap of 10 ticks a frame and the tick order (move, gates, sap, keep,
age bolts, catapults, heal, towers, remove dead, spawn, decide) all
match.

## 2. Modeling

The Phase 6 review's modeling findings were fixed well. The wave number
now lives inside the phases that have one (`AssaultPhase Int`,
`RegroupPhase Int`, `OverPhase Outcome Int`), so "planning, but wave 2"
can't be written, and the break carries a `Defences` record with no
field at all, so "a break with units on it" can't be written either.
`Status` gained `BetweenWaves`, and `Main`'s view replaced its catch-all
branches with explicit cases, which is what caught the lost start button
during the fix.

What is still representable but shouldn't be. None is reachable through
the public API today; each relies on a convention inside one module.

2.1 **The wave number is an unchecked `Int`.** Inside `Game`,
`AssaultPhase 0 battle` or `RegroupPhase 7 ...` on a two-wave level can
be written. Only `Game` constructs phases, and the all-levels fuzz test
checks "the wave left 1 to the level's count" in every state, so this is
guarded by tests rather than types. Acceptable; noting it so nobody
assumes the type guarantees it.

2.2 **"Stalled" is a `Bool` beside `Status`, not a status.**
`Game.isStalled` only means anything during `Assault`, and `Main`
combines the two by hand in two places: `wantsAnimationFrames`
(`status == Assault && not isStalled`) and `runningStatusText`. A
`Status` case such as `Assault Progress` with `Progress = Running |
Stalled` would make "stalled while planning" unwritable and remove the
two hand-written combinations. Low priority.

2.3 **`Session.selectedUnit` can name a unit the level doesn't offer**
(see 1.2). The fallback in `Main.startSession`
(`Maybe.withDefault Footman`) is also a unit the level may not offer,
though the level rules guarantee it's never used. A session could hold
the selection as an index into `Level.units`, or `update` could reject
kinds not offered.

2.4 **Per-kind data that only some kinds use.** `Unit.abilityCooldown`
is meaningful only for the catapult and the priest ("stays 0 for other
units" is a convention in `Game.fireCatapults` and `Game.healUnits`), and
`Standing { hp, cooldown }` gives a lookout a cooldown it never uses.
Both are harmless and covered by the "never negative" invariants; a
future ability that forgets to reset the cooldown would not be caught by
the type.

2.5 **The clock can be paused, or at 2x, outside the assault.** `Clock`
lives in the `Session`, not in the assault. `Main` only pauses during
`Assault`, and nothing changes the game's status while paused, so a
paused clock in `Planning` isn't reachable today. Double speed carries
into breaks and restarts on purpose (the owner's choice, documented).
Fine as it is; worth remembering if a later phase lets the status change
while paused (for example a timed wave).

No record with several `Maybe` fields or several booleans encoding one
state was found. `Session.hoveredTile : Maybe Tile` is the only `Maybe`
in the model and means exactly "the mouse may be off the board".

## 3. Weakened checks (85cd4bc to d085180)

Every change to tests, fuzzers, `review/`, `tools/check.sh` and
`package.json` in the range:

| Commit | Change | Verdict |
| --- | --- | --- |
| `d028416` | HUD tests back on Two Roads with its ram limit; `uncapped` deleted. "Unaffordable" test buys 20 footmen and now also asserts "Budget: 0". "Once every gate has fallen" uses 4 rams for 125 ticks instead of 10 rams for 2. MainTest's rams-only and wave levels keep the limit | Tightening (undoes the narrowing the last review flagged). Recorded in DECISIONS' table |
| `b2d06c5` | WaveTest's two break tests expect `BetweenWaves` instead of `Planning`; `Support.Siege` stops at `BetweenWaves`; new MainTest "a break before a wave that adds no towers ..."; new `waveInvariants` (10 fuzz tests, 30 runs each, at least 80% of games reach wave 3) | Expected-value change from a design change, named in the message. The rest is new |
| `a35f456` | `stress.sh`: SPEED=2 mode; priests mode keeps the same single archer at (2, 6) but gets a keep with 1,000,000 HP; fails if the assault isn't running when frames are read | Tightening (the old priests run measured a finished game) |
| `25b0ee4` | ParArmyTest bounds 3 to 2, 12 to 11, 3 to 2; one test renamed, same assertion; new LevelTest "keepTowers filters every wave's towers"; new MainTest "hovering a gate that has fallen says it's broken" | Tightening, named in the message |
| `464a9c1` | New `tests/Game/AllLevelsFuzzTest.elm` (31 tests) | New |
| `ef06ad7` | `invariants` and `waveInvariants` moved from `GameTest` to `GameFuzzTest`, unchanged (verified, see "How this was checked"); `npm run check:quick` and `tools/quick-tests.sh` added | No change to `npm run check`. The quick check is extra and the docs say it isn't the definition of done |
| `d085180` | `AllLevelsFuzzTest`'s rules moved to `tests/Support/Invariants.elm`, unchanged but for `ticksPerWave` (verified); new `tools/fuzz/LongFuzzTest.elm` and `run.sh`; `tools/check.sh` also format-checks `tools/fuzz` and compiles `LongFuzzTest` | Tightening |
| `16d65f2` | CI workflow | New |

`review/` did not change in the range. No ignore or suppression entry
was added. Nothing was removed, skipped, loosened, narrowed or ignored.

Points worth a look:

3.1 **Every commit names its test changes,** and the "moved unchanged"
claims are true. The "checks the same thing" wording that slipped in
Phase 3 doesn't appear.

3.2 **`tools/quick-tests.sh` decides by file name what is slow.** A new
slow test file will silently join the quick subset (the script only
fails if a listed slow file disappears). That only slows the quick
check, never weakens the full one, so it's harmless; mention it in
`tools/README.md` so a future author knows to add to the list.

3.3 **The weekly long run doesn't raise every fuzz test's runs.**
elm-test's `--fuzz` only affects tests that don't set their own run
count. The DECISIONS entry explains this for `AllLevelsFuzzTest`'s
distribution checks (they must fix their runs), and those are only
there to prove the generator reaches combat. But in
`tests/GameFuzzTest.elm`, all ten `waveInvariants` tests use
`Test.fuzzWith { runs = 30, ... }` (in `waveInvariants.check`), and the
campaign test uses `runs = 100`. These are invariant checks, not
distribution probes, and they stay at 30 and 100 in the weekly run. The
wave invariants are also the least exercised tests of the lot (30 runs
on one level). Options: split each into a plain `Test.fuzz` for the
invariant plus one `fuzzWith` for the distribution, as
`AllLevelsFuzzTest` does; or give `LongFuzzTest` its own high-run copy.
This is a gap in the new safety net, not a weakening.

3.4 **The approved-check-changes table in DECISIONS wasn't updated for
Phase 7.** Hard rule 6 says to record approved check changes there, and
the table's header says "Every change to them is listed here". Phase 7
changed what `npm run check` runs (`tools/check.sh` now also
format-checks `tools/fuzz/` and compiles `LongFuzzTest`), added a test
file that `npm run check` runs (`AllLevelsFuzzTest`), and added CI. All
are tightenings and the owner approved CI, and each is described in the
Phase 7 section's prose, but the table stops at the 2026-12-11 entries.
Add rows so the table stays the single list.

3.5 **The all-levels distribution floors are very low.** In
`Support.Invariants.reachesCombat`, "the keep, a gate or a tower is
damaged" needs only 2% of games (measured 21% at the lowest), and "the
game ends" 20% (measured 70% at the lowest). The doc comment explains
why (elm-test needs near-certainty before accepting a floor, so a floor
near the real rate plays thousands of games). That's a fair trade, and
it's a new check, not a loosened one. But at 2% the check would still
pass if a change made almost every game on Two Roads end without
touching the defence. A floor of 10% is still well under every measured
rate and worth trying.

3.6 **`check.sh` and `run.sh` copy `LongFuzzTest.elm` into `tests/`
temporarily.** Both refuse to start if the file is already there and
remove it on exit through a `trap`. If either is killed hard (SIGKILL,
a closed terminal on some setups), the file stays, and the next
`npm run check` will run the long, fixed-run tests as part of elm-test
(slow, but not a weakening) and then fail in `check.sh` with "already
exists". Harmless, but surprising; elm-test accepts test files outside
`tests/` given explicitly, which would avoid the copy.

## 4. The simulation/rendering split

4.1 **Imports.** No `Game` or `Game.*` module imports `Scene3d`,
`WebGL`, `Browser`, `Html`, `Svg`, `VirtualDom`, `Math`, `Render`,
`Main`, `LevelInPlay` or `FrameReadout`. The `NoRenderingInGame` rule
enforces exactly that list and did not change. `Game` imports
`Game.Clock` only for `tickMs`.

4.2 **Rules in `Render.*`.** None. The render modules turn game state
into shapes: `Render.Units` shades by HP fraction,
`Render.Structures.towerHealth` and `gate` scale heights by HP fraction,
`Render.Shots` interpolates along a bolt's lifetime, `Render.Board`
classifies tiles for coloring. None decides an outcome.

4.3 **Rules in `Main`.** Nothing that changes the game. Two places
re-derive game knowledge for display, and should move into `Game` or
`Game.Level` so the indexing can't drift from the rules:

- `Main.runningStatusText`, `BetweenWaves` branch, computes whether the
  coming wave adds towers with `Level.waves level |> List.drop (next -
  2) |> List.head`. `Game.step` finds the same wave with `List.drop
  (current - 1)`. Two off-by-one conventions for one fact in two
  modules. A `Game.comingWave : Game -> Maybe Level.Wave` (or
  `Level.wave n`) would give both one source.
- `Main.viewDefenders` works out the first wave each tower kind appears
  in from `Level.towers` and `Level.waves`. That's a pure question about
  a level; it belongs in `Game.Level`.

Neither is a bug today; both are tested through the HUD.

4.4 **`LevelInPlay` imports `Render.Board`.** That's by design (it pairs
the game with its meshes so they can't disagree) and it isn't a `Game.*`
module, so the rule allows it. Noting it because it is the one non-`Main`
module that mixes the two sides.

## 5. Game-loop safety

All in place and tested.

- **Frame deltas clamped:** `Game.Clock.accumulate` clamps each delta to
  0..250 ms (`sanitize`), with NaN and negative values counting as 0 and
  +Infinity as 250; carried time is clamped to under one tick.
- **Ticks per frame capped:** 5 at normal speed, 10 at 2x
  (`ticksPerFrameCap`); excess time is dropped, not caught up.
- **Paused when hidden:** `TabVisibilityChanged Hidden` pauses with
  `TabHidden` during the assault; showing the tab never resumes on its
  own. Planning, breaks and finished games have nothing moving, so they
  aren't paused, and their frames stop anyway (`wantsAnimationFrames`
  is false unless the readout is shown).
- **Tested:** `tests/Game/ClockTest.elm` fuzzes both speeds with
  `Fuzz.float` (which includes NaN and infinities) for the tick cap and
  the leftover range, and that a paused clock runs nothing for any
  delta; it also tests the 10-second frame at both speeds. `MainTest`
  covers hiding the tab during the assault, during planning, on the
  list, together with the player's pause, and across restart and
  leaving the level; and every case of `wantsAnimationFrames`. The one
  untested line is the `Browser.Events` subscription itself, which
  elm-program-test can't drive; that's recorded in OPEN-QUESTIONS.

One observation, not a defect: `FrameReadout.record` and
`Clock.advance` both receive the raw delta, so a 10-second background
frame shows as the readout's "worst" frame (clamped to 60 s). That's
arguably the honest reading.

## 6. Draw count

- **Static geometry merged:** yes. `Render.Board.meshes` builds five
  merged meshes (ground, grass, lane, tar, spawn), so the board is five
  draw calls whatever its size.
- **Meshes built outside `view`:** yes. They're built in
  `LevelInPlay.start`, called from `update` (`Main.startSession`) when a
  level is chosen, and kept in the model. `view` only wraps them in
  entities.
- **Caps:** bolts at `Game.maxShots` (32, oldest dropped, checked by
  three fuzz suites), units at `Game.maxUnitsOnField` (200, now also
  exercised at the cap by the long run's sieges). There are no other
  effects.
- **What isn't merged:** every unit is one `Scene3d.block`, every bolt
  one `Scene3d.sphere`, and every tower 3-4 primitives, each its own
  draw call. With 200 units, 32 bolts and seven towers that's roughly
  260 draw calls. elm-3d-scene shares one mesh per primitive, and the
  stress check holds 60 fps on a GPU at 1x and 2x, so this is fine; it
  is already recorded in OPEN-QUESTIONS. The stress check isn't in CI
  (no GPU there), so a regression would only be seen when someone runs
  `stress.sh` by hand.

## 7. Anything else

7.1 **The CI workflow's header claims branch protection that doesn't
exist.** `.github/workflows/check.yml`, lines 1-4: "A red run blocks
merges to main through branch protection (owner's decision, Phase 7;
see docs/DECISIONS.md)." DECISIONS ("Branch protection isn't available
yet") and OPEN-QUESTIONS ("A red CI can't block merges yet") both say
GitHub refused it (HTTP 403, needs GitHub Pro on a private repo), and
the working rule is "never merge a branch whose last CI run isn't
green". Someone reading the workflow would believe merges are
protected. Fix the comment to say what is true.

7.2 **The long-fuzz workflow puts a user input straight into a shell
command.** `.github/workflows/long-fuzz.yml`:
`run: tools/fuzz/run.sh "${{ inputs.runs || '2000' }}"`. GitHub
expands `${{ }}` into the script text before the shell runs, so a
manual run with `runs` set to `2000"; <command>; "` runs that command.
Only people who can already push can trigger `workflow_dispatch`, so
the risk is small, but it's the pattern GitHub's own hardening guide
warns against. Pass it through an environment variable
(`env: RUNS: ${{ inputs.runs }}` then `run.sh "$RUNS"`) and check it's
a number in `run.sh`.

7.3 **Stale docs.**

- `CLAUDE.md` line 20: "Phases 7–12 ... none is started." On this
  branch Phase 7 is built. (Expected to change at merge, but CLAUDE.md
  is what every new session reads first.)
- `docs/OPEN-QUESTIONS.md`, "No manual pause button, no menus, no
  settings, no sound." Phase 6 added Pause (and 2x speed).
- `docs/OPEN-QUESTIONS.md`, performance check: "Normal play can't reach
  200 units (the budget buys at most 20)." Shipped budgets buy up to 30
  (Drawing Fire: 150 budget, 5-cost scouts) and Reinforcements 28
  footmen over two waves. The conclusion stands; the number doesn't.

7.4 **The phase's own player review hasn't been run.** Roadmap item 5
makes a player review part of each phase's end from Phase 7 on, and
CLAUDE.md now says so. There is no `docs/reviews/*-player.md` yet. If
it's meant to run beside this review, fine; if not, the phase isn't
finished by its own definition.

7.5 **A break begins the tick the field clears, even mid-plan.** In a
non-final wave, `Game.step` moves to `RegroupPhase` on the first tick
with nothing on the field and nothing waiting. So starting wave 1 with
no orders skips straight to the break and banks wave 2's budget, and a
player who sends units one at a time in wave 1 is cut off as soon as
the last one dies. This is consistent, tested ("the field clearing in
wave 1 with money left is a break, not a stall") and covered by
ParArmyTest's "holding everything back for wave 2 is a gamble", so I
read it as a design decision. It isn't written down as one in
DECISIONS or STATE beyond the rule itself; worth one sentence saying
skipping a wave is allowed on purpose.

7.6 **The siege fallback in `LongFuzzTest` is silent.** `siege` builds
its level with `Level.fromDefinition ... |> Result.withDefault level`.
If a future level change made the siege definition invalid, the run
would quietly use the shipped level instead. The `fills` distribution
would probably catch it (a shipped level with towers is unlikely to
fill the field), but `GameFuzzTest` guards its own fallbacks with an
explicit test ("the fuzzed level ... (the fallback isn't used)");
`LongFuzzTest` should too.

7.7 **Known hot spots in a tick.** Each tick rebuilds lane paths and
lane tile lists many times per unit (`Game.walk` via `Level.tileAt`,
`Game.nextStop` via `Level.gateStop` and `Level.sapStop`, every
tower-to-unit distance via `Game.unitPosition`), and `attackGates`,
`sapTowers`, `fireCatapults`, `fireTowers` and `spawnWaiting` build
lists by appending one item at a time. All already in OPEN-QUESTIONS
with measurements that pass. The long run's sieges (200 units at a gate,
hundreds waiting, 9000 ticks) are the heaviest load the code has seen;
`spawnWaiting` re-scans the whole field for every waiting order every
tick there. Worth timing one siege game when the list-building is next
touched.

## `npm run check` on d085180

Run on 2026-12-12 on the branch head, working tree clean:

- `elm make --optimize`: compiled.
- elm-test: 699 passed, 0 failed, in 140 s (seed 273417948163573).
- elm-review: no errors.
- elm-format: no changes needed.
- Review-rule tests: 8 passed.
- `vite build`: succeeded.
- `tools/check.sh`: "tools: ok". This includes the balance report, the
  format check on `tools/fuzz` and compiling `LongFuzzTest`.
- Exit code 0. It took 5 minutes 48 seconds of wall time.

Afterwards the working tree was clean apart from this file. `check.sh`
removed its temporary copy of `tests/LongFuzzTest.elm`.

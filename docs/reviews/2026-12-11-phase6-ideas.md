# Review: Phase 6 ideas, 2026-12-11

Independent review of branch `phase6-ideas`, from commit `24ac144` (where
the Phase 5 review ended) to `85cd4bc`. That range holds the Phase 5
review fixes, the two owner requests made after Phase 5 (per-level unit
limits and the parallel level runner), and Phase 6's four items: pause
and 2x speed, tower descriptions in the HUD, the war priest (level 14,
The Gauntlet) and waves (level 15, Reinforcements).

Written for a reader who knows TypeScript but not Elm. Where Elm needs a
gloss: a "custom type" is a discriminated union, a `type alias` of a
record is a plain object type, and an "opaque" type is like a class with
private fields: other modules can only use the functions it exports.

## How this was checked

- Read in full: `src/Main.elm`, `src/Game.elm`, `src/Game/Clock.elm`,
  `src/LevelInPlay.elm`, `src/Game/Unit.elm`, `src/Render/Units.elm`,
  `src/Render/Shots.elm`, and the changed parts of `src/Game/Level.elm`,
  `src/Render/Board.elm` and `src/Render/Structures.elm`.
- Compared `docs/STATE.md` line by line with that code.
- `git diff 24ac144..HEAD` over `tests/`, `review/`, `tools/check.sh`,
  `package.json` and `elm.json`, and read every commit message in the
  range that touches `tests/`.
- Searched `src/` and `tests/` for `Debug.`, `port`, `Test.skip`,
  `Test.only` and `Test.todo` (none found), and the `Game*` modules'
  imports for `Scene3d`, `WebGL`, `Browser`, `Html` and `Render` (none).
- Read `Scene3d.quad`'s source in
  `~/.elm/0.19.3/packages/ianmackenzie/elm-3d-scene/1.1.0/src/Scene3d/Entity.elm`
  to see what the new tile outlines cost.
- Ran `npm run check` on `85cd4bc`; the result is at the end of this
  file.
- I did not play the game in a browser or run the balance tool, the
  stress test or `levels.mjs`.

## Summary

The phase is in good shape. The split between the game and the renderer
holds, the game loop is safe at both speeds, every test change is named
in its commit message, and the waves design (one set of tower sites
across all waves, rubble staying rubble, victory at once in any wave) is
sound and well tested by example. The findings that matter most:

1. **The record of approved check changes is incomplete, and its header
   is now false** (3.2). The campaign fuzzer's budget went from 200 to
   230, which the owner approved. That approval is written up in a
   paragraph lower down in `docs/DECISIONS.md`, but it is missing from the
   table "Check changes approved by the owner", whose header still says
   "All of them tighten; none removes, narrows or skips anything." That
   change loosens a fuzzer's input. The move of the HUD tests to an
   uncapped copy of Two Roads also narrows something and isn't in the
   table either.
2. **Waves have no fuzz tests** (3.4). The fuzzed invariants in
   `tests/GameTest.elm` all run on a level without waves, so none of them
   ever crosses a break between waves. One of them, "money is never
   made", would be false as worded on a wave level. That makes it the
   invariant most in need of a version that knows about waves.
3. **STATE.md describes "while planning" as if it only meant the start
   of the game** (1.1–1.4). During the break between waves the game also
   reads as `Planning`, but towers, gates and keep HP then come from the
   battle, not the level. `isStalled` also gained a last-wave condition
   that STATE.md doesn't mention.
4. **The wave number lives beside the phase rather than inside it**
   (2.1–2.3). So "first planning, but wave 2" and "break, but wave 1"
   can be represented. The HUD tells the two kinds of planning apart by
   checking `wave == 1`, which only works while that unwritten rule holds.
5. **Running at 2x speed doubles the simulation's work per frame, and
   nothing has measured it under load** (5, 7.4). The 200-unit and
   200-priest stress runs are at 1x only.

## 1. STATE.md vs reality

Every mismatch found, in file order. Line numbers refer to
`docs/STATE.md` at `85cd4bc`.

1. **Lines 161–163, the structures drawn.** "The towers drawn are
   exactly `Game.towers`, which while planning is the level's towers,
   all standing at full HP; `Game.gates` likewise gives the level's gates
   at full HP." That holds only before the first assault. During the
   break between waves (`RegroupPhase`, which `Game.status` reports as
   `Planning`), `Game.towers` returns the battle's towers: damaged ones
   are drawn shorter, destroyed ones as rubble, and the next wave's new
   towers are included. `Game.gates` returns only the gates still
   standing (`src/Game.elm`, `towers` lines 363–376, `gates` lines
   382–395).
2. **Line 373, "Reading a game" table, `keepHp`.** "The level's value
   while planning, the battle's afterwards." In the break the HUD is
   planning, but `keepHp` returns the battle's HP (`Game.elm` line 323).
   The table should say "before the first assault".
3. **Line 374, `gates`, and line 375, `towers`:** the same problem.
   "While planning" should be "before the first assault"; in the break
   they are the battle's.
4. **Line 378, `isStalled`.** It says true "during the assault when
   nothing can happen until the player acts: no units on the field, none
   waiting, no bolts in flight". The code (`Game.elm` line 434) also
   requires `game.wave >= waveCount`: before the last wave an empty field
   isn't a stall, because the next tick starts the break. That was the
   fix for a real bug (DECISIONS, "an empty field before the last wave is
   not a stall"), so STATE.md should say it. The "Subscriptions"
   paragraph (lines 218–223) relies on `isStalled` and inherits the gap.
5. **Lines 394–422, the test fixture `assaultUnderWay`.** STATE.md
   leaves out two things the code does (`Game.elm` lines 693–694 and
   786). Units and orders past the level's limit for their kind are
   dropped, units first and then orders, and the rest count as bought,
   so they count against the limit. It also always starts in wave 1,
   with only the first wave's towers. Both matter to anyone writing a
   test with it.
6. **Lines 331–334, keep HP per level.** The list stops at The Lookout.
   The Gauntlet (60) and Reinforcements (120) are missing. Lines 265–266
   ("from 100 on The Approach to 250 on Out of Reach") are still right
   for the starting budget, but Reinforcements adds 120 more at its
   break (280 in all), and a reader of that sentence wouldn't know.
7. **Line 183, the `TabVisibilityChanged` row**, has a garbled sentence:
   "if the player had already paused, the pause stays the player's of a
   level being played."
8. **Lines 557–569, "Reading a level"**, lists the read functions but
   leaves out `waves`, `unitLimit`, `gateDescription` and
   `tarPitDescription` (`src/Game/Level.elm`). `unitLimit` is mentioned
   earlier; `waves` only in the `Definition` listing.
9. **Line 568, `keepTowers`** ("keep only the towers that pass a
   test"): it filters only the first wave's towers. Later waves' towers
   are left alone (`Level.elm` lines 1206–1208). No test today depends on
   this, but a test that calls `keepTowers (always False)` on
   Reinforcements to get "no towers" would still face wave 2's three.

What matches: the `Model`, `Screen` and `Session` records; all thirteen
`Msg` constructors and what `update` does with each; the four-case
`Phase`; the `Clock` (speed plus running-or-paused-for-a-reason); the
order of the steps in a tick (move, gates, sap, keep, age bolts,
catapults, heal, towers, remove dead, spawn, decide); the
`Definition` and `Wave` records and the validation rules, including
later waves' towers sharing one set of sites with the first wave's.

Related stale text outside STATE.md (listed under 7):
`docs/DECISIONS.md` still says "`Game.Phase` has three cases, not four",
and `docs/OPEN-QUESTIONS.md` still says "Nine built-in levels".

## 2. Modeling

No record in `Main` or `Game` has several `Maybe` fields or booleans
standing in for a state. The one boolean-shaped state this phase could
have added, "paused, and why", was done properly: `Clock` is
`Clock Speed Run` with `Run = Running Float | Paused PauseReason`, so a
paused clock can't hold leftover time and a running one can't have a
reason. In TypeScript terms:
`{ speed: "normal" | "double", run: { kind: "running", carriedMs } | { kind: "paused", reason } }`.

States that can be represented but shouldn't be. All are inside the
opaque `Game`, so only `Game.elm` itself could create them, and none is
reachable today. They are invariants the code keeps by convention and
the type doesn't enforce:

### 2.1 `wave` sits beside `phase` instead of inside it

`Game` is `{ level, budget, seed, phase, bought, wave : Int }`
(`Game.elm` lines 75–83). The rules mean:

- `PlanningPhase` happens only in wave 1;
- `RegroupPhase` happens only in waves 2 and later;
- `1 <= wave <= waveCount`.

None of that is in the type. `{ phase: PlanningPhase [], wave: 2 }` and
`{ phase: RegroupPhase ..., wave: 1 }` can both be written. A shape that
rules them out: drop the top-level `wave` and carry the wave number only
where it means something, for example `RegroupPhase { wave : Int, orders, defences }`
and `AssaultPhase { wave : Int, battle }`, with `PlanningPhase` meaning
wave 1.

### 2.2 `RegroupPhase` carries a whole `Battle`, whose units, waiting orders and bolts must be empty

`RegroupPhase (List Order) Battle` reuses the `Battle` record, which has
`units`, `waiting` and `shots`. During a break those must all be empty,
and `regroup` (lines 615–632) empties them. A break holding live units
can still be represented. A smaller record (towers, gates, keep HP, next
unit id) for what carries over between waves would make it impossible,
and would document what "carries over" means in the type.

### 2.3 `Status` merges the two kinds of planning, so `Main` checks `wave == 1`

`Game.status` returns `Planning` for both `PlanningPhase` and
`RegroupPhase` (lines 264–277). The HUD then picks its text by
`Game.wave game == 1`: the "Start assault" or "Start wave N" button
(`Main.elm` line 481) and the status line (line 557). That is correct
only while 2.1's unwritten rule holds. A `Status` with a separate case
for the break (for example `Planning | Regrouping | Assault | Over`), or
a `Game.isBreak`, would make the HUD ask the question it means.
DECISIONS explains why the break reads as `Planning`: the
"pause and speed only during the assault" rules carry over for free.
That benefit would survive a separate case, because those rules test
for `Assault`.

### 2.4 Smaller points

- **`Unit.abilityCooldown : Int` is on every unit** (line 190) and
  "stays 0 for other units". Two abilities (shell and heal) now share
  this one counter. That is safe because each kind has one ability,
  but the counter would sit more naturally with the ability.
- **`Session.selectedUnit` can be a kind the level doesn't offer.**
  `startSession` falls back to `Footman` (`Main.elm` line 134), and
  `SelectUnitType` accepts any kind. `Game.deploy` refuses such a unit,
  so nothing breaks. Unchanged since earlier reviews.
- **The first wave is written differently from later ones.** A
  `Definition` holds wave 1's `towers` and `budget` at the top level and
  later waves in `waves : List Wave`. So code that wants every tower
  site must join the two by hand. `Level.problems` does
  (`allTowerSites`), and so does `Main.viewDefenders` (`sitesByWave`).
  `Level.keepTowers` doesn't (1.9). The format is easy for a person to
  write; just be aware that each new "for every wave" question needs
  this join.

## 3. Weakened checks

### 3.1 Configuration and commands

- `review/` has no commits in the range: no rule removed, narrowed or
  suppressed.
- `package.json` and `elm.json` are unchanged, so the `npm run check`
  command is the same.
- `tools/check.sh` gained one check (it parses
  `tools/browser/par-armies.json`) and lost nothing. That tightens.
- No `Test.skip`, `Test.only` or `Test.todo` anywhere in `tests/`.
- `tools/browser/stress.sh` and `tools/browser/hover.mjs` gained
  pass/fail exits (85cd4bc). They aren't part of `npm run check`.

### 3.2 Loosened or narrowed

1. **GameTest's campaign fuzzer: the fuzz level's budget, 200 to 230**
   (`tests/GameTest.elm` line 324, commit `7004fc9`). A loosening. With
   the priest among the fuzzed units, random armies won 19% of games,
   below the test's 20% victory floor, so the run stalled. More budget
   makes victories more common again. Every assertion and all three
   distribution floors are unchanged. The owner approved this. It is
   explained in the commit message and in a paragraph of DECISIONS
   ("Check change approved by the owner (2026-12-11)"). **But it is not
   in the "Check changes approved by the owner" table at the top of
   `docs/DECISIONS.md`, and that table's header still says "All of them
   tighten; none removes, narrows or skips anything."** That sentence is
   now false. The table should gain a row, and the header should be
   reworded. Note also that the next new unit with a low win rate will
   hit the same floor. Weighting the fuzzer's unit mix, rather than
   raising the budget each time, would stop this coming back.
2. **The HUD tests no longer run on the real Two Roads**
   (`tests/MainProgramTest.elm`, commit `227fe40`). The shared `start`
   helper now opens `uncapped`, a copy of Two Roads with its ram limit
   removed. The gated test level and MainTest's rams-only level also
   clear their limits. That narrows the tests: the HUD flows no longer
   run against a level as it ships. The commit message says so and
   explains why (button labels read "Ram (cost 30, 4 left)" on a capped
   level). Two new tests on `ramLimited` cover the capped buttons, and
   CLAUDE.md records it. But it isn't in the approved-changes table, and
   no line says the owner approved it. Worth an explicit yes or no from
   the owner, then a table row.
3. **CauldronTest's bolt fuzz now starts at 1 unit instead of 0**
   (`6053e5d`). The old test, "bolts never pass the cap", could not fail
   (Phase 5 review 3.4.2). It became "adds exactly one bolt" plus a new
   "with the cap already full" test, both fuzzed over 1–60 units. That
   is stronger overall. The only case lost is zero units, which can't
   produce a bolt anyway.

### 3.3 Changed because the design changed (named in commit messages; not weakenings)

- **ParArmyTest's winning armies** for Two Roads, Kill Zone, The
  Gatehouse and Boiling Oil (`227fe40`): the old ones used more rams
  than the new limits allow. Each replacement still has to win at least
  18 of 20 seeds, and Two Roads gained a "split across both lanes wins
  none" test.
- **ParArmyTest's `wins`/`loses`** became one army per wave, and "an
  army that spends the whole budget is always played to the end" now
  spends it in every wave (`d21fca7`). On single-wave levels both run
  exactly as before.
- **`Support.Siege.runUntilOver`** now also stops when a break begins.
  On single-wave levels that makes no difference, since a started game
  is never back in `Planning`.
- **ClockTest** (`4475136`): the accumulator fuzzers now also fuzz the
  speed, and their upper bound is that speed's cap
  (`ticksPerFrameCap speed`) rather than the fixed `maxTicksPerFrame`.
  At normal speed the cap is the same 5. This is stronger: 2x is now
  covered too. The 10-second-frame test still pins the normal-speed cap
  to exactly `maxTicksPerFrame`.
- **UnitLimitTest** "a unit without a limit has none" now uses Two
  Roads' footmen, because its rams are now limited. **TowerTest**,
  **BallistaTest**, **CombatTest** and **LookoutTest** read shooting
  numbers through `Tower.shooting`; same assertions, with fallbacks that
  fail. **LookoutTest**'s check that its test levels aren't the fallback
  now compares tiles and kinds instead of counts, which is stronger.
- **MainTest**: `Main.init ()` became `Main.init Nothing` (flags); same
  assertions.

### 3.4 Gaps and weak spots in the new tests (not weakenings)

1. **No fuzz tests for waves.** `WaveTest` has 25 example tests and no
   fuzzer. The fuzz level in `GameTest` (`fuzzLevel`, line 512) is Two
   Roads, which has no waves. So none of the fuzzed invariants (budget
   never negative, HP within 0..max, progress never decreasing, bolt cap,
   determinism, "once over, stays over", "money is never made", "the
   budget bounds the army") ever crosses a break. Two of them depend on
   the starting budget being the only money, so they would need
   restating per wave ("spent ≤ starting budget + the budgets of the
   waves begun"). Hard rule 7 asks for fuzz tests of invariants. Waves
   added the clearest new invariants of the phase: rubble never comes
   back across a break, `wave` stays within 1..`waveCount`, and nothing
   is on the field during a break. A fuzz level with a second wave would
   cover all of them.
2. **Loose thresholds in the new par-army tests.** In ParArmyTest:
   - "12 footmen in wave 2 win on at most 14 of 20 seeds" (with the new
     towers). DECISIONS measured 23 of 50 (46%); 14 of 20 is 70%.
   - "holding everything back ... at most 12 of 20" (measured 10 of 20).
   - The Gauntlet's "priests in a block ... at most 3 of 20" (measured
     1 of 50).

   The second half of the first test ("on all 20 without them") carries
   the lesson, so it isn't empty. But the first half would still pass if
   the new towers mattered much less than they do now. Bounds nearer the
   measured values would catch balance drifting.
3. **Test name**: "all of the par army's units sent in wave 1 win on
   none of 20 seeds" sends only wave 1's part of the par army (4 sappers,
   6 footmen) and nothing in wave 2. The name suggests the whole par
   army is sent in wave 1, which the budget couldn't buy anyway. Suggest
   "the par army's wave-1 units, and nothing in wave 2, win none".
4. **"Gate: broken." in the hover line has no test**, as DECISIONS says.
   No test helper can set a gate's HP.

## 4. The simulation/rendering split

- **Imports:** no `Game.*` module (nor `src/Game.elm`) imports
  `Scene3d`, `WebGL`, `Browser`, `Html` or any `Render.*` module. The
  `NoRenderingInGame` rule enforcing this is unchanged.
- **Game rules in `Render.*`:** none. `Render.Board.outlines` draws
  whatever tiles it is given; which towers a lookout speeds up comes
  from `Game.spedUpBy`, which uses the same reach test (`Game.speedUp`)
  as the cooldown rule. `Render.Units` only gained the priest's shape and
  color.
- **Game rules in `Main`:** none, with one presentation slip.
  - `PauseGame`, `ChangeSpeed` and `TabVisibilityChanged Hidden` act
    only when `Game.status` is `Assault`. That is policy about the clock
    in the app, not a rule of the siege, so `Main` is the right place.
  - `viewDefenders`' "first wave a kind appears in" and `hoverText` work
    from level and game data for display only.
  - The slip: the break's status line (`Main.runningStatusText`, line 561)
    always says "Wave N is over and new towers stand", whether or not
    the coming wave adds any towers. Level data allows a wave with no
    towers (ParArmyTest's `reinforcementsWithoutNewTowers` is one).
    `Main` states a game fact here without asking the game. No built-in
    level hits it today.

## 5. Game-loop safety

- **Frame deltas clamped:** yes. `Clock.accumulate` clamps each delta to
  0–250 ms; NaN, negative and infinite deltas become 0 or 250
  (`Clock.sanitize`). The carried-over time is checked the same way.
- **Ticks per frame capped:** yes. 5 at normal speed, 10 at 2x
  (`ticksPerFrameCap`). Time beyond the cap is dropped, not caught up,
  and the leftover is always less than one tick. Fuzzed at both speeds
  with `Fuzz.float` (which includes NaN and ±Infinity). MainTest checks
  that a 10-second frame runs exactly the cap, at 1x and at 2x.
- **Paused when the tab is hidden:** yes, during the assault
  (`Main.updateSession`, `TabVisibilityChanged Hidden`). A paused clock
  runs no ticks (fuzzed over speed, reason and delta), and while paused
  no animation frames are asked for at all (`wantsAnimationFrames`).
  Showing the tab again doesn't resume; the player clicks Resume. Hiding
  the tab while the player has already paused keeps the player's
  reason. Tested in `MainTest`: "not while the assault is paused because
  the tab was hidden", "while the tab is hidden, frames don't advance
  the game", "hiding the tab while paused by the player keeps the
  player's pause". The subscription wiring itself can't be tested
  (elm-program-test can't simulate `Browser.Events`), as CLAUDE.md
  notes. The pure decision is tested.
- **Breaks between waves:** frames stop at the break, because the game
  reads as `Planning`, and start again when the next wave begins. The
  stall bug found this phase (frames stopping before the break could
  begin) has a regression test in MainTest, and DECISIONS records that
  it was shown to fail with the bug put back.
- **Not covered:** at 2x the worst case is 10 ticks per frame, twice the
  simulation work. The stress runs (`stress.sh`, 200 units and 200
  priests) are at 1x only. `levels.mjs --speed 2` was run on all levels,
  but those armies are a few dozen units, not 200. See 7.4.

## 6. Draw count

- **Static geometry merged:** yes. The board's tiles are merged into one
  mesh per color (grass, lane, tar, spawn).
- **Meshes built outside `view`:** yes. They are built once, in
  `LevelInPlay.start`, when a level is chosen. `LevelInPlay` is opaque,
  so the board can't drift from the level being played.
- **Per-frame entities:** the keep, towers and gates use elm-3d-scene's
  shared block and cylinder primitives (no mesh building). Each is still
  one draw call, about 3 per tower. Reinforcements' wave 2 brings it to
  7 towers. Units are one block each, at most `maxUnitsOnField` (200) on
  the field.
- **New this phase:** `Render.Board.outlines`, 4 quads around each tower
  a hovered lookout speeds up, built in `view`. I read
  `Scene3d.quad`'s source (elm-3d-scene 1.1.0, `Entity.quadMesh`): it
  reuses one shared vertex buffer and passes the corners as shader
  uniforms, so building quads every frame costs no mesh upload. The
  count is bounded by the level's towers and appears only while
  hovering a lookout. Fine.
- **Caps on projectiles and effects:** bolts are capped at `maxShots`
  (32), oldest dropped. The cap is fuzzed in `GameTest` ("live tower
  bolts never exceed the cap"), and CauldronTest's full-cap test can now
  fail. There are no other effects lists.

## 7. Other findings

### 7.1 DECISIONS's approved-changes table (repeat of 3.2, because it matters)

The table is how the owner audits rule 6. It is missing the 230-budget
change and, if approved, the `uncapped` HUD tests, and its header claims
every change tightened. Add the rows and reword the header.

### 7.2 Stale docs

- `docs/DECISIONS.md`, "Where the project departs from the seed":
  "`Game.Phase` has three cases, not four". It now has four
  (`PlanningPhase | AssaultPhase | RegroupPhase | OverPhase`). The
  point about `Over Outcome` still stands; the count doesn't.
- `docs/OPEN-QUESTIONS.md`, "Board and level": "Nine built-in levels".
  There are fifteen.

### 7.3 The break's status line asserts new towers (see 4)

`Main.runningStatusText`: say "new towers stand" only when
`Level.waves` gives the coming wave any towers, or ask `Game` for it.

### 7.4 Hot spots in the tick, which matter more at 2x

The priest's heal step was fixed this phase to work out each unit's
position once per tick (`healUnits`, "finding a point on a lane rebuilds
the lane's path"). The older steps still pay that cost repeatedly:

- `Game.chooseTargets` calls `unitPosition`, which calls
  `Level.pointOnLane`, which rebuilds the lane's polyline. It does this
  for every unit, for every tower, twice (once in `isInRange`, again in
  the sort). On The Gauntlet that is 7 towers × every unit × 2 per tick.
- `fireCatapults` (`siegeTarget`) and `walk`/`unitsReachKeep`
  (`Level.laneLength`, per unit) do similar per-unit lane work.
- `attackGates`, `sapTowers` and `fireCatapults` rebuild the unit list
  with `done ++ [ unit ]`, which is quadratic in the number of units.
  `healUnits` shows the cheaper pattern (`::` then one `List.reverse`).

None of this has failed a measurement yet: both stress modes average
16.7 ms, the display's frame time. But that also means the measurement
shows no headroom, and 2x doubles the work. Run `stress.sh` at 2x (both
modes) before relying on it. Working out positions once per tick, as
`healUnits` now does, would help most.

### 7.5 Dev-only `?level=` start: a dead "Next level" button

Starting a locked level through the dev server's `?level=` flag and
winning it shows "Next level: X". Clicking it does nothing:
`Campaign.recordWin` ignores a win on a locked level, so X stays locked
and `ChooseLevel` refuses it (`Main.elm` lines 172 and 490;
`Game/Campaign.elm` lines 98–114). Dev only, since production passes
`null`, and `levels.mjs` doesn't click it. Worth one line in
`tools/README.md` so nobody mistakes it for a bug in the game.

### 7.6 Two copies of the par armies

`tests/Game/ParArmyTest.elm` and `tools/browser/par-armies.json` agree
today. I compared all 15 entries, including Reinforcements' wave 2 and
The Gauntlet's interleaved order. Nothing checks that they agree (tests
can't read files). `levels.mjs` does refuse to start if a level has no
entry, but that doesn't catch an entry that differs. Known and
documented; still a standing risk.

### 7.7 Good practices worth keeping

- Every commit that touches tests says which tests changed and why, and
  separates "stronger", "same assertions" and "changed because the
  design changed".
- Bugs found this phase each got a regression test, shown to fail with
  the bug put back (85cd4bc). That includes the WaveTest rubble check,
  which had been damaging a tile with no tower and so couldn't fail.
- "The fallback isn't used" checks on every derived test level.
- The waves rules were each broken on purpose and the matching test seen
  to fail (commit `2ce4067`).

## Action items (priority order)

1. Add the 230-budget fuzzer change to DECISIONS's approved-changes
   table, reword its header, and get the owner's explicit yes or no on
   the `uncapped` HUD-test change (3.2).
2. Add a fuzz level with a second wave, and run the `GameTest`
   invariants over it, restating "money is never made" and "the budget
   bounds the army" to count the waves begun. Add fuzzed wave invariants:
   rubble never comes back, `1 <= wave <= waveCount`, and the field is
   empty during a break (3.4.1).
3. Fix STATE.md items 1.1–1.9, and the two stale lines in DECISIONS and
   OPEN-QUESTIONS (7.2).
4. Run `stress.sh` at 2x in both modes. If it fails, work out unit
   positions once per tick for tower targeting and catapults (7.4).
5. Make the break's status line true for waves without towers (7.3).
6. Consider moving `wave` into the phase and giving the break its own
   `Status` case or `Game.isBreak` (2.1–2.3). Do it before any third
   kind of phase or more wave logic arrives.
7. Tighten the loose par-army bounds toward their measured values, and
   rename the misleading Reinforcements test (3.4.2, 3.4.3).

## `npm run check` result

Run on `85cd4bc` during this review: exit code 0. elm-test passed 654
tests with 0 failures. elm-review found no errors. The review-rule tests
passed 8 of 8. `tools/check.sh` reported "tools: ok". The compile,
elm-format and `vite build` steps passed as part of the same run.

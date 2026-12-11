# Review: Phase 4 attackers, 2026-12-10

Scope: the 14 commits after `9668a22` on branch `phase-4-attackers`, from
`5d95500` (the owner's answers) to `b798c34` (README). That is four new
units (scout, shieldbearer, sapper, catapult), four new levels (6 to 9:
Drawing Fire, Shield Wall, Sappers' Road, Out of Reach), the HUD unit
description, and real tower damage. The last review ended at `c8bc5d3`;
`70d628e` (its fixes) and `9668a22` (docs) sit between the two and were
only skimmed. I read the code first and the docs second.

How this was verified:

- `npm run check` on `b798c34`, clean tree: exit 0. elm-test 398 passed,
  0 failed (20 s); elm-review "no errors"; elm-format clean; review-rule
  tests 8 passed; `vite build` ok; `tools/check.sh` "tools: ok". The
  whole check took 2 min 12 s.
- `git diff 9668a22..HEAD` read in full for `src/`, `tests/` and the
  docs; `tools/` skimmed. Every commit message compared with its diff.
- Three throw-away tests run in a scratch copy of `src/`, `elm.json` and
  `tests/Support/` outside the repo (the repo was not touched): a sapper
  next to a tower beside the last lane tile (finding 7.1), mixed armies of
  every unit on a gated level checked every tick for a unit past a
  standing gate (no failures, 9 games of 4000 ticks), and which units
  reach the keep on Drawing Fire (7.3).
- I did not play the game in a browser and did not re-run
  `tools/browser/stress.sh` or `tools/balance/run.sh`. I did not break
  code to see tests fail; where I say a test could pass for the wrong
  reason, that comes from reading it.

## Summary

The phase is in good shape. Each unit came with its own tests, each level
with par armies and at least one test of the mechanic it teaches (the
lesson from Phase 3 was applied). The simulation/rendering split holds,
the game loop is untouched, no check was weakened in a way that matters,
and the commit messages name their test changes accurately, which they
didn't in Phase 3.

Main findings:

1. **STATE.md's list of what one tick does is missing two of its ten
   stages** (sapping and catapult fire) and the shieldbearer taunt, and
   several other paragraphs are stale (section 1).
2. **A sapper next to a tower beside the last tile of its lane hits it
   once and then walks into the keep** instead of tearing it down (7.1).
   No built-in level has such a tower, so the player can't see it today.
3. **Abilities are modelled two ways** (2.1): the catapult's ranged attack
   is data on its stats, but sapping and taunting are `if kind == Sapper`
   and `if kind == Shieldbearer` in `Game`. Every unit also carries a
   `reload` counter that only means something for catapults.
4. **The gate fuzz tests still only use footmen and rams** (3.3), so the
   new interactions with gates (a sapper choosing between a gate and a
   tower, a catapult knocking a gate down from range) are covered only by
   examples.

## 1. STATE.md vs reality

The `Model`, `Screen`, `Session` and `Msg` listings still match
`src/Main.elm` exactly (3 model fields, 2 screens, 4 session fields, 11
messages; `Main` changed by one line this phase, the HUD description). The
`Msg` table matches `updateModel`/`updateSession`. `UnitKind`, `Stats`
(`towerDamage`, `ranged : Maybe Ranged`), `Unit.reload`, `UnitAction`
with `Sapping`, `TowerCondition` and `damageTowers` are described
correctly in the sections that were updated.

Mismatches:

1. **The tick (`Game.step`) list has 8 steps; the code has 10 stages.**
   The real order (`src/Game.elm`, `step`) is: `moveUnits`,
   `attackGates`, **`sapTowers`**, `unitsReachKeep`, `ageShots`,
   **`fireCatapults`**, `fireTowers`, `removeDead`, `spawnWaiting`,
   `decidePhase`. STATE's list has no step for sappers hitting towers and
   none for catapults firing. Order matters to a reader: catapults fire
   before towers, so a tower a catapult destroys this tick doesn't fire;
   and sapping happens before units reach the keep (relevant to 7.1).
2. **Step 5 (towers fire) says a ready tower "hits the nearest living
   unit within its kind's range".** Since `fa66f92` it is
   `Game.chooseTarget`: the nearest shieldbearer in range if there is one,
   otherwise the nearest unit. The taunt isn't mentioned anywhere in
   STATE.
3. **Step 1 (movement)** says units move "never past the next standing
   gate". Sappers also stop at towers. (The `UnitAction` paragraph says
   so, but the step list doesn't.) Step 2 doesn't say catapult shots
   damage gates too.
4. **`Level.all`** is described as five levels ending with The
   Gatehouse. It has nine: `drawingFire`, `shieldWall`, `sappersRoad`
   and `outOfReach` were added.
5. **Numbers that are no longer true:** "The starting budget ... from 100
   on The Approach to 240 on Kill Zone" (Out of Reach is 250), and
   "`keepHp` starts at ... 50 on The Approach, 120 on the others" (Drawing
   Fire 40; Shield Wall, Sappers' Road and Out of Reach 60).
6. **`Shot`** is described as "a purely visual bolt from a tower to the
   unit it hit". Catapult shots are also `Shot`s, from a unit to a tower
   or gate. The same stale wording is in the doc comment on `Game.Shot`
   (`src/Game.elm` line 153) and the module comment of
   `Render.Shots` ("Tower bolts ... from the tower to the unit it hit").
7. **Lane geometry** lists `laneTiles`, `laneLength`, `pointOnLane` and
   `gateStop`, but not `Level.sapStop`, which is exposed and used by
   `Game`. (It is described in the `UnitAction` paragraph.)
8. **The tower bullet** says "Sappers damage towers (Phase 4), through
   `damageTowers`". Catapults do too, through the same function.
9. **The rendering paragraph** says a destroyed tower is drawn as rubble
   and gates drawn lower, but not that a damaged tower is drawn shorter
   (`Render.Structures.towerHealth`, added in `542dda5`).
10. Minor: the fixture section doesn't mention that fixture units start
    with `reload = 0`, or (as the code's doc comment does) that a unit
    placed exactly at a gate starts attacking it on the next tick.

OPEN-QUESTIONS.md is also stale in three places:

- "there is no way to attack a gate from range yet" (under "Gates stop
  every unit"). The catapult does.
- "Towers have HP ... but nothing damages them yet ... The number 100 is a
  placeholder until something can hit towers." Sappers and catapults now
  do.
- The gate-damage table lists only footman and ram. Four more kinds now
  hit gates, and the sapper's 1 damage comes every 30 ticks (its
  `attackCooldownTicks` is shared by gates and towers), so it does 2 a
  second at a gate, the same as a footman. That may surprise a reader who
  sees "gate damage 1".
- Note (2) in "Notes for later, from the Phase 3 review" (setTowerHp
  must not be the damage path) is done (`damageTowers`) but still reads as
  a to-do.

## 2. Modeling

### 2.1 Two ways of saying what a unit can do

`Game.Unit.Stats` now has `towerDamage : Int` (0 for all but the
sapper) and `ranged : Maybe Ranged` (only the catapult). But the rules
that use them are keyed differently:

- **Ranged attack: data.** `fireCatapults` asks `(Unit.stats
  unit.kind).ranged` and works for any kind that has one.
- **Sapping: the kind.** `Game.nextStop` adds tower stops only
  `if unit.kind == Sapper`; `sapTowers` then deals `towerDamage`. So a
  kind given `towerDamage > 0` would never stop at a tower, and the
  sapper with `towerDamage = 0` would stand at a tower forever. Two tests
  hold this together ("only sappers damage towers", "the sapper's tower
  damage is at least 1"), so it is safe today, but the truth lives in two
  places.
- **Taunt: the kind.** `chooseTarget` filters `unit.kind ==
  Shieldbearer`. There is no stat for it.

In TypeScript terms: one ability is an optional field on the unit's
config, the other two are `if (unit.kind === "sapper")` in the engine.
Phase 1's goal was "units are data the code reads". Before Phase 5
(per-tower targeting) and the priest, it would be worth choosing one
pattern, for example `abilities : { saps : Maybe Sap, taunts : Bool,
ranged : Maybe Ranged }` or a custom type, so that "what makes a sapper
a sapper" is in one place.

### 2.2 `Unit.reload` exists on every unit

`Game.Unit` has `reload : Int`, documented "always 0 for other units".
A footman with `reload = 7` is representable; nothing reads it, so it is
harmless, but it is exactly the "field that only means something in one
case" pattern the project avoided elsewhere (`TowerCondition`,
`UnitAction`). Since `Game` is opaque, only `Game`'s own code could set
it wrongly; `newUnit` and the fixture both set 0. Noted, not a defect. If
2.1 is reworked, the reload could move with the ranged ability.

### 2.3 New custom types (good)

- `UnitAction` gained `Sapping { tower : Tile, cooldown : Int }`, next to
  `Attacking { gate, cooldown }`. A unit can't be sapping and attacking a
  gate at once, and the cooldown only exists while stopped.
- `SiegeTarget = TowerAt Tile | GateAt Tile` (internal) keeps the
  catapult's choice explicit instead of a pair of `Maybe`s.

### 2.4 Representable-but-unreachable states (internal only)

- A non-sapper in `Sapping`, or a unit `Sapping` a tile with no tower:
  only `nextStop` creates `Sapping`, and it checks both.
- A unit whose `progress` is past a tower's `sapStop` while that tower
  stands: allowed and fine (the sapper simply won't stop for it). The
  fixture `assaultUnderWay` can place a sapper there, which tests may want.

### 2.5 Records with several `Maybe`s or booleans

None in the new code. `Stats` has one `Maybe` (`ranged`); see 2.1.

### 2.6 Carried over from Phase 3: `Game.towers` empty while planning

Still open (recorded in OPEN-QUESTIONS as note (1)), and it grew:
`Render.Structures.entity` now joins the level's tower sites to the
game's towers by tile **twice**, once in `isRubble` and once in the new
`towerHealth`, which returns 1 when the tile isn't found ("full while
planning"). A tower missing from `Game.towers` during the assault would
also silently draw at full health. If `Game.towers` returned the level's
towers as `Standing` at full HP while planning (as `Game.gates` already
does for gates), the renderer could draw `Game.towers` directly and both
helpers would become a single `case`.

## 3. Weakened checks (`9668a22..HEAD`)

### 3.1 Configuration

No changes to `review/` (config, rule, rule tests), `review/suppressed/`
(still empty), `elm.json`, `review/elm.json`, `package.json` or
`tools/check.sh`. No `Test.skip`, `Test.only`, `Test.todo` or `Debug.`
anywhere in `src/` or `tests/`.

`@test-helper` tags added: `Render.Structures.towerHealth` (used by
`entity` in the same module; exposed for its test) and `Unit.all`
(already tagged; still only tests use it). Both proper.

### 3.2 Existing tests and fuzzers changed

| Test | Commit | Change | Assessment |
| --- | --- | --- | --- |
| `OutcomeTest` `cheapestCost` | `07457da` | cheapest unit in the game → cheapest unit the level offers | **Correct, not loosened.** With the scout (5) the old helper was wrong for a level that offers only footmen. Stated in the message. |
| `GameTest` `cheapestCost` | `07457da`, then `fa66f92` | → the level's cheapest unit; then → `fuzzLevel`'s cheapest (the scout) | See below. |
| `GameTest` fuzzers (`history`, `run`, `campaignFuzzer`) | `fa66f92` | play `fuzzLevel` (Two Roads offering every unit) instead of Two Roads | **Stronger.** Before, random orders of the new kinds were refused, so the new units were never fuzzed. Stated in the message. |
| `GameTest` campaign fuzz | `542dda5` | new check: towers never recover; new distribution "at least 10% destroy a tower" | Stronger. Checked on every tick (`campaignHistory` has one entry per tick). |
| `GateTest` `isAttacking` | `542dda5` | new `Sapping _ -> False` branch | Needed for the new constructor; no behavior change. Stated. |
| `SapperTest` "other units walk past towers" | `e7f5387` | 10 ticks → 30 | Fine: the catapult needs 30 ticks to pass. Stated. But see 3.3. |
| `TowerHpTest` | `542dda5` | module comment only | No change to checks. |

**"The budget bounds the army" now allows 40 units, not 20.** The test
says the number of units on the field never exceeds `budget //
cheapestCost`. On Two Roads (budget 200, footman 10) that was 20. On
`fuzzLevel` the cheapest unit is the scout (5), so the bound is 40. For a
level that offers scouts, 40 is the correct bound, and `fa66f92` says it
"now uses that level's cheapest unit (the scout), the correct bound for
that level". But the message doesn't say the number doubled, and the
commit just before (`07457da`) had argued that a bound of 40 would be
"silently allowing 40 units instead of 20". The test now can't catch, for
example, a bug that lets 30 footmen onto the field from a 200 budget.
"The budget never goes negative" would catch the overspending, so the
practical loss is small. Suggested: keep the 40 bound, and add a second
property that is exact, such as "the sum of the costs of units on the
field, waiting and already spent never exceeds the starting budget".

**`fuzzLevel` and other test levels fall back silently.** `fuzzLevel`,
`SapperTest.oneTower`, `TauntTest.oneTower` and
`CatapultTest.offeringEveryUnit` all end in
`Result.withDefault Level.level`. If `fromDefinition` ever rejected the
edited definition, they would quietly use plain Two Roads, which doesn't
offer the new units, and the fixture would drop them. For `fuzzLevel`
the "destroys a tower" distribution would then fail (only sappers and
catapults destroy towers), so it is guarded indirectly. The others have
no guard of their own; the Phase 3 helpers (`GateTest.gated`,
`MainProgramTest.gatedLevel`) each have a "fails if the fallback is
used" test, and these should too.

### 3.3 New tests, and where they are weak

New: `UnitTest` (6), `TauntTest` (5, one fuzz), `SapperTest` (14),
`CatapultTest` (11), the HUD description test in `MainProgramTest`,
`StructuresTest` tower health, and per-level tests in `ParArmyTest`
(4 par entries, 14 mechanic/negative tests). Most check exact values and
were confirmed by breaking the code (the messages say what was broken).
Weak spots:

- **`SapperTest` "other units walk past towers without stopping"** keeps
  only the units that did *not* walk past and expects `[]`. If the
  fixture dropped units (for example the `oneTower` fallback above), the
  list would be empty and the test would pass while checking nothing.
  Same pattern as the Phase 3 `List.all` finding. Assert the kinds that
  walked past instead.
- **`CatapultTest` "it doesn't fire at a tower out of its range"** passes
  if the catapult is missing from the field (the tower stays at full
  HP). Add a check that the catapult is there.
- **The gate fuzz tests use only footmen and rams**
  (`GateTest.armyFuzzer`, `Fuzz.oneOfValues [ Footman, Ram ]`). The new
  units add new paths to the "never past a standing gate" and "progress
  never decreases" invariants: `nextStop` now merges gate stops with
  sapper tower stops, and catapults remove gates from range. My scratch
  run of mixed armies on The Gatehouse found no violation, but the
  property tests don't cover it. Widening the fuzzer to `Unit.all` (on a
  gated level offering every unit) is cheap.
- **Not tested:** the catapult's tie-break (a tower and a gate at the same
  distance: tower first, as documented); a catapult stopped at a gate
  both hitting it in melee and shelling it (documented in DECISIONS as
  intended); a catapult firing at a tower it has already walked past or
  at a gate on another lane (allowed by `siegeTarget`; see 7.4).
- **Shield Wall's** "no other unit loses HP while a shieldbearer is at
  the gate" is a good mechanic test, and it requires at least 100 such
  ticks so it can't pass empty.

## 4. The simulation/rendering split

- No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, `Html`, or
  anything from `Render`, `Main`, `LevelInPlay` or `FrameReadout`. The
  `NoRenderingInGame` rule passed.
- `Render.Units` gained a size and color per new kind; `Render.Structures`
  gained `towerHealth` (HP / maxHp, clamped) and a shorter shaft. Both are
  drawing decisions.
- `Main` gained one line: the selected unit's description from
  `Unit.stats`. No rules.
- `Render.Units`, `Render.Structures` and the new levels never refer to
  sapping, taunting or ranged rules. All rules are in `Game`.

## 5. Game-loop safety

Unchanged and still sound. `Game.Clock`, `Main.wantsAnimationFrames`,
`Main.update`'s visibility handling and their tests were not touched:

- Frame deltas are clamped (NaN and negative count as 0, at most 250 ms)
  and ticks per frame capped at 5; fuzz-tested in `ClockTest`, wiring in
  `MainTest`.
- Hiding the tab pauses the assault; tested in `MainTest` and
  `MainProgramTest`. A stalled assault asks for no frames.
- New ways to get stuck, checked by reading: a sapper at a tower always
  makes progress (a test requires `towerDamage >= 1`, and towers can't
  heal), every kind still damages gates (the Phase 3 test covers
  `Unit.all`, so the four new kinds too), and catapult shots exist only
  while units do, so `isStalled` still becomes true when the field empties.

## 6. Draw count

- Static board geometry is still merged and built once in
  `LevelInPlay.start`, not in `view`.
- Each new unit kind is the same shared block primitive, one draw call per
  unit, capped at `Game.maxUnitsOnField` (200). The shorter tower is the
  same cylinder with a different length. No new meshes in `view`.
- Catapult shots use the same `Shot` list and the same `maxShots` (32)
  cap as tower bolts (`addShot`). With many catapults, catapult shots can
  push tower bolts out early; visual only.
- Per-tick work grew: each walking sapper calls `Level.sapStop` (which
  rebuilds the lane's tile list) for every standing tower, and each
  catapult sorts every tower and gate by distance. `attackGates`,
  `sapTowers` and `fireCatapults` each build their unit list with
  `done ++ [ x ]` in a fold, which is quadratic in the number of units.
  DECISIONS records one-off browser runs with 160 sappers and 96
  catapults at 16.7 ms average, so this is fine now. I did not re-run
  them.

## 7. Other findings

### 7.1 A sapper next to a tower beside the last lane tile hits it once and leaves

`Level.sapStop` returns the distance of the first lane tile that shares an
edge with the tower: the k-th tile is at k meters. `Level.laneLength` is
the distance from the first tile's center to the last tile's center, so
for a tower beside the **last** tile, the sap stop equals the lane's
length. In `Game.step`, `moveUnits` stops the sapper there and sets
`Sapping`; `sapTowers` hits the tower once (the first hit lands on
arrival); then `unitsReachKeep` sees `progress >= laneLength`, hits the
keep and removes the sapper.

Reproduced in the scratch copy: Sappers' Road with a single tower moved to
(13, 3), beside the road's last tile (13, 4); a sapper at 12.9 m.
After 5 ticks the tower is at 75 of 100 HP, the sapper is gone and the
keep went from 60 to 55. Every other tower position gets sapped until it
falls.

No built-in level has a tower beside a lane's last tile (Sappers' Road's
nearest is (12, 3), beside tile 12), so players can't see this today, and
the validator allows such towers. Options: stop one step short (or not at
all) for the last tile and document it; have `sapStop` return `Nothing`
for the last tile, like the spawn tile; or check sappers before keep
arrival in a way that lets them stay. A test for this case should come
first.

### 7.2 Catapult shots are drawn as falling arrows

`Render.Shots.shotEntity` draws every shot from 1.5 m ("the tower top")
down to 0.3 m ("unit height"). For a catapult that means its shell starts
1.5 m above the catapult and lands at the foot of the tower, over 8
ticks (0.13 s), looking exactly like an arrow. It works, and the browser
check says the towers were seen falling, but a player may not be able to
tell who is shooting whom, which matters for Out of Reach's lesson. A
`Shot` that says who fired (tower or unit) would let the renderer draw an
arc upward instead. Low priority.

### 7.3 Drawing Fire: the win needs both the decoy and the scouts' own damage

I counted the units that reach the keep in the par army (10 footmen then
10 scouts), seeds 1 to 10: 3 or 4 footmen and 4 or 5 scouts each time.
With 10 footmen alone, none reach it. So the decoy effect is real: the
scouts get 3 to 4 footmen through who would otherwise die.

But with 3 footmen (30 damage) against a 40 HP keep, which happened on 7
of 10 seeds, the scouts' own keep damage (3 each) is needed too. The
test "the par army's win needs footmen at the keep: its 10 scouts alone
can't do the keep's damage" and its comment ("the scouts took arrows
meant for them") are correct as far as they go, but they don't show the
margin: 42 to 45 damage against 40. A one-point change to scout keep
damage or a footman's HP could tip the level. A test like the ones for
Sappers' Road and Out of Reach ("the par army gets at least 3 footmen to
the keep on every seed", with "10 footmen alone get none there") would
test the mechanic directly and catch drift.

### 7.4 Catapult targeting has no notion of "ahead"

`Game.siegeTarget` picks the nearest standing tower or gate within
3.5 m of the catapult, anywhere. On a two-lane level it can spend shots on
a gate on the other lane, and it keeps shelling towers it has walked past.
Neither is wrong (DECISIONS only says "nearest"), and Out of Reach has one
lane and no gate, so the levels don't show it. Worth a line in
OPEN-QUESTIONS next to tower targeting, since Phase 5 is about targeting
rules.

### 7.5 Shield Wall's taunt can be skipped

Recorded in DECISIONS as the owner's choice: 8 rams alone win 50 of 50.
The mechanic test (no other unit hurt while a shieldbearer holds the gate)
does show the taunt working when it is used. OPEN-QUESTIONS also notes the
tower at (6, 3) hides the gate fight from the camera. No action beyond
what's recorded.

### 7.6 Smaller points

- `Main.viewHud` shows the description as a plain `<p class=
  "unit-description">`. DECISIONS notes the unit row wraps with five
  units; fine.
- The `Game.Unit.Stats` lines are one 250-character record per unit.
  Readable enough, but a table in OPEN-QUESTIONS with all six units
  (cost, HP, speed, keep, gate, tower, ranged) would help the owner, who
  doesn't read Elm. Today the table there has two rows.
- `tools/README.md` and CLAUDE.md say the balance report now takes about
  2 minutes; `npm run check` itself took 2 min 12 s here, of which the
  elm-test run was 20 s.

### 7.7 Good practices worth keeping

- Every level has a test of the mechanic it teaches, not only win/lose:
  "sappers destroy at least 3 towers on every seed", "catapults destroy at
  least 3", "no other unit loses HP while a shieldbearer holds the gate",
  "no tower stands beside the road" for Out of Reach.
- Each commit message lists the tests added and changed and says which
  breakage made which test fail.
- When the sapper's numbers changed from the roadmap's (40 → 60 HP), the
  reason went into DECISIONS and the commit.
- `damageTowers` is the only real damage path and can't revive a tower,
  as the Phase 3 review asked, with a fuzz test that requires towers to
  actually fall in at least 10% of games.
- The roadmap's guess (scouts first) was tested, found wrong, and the
  level, HUD text and DECISIONS were changed to match what the simulation
  does.

## Action items (priority order)

1. Update STATE.md (section 1): the full ten-stage tick with sapping and
   catapult fire, the taunt in tower targeting, nine levels, budget and
   keep HP ranges, `Shot` from units, `sapStop`, catapults in
   `damageTowers`, damaged towers drawn shorter. Fix the `Game.Shot` and
   `Render.Shots` doc comments. Fix the four stale OPEN-QUESTIONS items
   and extend its unit table to all six units.
2. Decide what a sapper does at a tower beside the last lane tile (7.1);
   write the test first.
3. Widen `GateTest.armyFuzzer` to every unit kind on a gated level that
   offers them all (3.3).
4. Make `SapperTest` "other units walk past towers" and `CatapultTest`
   "doesn't fire at a tower out of its range" fail when the unit is
   missing; give `fuzzLevel`, `SapperTest.oneTower`, `TauntTest.oneTower`
   and `CatapultTest.offeringEveryUnit` a "not the fallback" check (3.2,
   3.3).
5. Add a Drawing Fire test that the par army gets footmen to the keep on
   every seed (7.3), and consider an exact budget property next to the
   loosened "budget bounds the army" bound (3.2).
6. Before Phase 5: pick one way to describe unit abilities (2.1, 2.2);
   make `Game.towers` return standing towers while planning (2.6); note
   catapult target choice in OPEN-QUESTIONS (7.4); consider a distinct
   catapult shot (7.2).

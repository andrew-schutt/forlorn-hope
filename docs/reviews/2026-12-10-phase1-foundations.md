# Review: Phase 1 foundations, 2026-12-10

Scope: everything since the last review (`docs/reviews/2026-12-09-slice-final.md`,
added in `8903068`), which is `8903068..HEAD` on branch `phase-1-foundations`.
That covers the four commits on `main` after the review (`65aec3a`, `c972f0a`,
`cd2910d`, `c6419f8`, plus `29abbd1` adding `CLAUDE.md`) and the eight commits
in `main..HEAD` (`efa96a8` to `6baeb04`).

How this was checked: I read every file in `src/`, the changed tests, the
review rule and config, `package.json` and `tools/check.sh`, and compared them
with `docs/STATE.md`. I listed every `Test.test`/`Test.fuzz`/`Test.describe`
name at `8903068` and at `HEAD` and diffed the lists, and read the diffs of
every test file that was rewritten. I ran `npm run check` on `HEAD`: it passed
(compile, elm-test, elm-review, elm-format, review-rule tests, vite build,
`tools/check.sh`). I did not run the game in a browser. I changed no code.

Note for a TypeScript reader: in Elm, an "opaque type" is a type whose
constructor isn't exported, like a class with a private constructor; a
"custom type" is a discriminated union; `Maybe a` is `a | null`.

## Summary

The phase did what the roadmap asked, and did it carefully. `Game` and
`Level` are now opaque, levels are validated by `Level.fromDefinition` and
that validation is fuzz-tested against an independent restatement of the
rules, the renderer draws the game's own level, board size and tower kinds
come from the level, and no test was removed or skipped. The check pipeline
only got stricter. `STATE.md` is accurate in substance.

The findings worth acting on, most important first:

1. **A paused clock survives Restart** (section 2.1). Hide the tab during an
   assault, come back, press Restart: the game is back in planning but the
   HUD says "Paused (the tab was hidden)." and shows Resume, and after
   "Start assault" nothing moves until Resume is clicked. The docs say
   hiding the tab during planning does nothing; this is the state they say
   can't happen. Not tested.
2. **The picking tests on three board sizes don't check the board is on
   screen** (section 7.1). The "camera frames whatever board it is given"
   claim is verified only by eye, on one size.
3. **The unit count is no longer bounded by anything the code controls**
   (section 6). It used to be "200 budget / 10 per footman = 20"; now the
   budget comes from the level, and `fromDefinition` accepts any budget.
4. **The test fixture `Game.assaultUnderWay` is a public production API**
   and its "can't build an impossible state" promise has holes (section 2.3).
5. **`Model.game` and `Model.board` each carry a level** and are kept in
   step only by convention (section 2.2). The test for it checks a label,
   on a level whose board is identical to the default.

## 1. STATE.md vs reality

`docs/STATE.md` matches the code for `Main.Model` (all six fields, types and
initial values), every `Main.Msg` constructor and what `update` does with it,
the subscriptions, `Game`'s internal record and `Phase`, `Battle`, `Tower`,
`Shot`, `Unit`, the tick order in `Game.step`, the defeat and victory rules,
`Game.assaultUnderWay`'s corrections, `Level.Definition` and the list of
validity rules, `Clock`, and `FrameReadout`. I checked each line against
`src/Main.elm`, `src/Game.elm`, `src/Game/Level.elm`, `src/Game/Clock.elm` and
`src/FrameReadout.elm`.

Mismatches and omissions, all minor:

1. **`RestartGame` row.** STATE says "Clock, selection and readout are kept as
   they are". Also kept: `hoveredTile`. More importantly, it doesn't say what
   keeping the clock means: a `Paused` clock is carried into the new game's
   planning phase (see 2.1). The `TabVisibilityChanged` row and the
   OPEN-QUESTIONS "Pause" entry say pausing never happens outside the
   assault, which is not true after a restart.
2. **"So no code outside `Game` can build a state the rules can't reach"**
   (section "`Game.Game`"). `Game.assaultUnderWay` is exported from the
   production module and is callable from `Main` or `Render.*`. It doesn't
   sanitize bolts (see 2.3), so the claim is a little too strong.
3. **"Reading a level"** lists `definition, size, lanes, keep, keepHp,
   budget, towers, keepTiles, laneAt`. `Game.Level` also exports `laneTiles`,
   `laneLength`, `pointOnLane` and `describeProblem` (the last is mentioned
   elsewhere in STATE, the first three are not).
4. **"`Level.level` ... is written as a `Definition` inside `Game.Level`".**
   It is written with the private `Level` constructor directly
   (`Game/Level.elm`, `level`), so it never goes through `fromDefinition`.
   A test checks that `fromDefinition` would accept it, which is the right
   safeguard; STATE should say the check is a test, not the constructor.
5. **`Game.shots` after the end.** STATE says the frozen battle is shown
   "with its units, but not its bolts". True of the display
   (`Main.battleEntities`), but `Game.shots` still returns the last tick's
   bolts after the end. The `Game.shots` doc comment says so; STATE's
   "Reading a game" table should too.

No mismatch in `Msg` names, payloads, or `update` behavior.

## 2. Modeling

### 2.1 The pause lives outside the game and outlives it (bug)

`Main.Model.clock` is `Running Float | Paused` and is independent of the game
phase. `Main.update`:

- `TabVisibilityChanged Hidden` pauses only when `Game.status` is `Assault`.
- `RestartGame` replaces `game` and leaves `clock` alone.

So "paused while planning" is reachable: assault, hide tab, show tab, click
Restart. Then `Main.statusText` shows "Paused (the tab was hidden)." during
planning, the Resume button is shown, and after "Start assault",
`Main.wantsAnimationFrames` is false (clock paused) so the assault does not
move until the player finds Resume. The same happens if the player restarts
while paused at any time.

This is exactly the "boolean that should be a custom type" problem: whether
the game is paused only makes sense during the assault, but the type lets it
exist in any phase. Options: reset the clock in `RestartGame`
(`Clock.start`), or move "paused" into the game-loop state so it only exists
alongside an assault. Either way, add a `MainTest` case: hide during
assault, restart, start assault, one frame advances the game.

### 2.2 Two copies of the level in `Model`

`Model.game` holds a `Level`, and `Model.board : Render.Board.Meshes` holds
another (`Render.Board.Meshes` stores `level` so `builtFor` can return it).
They are kept equal only because `Main.newGameOn` sets both and `RestartGame`
reuses the same level. Nothing stops a future `update` branch writing
`{ model | game = Game.init otherLevel seed }` without rebuilding the board.

The guard test, `MainTest` "a new game on a level draws that level's board,
not the default one", compares `Game.level model.game` with
`Render.Board.builtFor model.board`. Two weaknesses:

- It checks the label stored next to the meshes, not the meshes.
  `Render.Board.meshes` could store `level` and build from something else
  and the test would pass (today `meshes` uses its argument consistently,
  so this is a weakness, not a bug).
- `otherLevel` is the default level with towers removed and a different
  budget. Its board (size and lanes, the only inputs to the meshes) is
  identical to the default's, so even a visual check would not tell them
  apart. A level with a different size or lanes would make the test mean
  what its name says.

A stronger shape is one field holding both, e.g. a `Session` (opaque) built
only by `newGameOn`, so the pair can't be updated separately.

### 2.3 The test fixture is public and not fully sanitizing

`Game.assaultUnderWay : Setup -> Game` (in `src/Game.elm`) is the only way
besides `init` to make a `Game`, and it is exported from the production
module. Nothing in `src/` uses it (I grepped), so it is test-only API in
production code. Its doc comment says it "can't build an impossible state".
Gaps:

- **Bolts are not sanitized.** Only the count is capped. `Setup.shots` can
  carry `ticksLeft` of 0, negative, or far above `shotLifetimeTicks`, and
  any `from`/`to` points. `CombatTest` uses `ticksLeft = 5000` on purpose.
  `Render.Shots.shotEntity` computes `travelled = 1 - ticksLeft / lifetime`,
  which goes negative for such bolts and draws them above the tower and
  beyond their start point. Harmless in tests, but it contradicts the
  promise. Either clamp `ticksLeft` to `1..shotLifetimeTicks` or drop the
  claim for bolts.
- **Budget is not capped above.** `max 0 given.budget` allows a budget above
  the level's starting budget, which the real game can never reach (budget
  only goes down).
- **A unit may start exactly at the lane's end** (progress is clamped to
  `0..laneLength`, end included). The real game never ends a tick with a
  unit there, because `unitsReachKeep` removes it. Tests rely on this
  (`GameTest` "canDeploy is false once the game is over", `MainProgramTest`
  `endedIn`), which is fine, but then the doc should not say "anything the
  real game could never produce is corrected".
- `FixtureTest`'s fuzzer (`setupFuzzer`) always uses `Level.level` and
  always builds bolts with `ticksLeft = 3`, so the bolt gap is not exercised.

elm-review's `NoUnused.Exports` (1.2.6, already installed) has
`reportUnusedProductionExports`, which reports exports used only by tests
unless they're tagged. Enabling it would be a tightening and needs the
owner's approval. It would flag `Game.assaultUnderWay`, `Game.seed`,
`Game.spawnSpacing`, `Level.withBudget`, `Level.keepTowers`,
`Level.definition`, `Level.fromDefinition`, `Level.describeProblem`,
`Level.keepTiles`, `Render.Board.builtFor`, `Clock.accumulate`,
`Clock.maxTicksPerFrame` and `FrameReadout.sampleCount` (all used only in
`tests/`, by my grep). Moving the fixture to its own module (the roadmap's
own suggestion was `Game.Fixture`) would at least make the test-only surface
visible.

Note also that `Level.fromDefinition` is only called from tests: today's one
level bypasses it. That's fine for a constant with a test, but when levels
come from a URL or editor (roadmap), that path must go through it.

### 2.4 Lanes have no identity except their whole record (carried over)

`Level.Lane` is a plain record `{ name, start, legs }`. `Msg.DeployToLane`
carries the whole record, `Order` and `Unit` each copy it, and
`Game.deploy` guards with `List.member lane (Level.lanes game.level)`
(structural equality). This works, and `fromDefinition` now rejects duplicate
names, so a name or index would be a safe key. The previous review raised it;
it is still open. Cost today: every `Level.laneLength unit.lane` and
`Game.unitPosition` rebuilds the lane's polyline (see 7.3).

### 2.5 Levels the validator accepts but the game handles badly

`Level.fromDefinition` (`problems` / `laneProblems` in `Game/Level.elm`)
accepts:

- **A lane with no legs** (`legs = []`): a single tile on column 0 next to
  a keep in column 1. Its length is 0, so a unit reaches the keep on the
  first tick after it spawns, in `unitsReachKeep`, which runs before
  `fireTowers`. Such units can't be shot. A rule "every lane has at least
  one leg" (or "a lane is at least N tiles") would close it.
- **An empty or blank lane name.** The HUD would show "Deploy to  lane".
- **Any budget**, however large (see section 6).
- **A keep anywhere on the board.** `Game.Board`'s doc comment says "the last
  column is the keep's edge", but nothing enforces it.
  `Render.Structures.keep` is also tuned for a 1 x 3 keep: on a keep one
  tile deep in y, its "tower on top" block is inverted (`y0 + 0.9` >
  `y1 - 0.9`); `Block3d.from` tolerates it, but the shape is wrong.

The independent rule statement in `LevelTest.followsTheRules` calls
`Level.laneTiles`, the production function, so a bug in `laneTiles` would be
shared by both sides of that fuzz test. Explicit lane-tile tests exist for
the fixed level, which reduces the risk.

### 2.6 Records with several `Maybe`s or booleans

None. `Model.hoveredTile : Maybe Tile` is the only `Maybe` field; `Phase`,
`Status`, `Outcome`, `Clock` and `FrameReadout` are all custom types that
remove the states the slice-final review flagged. Good work.

## 3. Weakened checks (`8903068..HEAD`)

### Configuration

- `review/src/ReviewConfig.elm`: **unchanged.**
- `review/src/NoRenderingInGame.elm` (`65aec3a`): **widened** to also forbid
  `Svg`, `VirtualDom` and `Math` imports in `Game.*`, with a new rule test.
  A tightening, recorded in DECISIONS.
- `package.json` (`c6419f8`): `check` now also runs `tools/check.sh`. A
  tightening, recorded in DECISIONS (the commit column says "the commit
  adding `tools/check.sh`" instead of the hash, `c6419f8`).
- `elm.json`, `review/elm.json`: unchanged. No suppression files exist
  (`review/suppressed/` is empty).

### Tests and fuzzers

I diffed the list of test and describe names between `8903068` and `HEAD`:
147 before, 188 after. **No test was removed.** The only two "removed" names
are renames: `BoardTest` "points outside the board map to no tile" now takes
a board size, and `LevelTest`'s describe was renamed. No `Test.skip`,
`Test.only` or `Test.todo` anywhere. Fuzz run counts: the campaign fuzzer is
unchanged at 100; the new level fuzzer runs 300.

Rewritten tests, read line by line:

- `CombatTest`, `OutcomeTest`, `GameTest`, `MainTest`, `MainProgramTest`
  (`a2e7ad5`, `2192503`): the tests that built `Over Victory` / `Assault`
  states by hand now go through `Game.assaultUnderWay` and reach the end by
  running a tick. This is **stronger**: the previous tests could build
  "won with keep HP left" and now can't. Expectations moved from
  `Maybe`-wrapped values (`Just 0`) to plain ones (`0`), which is equivalent
  because `Game.keepHp` now answers in every phase; where that mattered,
  a `Game.status` check was added ("starting the assault ..." in
  `OutcomeTest`). "starting the assault readies every tower in the level" now
  also checks cooldown 0 (stronger).
- `MainTest` "not after the game is over": previously ran 20,000 ticks from a
  real assault with budget forced to 0; now starts an empty assault with
  budget 0 and runs one tick. Equivalent intent, more direct, and it asserts
  `Over Defeat` instead of "keep HP > 0 and can't deploy". Not a loosening.
- `PickingTest` (`40c0fad`): the same seven tests now run on three board
  sizes. The center test now expects `(columns // 2, rows // 2)`, which is
  `(7, 4)` on 15 x 9 as before. Stronger, but see 7.1.
- `BoardTest`: now runs on three sizes and gains a `contains` test.
- `TowerTest`, `FixtureTest`, `ParArmyTest`, most of `LevelTest`: new.

Nothing was removed, skipped, loosened, narrowed or ignored.

One new test tests the helper, not the game: `ParArmyTest` "orders for a
lane the level doesn't have are skipped, not paid for". The skipping is done
by `Support.Siege.deployTo` (it filters by lane name before calling
`Game.deploy`), so `Game.deploy`'s own membership check is not what's being
tested. `GameTest` "deploying to a lane that isn't in the level does nothing" covers `Game.deploy` separately, so
this is a naming issue, not a gap.

Still open from the previous review: `ClockTest` "a paused clock runs no
ticks" uses `Fuzz.niceFloat`, which excludes NaN and infinities. (The other
clock fuzzers now use `Fuzz.float` for both inputs, which fixes the previous
review's other clock finding.)

## 4. The simulation/rendering split

- **Imports:** no `Game.*` module imports `Scene3d`, `WebGL`, `Browser`,
  `Html`, `Svg`, `VirtualDom`, `Math`, `Render` or `Main` (grep, and
  `NoRenderingInGame` passes). `Game.*` imports only `elm-units`,
  `elm-geometry`, `Random` and other `Game.*` modules.
- **Game rules in `Render.*` or `Main`:** none that matter.
  - The slice-final review's items are fixed: `Main` no longer computes keep
    HP or branches on the internal phase; it uses `Game.status`,
    `Game.keepHp`, `Game.canDeploy`.
  - `Main.update`'s `TabVisibilityChanged Hidden` decides "pause only during
    the assault". That's app-loop policy rather than a game rule, but it's
    where bug 2.1 lives.
  - `Main.battleEntities` decides bolts aren't drawn after the end:
    presentation.
  - `Render.Units` shades by `hp / maxHp` and `Render.Shots` positions bolts
    by `ticksLeft / shotLifetimeTicks`: presentation derived from game data,
    fine.
  - `Main.laneClick` uses `Level.laneAt`, which is in `Game.Level`. Good.
- `Render.Board` keeps a `Level` inside `Meshes` purely so a test can read it
  back (`builtFor`). It's harmless but it is a test hook in render code
  (see 2.2).

## 5. Game-loop safety

- **Frame deltas clamped:** yes. `Game.Clock.accumulate` clamps each delta to
  0–250 ms and the carried time to 0–one tick; NaN and negatives count as 0.
  Fuzz-tested with `Fuzz.float` (includes NaN and ±Infinity) for both
  inputs.
- **Ticks per frame capped:** yes, 5 (`Clock.maxTicksPerFrame`). Tested by
  `ClockTest` and by `MainTest` "a 10-second frame runs only the capped
  number of ticks" through `Main.update`. As the previous review noted, the
  5-tick cap (83 ms) makes the 250 ms clamp a second guard only; STATE says
  so.
- **Pause on hidden tab:** yes, during the assault
  (`Main.update`, `TabVisibilityChanged Hidden`), and the animation-frame
  subscription is dropped while paused (`Main.wantsAnimationFrames`).
  Tested: `MainTest` "while the tab is hidden, frames don't advance the
  game", the `wantsAnimationFrames` group, and `MainProgramTest` "hiding the
  tab during the assault pauses it and offers Resume". **Not tested:** the
  restart-while-paused path (2.1).
- **Subscription wiring:** `Main.subscriptions` is still not exported and so
  not tested; only the pure `wantsAnimationFrames` decision is. The previous
  review suggested exporting it and asserting on it; CLAUDE.md documents why
  elm-program-test can't simulate `Browser.Events`, so this stays a
  "verified by playing" item. Acceptable, but say so in STATE.
- `FrameReadout.record` clamps samples (0.01 ms – 60 s) and ignores 0,
  negative, NaN and infinite values. Two regression tests pin the fuzzer's
  finds. Good.

## 6. Draw count

- **Static geometry merged:** yes. `Render.Board.meshes` builds four
  `Mesh.facets` meshes (ground, grass, lane, spawn) regardless of board size.
- **Meshes built outside `view`:** yes. Board meshes are built once in
  `Main.newGameOn` and stored in `Model.board`. `RestartGame` reuses them.
  `Render.Structures`, `Render.Units` and `Render.Shots` use elm-3d-scene's
  shared primitive meshes (`Scene3d.block`, `cylinder`, `sphere`), which
  aren't rebuilt per frame.
- **Structures are not merged:** each archer tower is 3 entities (block, two
  cylinders) and the keep 2, so today's level is 20 draw calls, growing with
  tower count. Fine at 6 towers; will matter for larger levels.
- **Bolt cap:** yes, `Game.maxShots = 32`, enforced in `Game.addShot` and in
  the fixture, and tested (`CombatTest` "live bolts are capped: a new bolt replaces the oldest when the cap is reached"). There
  are no other effects yet.
- **Unit cap: there isn't one, and the implicit bound is now level data.**
  Units on the field are bounded only by `Level.budget level //` the cheapest
  unit's cost. Before this phase the budget was a constant (200, so 20
  units). Now `Level.fromDefinition` accepts any budget (`NegativeBudget` is
  the only budget rule), so a level with budget 10,000 permits 1,000
  footmen, five times the 200 units measured in `tools/browser/stress.sh`.
  Each unit is one draw call, and the simulation per tick is
  O(towers × units) with a polyline rebuild per distance (7.3). Either cap
  units on the field in `Game` (and let waiting orders wait), or bound the
  budget in `fromDefinition`. The invariant test "the budget bounds the
  army" only checks today's level.

## 7. Other findings

### 7.1 Picking tests don't check the board is on screen

`tests/Render/PickingTest.elm`, `pickingOn`: the round-trip tests project a
ground point to the screen with `Point3d.Projection.toScreenSpace` and cast
it back with `Picking.tileAt`. Projection and ray-casting are inverses
whether or not the projected point lands inside the 960 x 600 canvas, so
these tests pass even if part of the board is off screen. None of them
checks that the projected corners of the board (or the tops of the keep and
towers) fall within `0..960` and `0..600`. So the claim in DECISIONS that
"the camera frames whatever board it is given" rests on the one 25 x 15
check by eye. `Render.Camera.camera` scales by
`max (columns / 15) (rows / 9)`, which is untested for very wide or very
tall boards (e.g. 30 x 3, 5 x 20). Add: for each tested size, every board
corner projects inside the viewport.

The center test also relies on odd board sizes (documented in the helper's
doc comment); an even size would put the aim point on a tile corner.

### 7.2 `Level.level` bypasses its own validator

See 1.4 and 2.3. A test covers it; the risk is only that a future second
hard-coded level written the same way forgets the test. A
`ParArmyTest`-style "every built-in level passes `fromDefinition`" test over a
list of all levels would scale.

### 7.3 Repeated geometry in the hot path (deferred, measured)

`Game.Level.pointOnLane` and `laneLength` rebuild the lane polyline on every
call. Per tick, `moveUnit` and `unitsReachKeep` call `laneLength` per unit,
and `nearestTarget` calls `unitPosition` twice per unit per tower (filter
and sort). Roadmap item 6 deferred this after measuring 60 fps at 200 units.
That was the right call, but see section 6: the bound on units is now level
data, so the measurement no longer covers every valid level.

### 7.4 Quadratic list building (carried over)

`Game.deploy` (`orders ++ [ order ]`, `battle.waiting ++ [ order ]`),
`Game.spawnWaiting` (`new ++ [...]`, `held ++ [...]`, and
`battle.units ++ new` re-evaluated per order), `Game.fireTowers`
(`handled ++ [...]`) and `Level.duplicates` are all O(n²). Harmless at
today's sizes.

### 7.5 Docs

- `README.md` "Layout" doesn't mention `docs/ROADMAP.md` or
  `tests/Support/`.
- `docs/DECISIONS.md`, check-change table: the `tools/check.sh` row should
  name commit `c6419f8`.
- The DECISIONS entry "Levels are opaque and checked when made" says "Tests
  change levels only through `withBudget` and `keepTowers`". True, but tests
  also build raw `Definition`s for `fromDefinition`; worth one more clause.

### 7.6 Good practices worth keeping

- The level-validator fuzz test compares `fromDefinition` with an
  independently written rule set and uses `Test.expectDistribution` to
  require at least 15% accepted and 15% rejected, so it can't pass
  vacuously.
- Tests reach won and lost games only by running a real tick.
- The par-army tests turn balance into a check, with the reasoning in the
  module doc.
- `tools/check.sh` keeps the balance report and browser scripts from rotting.
- Fuzzer-found edge cases were pinned as named regression tests.

## Action items (priority order)

1. Fix restart-while-paused (2.1): reset the clock on `RestartGame` (or
   make "paused" exist only alongside an assault), with a `MainTest` case.
   Update STATE and OPEN-QUESTIONS.
2. Add an on-screen check to `PickingTest` for every tested board size, and
   add a wide and a tall size (7.1).
3. Bound the army (6): a unit cap in `Game`, or a budget ceiling in
   `fromDefinition`, plus a test on a non-default level.
4. Tighten the fixture (2.3): clamp bolt `ticksLeft`, cap the budget at the
   level's, or soften the doc claim; consider moving it to `Game.Fixture`.
   Ask the owner about `reportUnusedProductionExports`.
5. Make the board/level pairing structural (2.2), or at least make the
   `newGameOn` test use a level with a different size or lanes.
6. Close validator gaps (2.5): at least one leg per lane, non-blank lane
   names; decide whether the keep must be on the east edge.
7. STATE.md fixes from section 1; small doc fixes from 7.5.
8. Carried over, low priority: lane identity (2.4), lane-path precompute
   (7.3), quadratic lists (7.4), `Fuzz.float` in the paused-clock fuzz.

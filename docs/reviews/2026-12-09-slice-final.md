# Review: vertical slice (Steps 3–6), 2026-12-09

Scope: the four commits after the Step 2 review (`98d5a57`):

- `0f9f7a6` Step 3: budget, two unit types, deploying to lanes, units walk their lanes
- `da27b26` Step 4: towers shoot the nearest unit in range for seeded random damage
- `5842a22` Step 5: keep HP, victory and defeat
- `bf1dd78` Step 6: HUD with restart and a toggleable frame-time readout

I read every file in `src/`, `tests/`, `review/`, `docs/`, plus `README.md`,
`package.json`, `elm.json`, `index.html`, `main.js` and `public/style.css`. I
read `git diff 98d5a57..HEAD` and each commit on its own (`git show`), because
some tests were added in one commit and changed in a later one inside this
range. I did not trust the docs. I also read the parts of `elm-3d-scene` 1.1.0
and `elm/browser` 1.0.2 (in `~/.elm`) that this review relies on. No project
code was changed.

Checks run during this review:

| Check | Result |
| --- | --- |
| `elm make src/Main.elm --optimize --output=/dev/null` | Compiles. |
| `elm-test` | 119 tests pass (100 fuzz runs, random seed). |
| `elm-review` | No errors. `review/suppressed/` is empty. |
| `elm-format --validate src tests review/src review/tests` | Clean. |
| `cd review && elm-test` (rule tests) | 6 tests pass. |
| `vite build` (output sent to a temp directory outside the repo) | Builds. 215 KB JS, 45.7 KB gzipped. No warnings. |
| Fuzzer coverage probe (a throwaway copy of the tests outside the repo, see 3.2) | Over 1000 runs, the action fuzzer reached `Victory` **0** times and `Defeat` 9 times. |

**Summary.** The slice is in good shape. The simulation is pure and
deterministic, the phases are a real custom type, the clock is a two-case
type with clamping and a tick cap, bolts are capped, and the new tests are
substantial (from 29 tests to 119). The main problems:

1. **The "once over, stays over" invariant is nearly vacuous.** The fuzzer
   that drives it almost never ends a game. It never reached a victory in 1000
   runs (section 3.2).
2. **The subscription wiring is untested.** `Main` still does not expose
   `subscriptions`. No test checks that animation frames stop while paused,
   or that the browser's visibility event reaches `update`. The previous
   review asked for this before the loop landed (section 5).
3. **There are two sources of truth for the level.** `Game` stores its own
   `level`, but `Main` and `Render.*` read the global `Level.level`. They
   agree today only because `Main` always passes `Level.level` (section 4).
4. **The types allow impossible end states.** `Phase(..)` and the `Battle`
   record are fully exposed. Any module can build `Over Victory` with keep HP
   left, or `Assault` with keep HP 0 (section 2).
5. **`STATE.md` is accurate in substance.** It has a few stale or
   contradictory sentences (section 1).

---

## 1. STATE.md vs reality

I compared `docs/STATE.md` line by line with `src/Main.elm`, `src/Game.elm`,
`src/Game/Clock.elm`, `src/FrameReadout.elm`, `src/Game/Unit.elm` and
`src/Game/Level.elm`.

**What matches:** The `Model` record, field for field. The initial state:
seed 2026, `Clock.start = Running 0`, `Footman`, `Nothing`,
`FrameReadout.hidden`. All nine `Msg` constructors and what `update` does
with each. The subscriptions, and the fact that no commands are ever
produced. The `Game`, `Phase`, `Outcome`, `Order`, `Battle`, `Tower`, `Shot`
and `Unit` shapes. All constants: budget 200, spacing 0.75 m, range 2.5 m,
cooldown 40, damage 8–12, bolt life 8, cap 32, keep HP 120, unit stats. The
order of the six steps in a tick (`Game.step`, lines 264–280). The defeat
and victory rules. The clock's clamping, its cap and its leftover rule.

**Mismatches and omissions:**

| # | STATE.md says | Code | Kind |
| --- | --- | --- | --- |
| 1 | "`Phase` is a two-case union:" followed by three cases; later "a TS union with three cases" | `Game.Phase` has three constructors: `Planning`, `Assault`, `Over` | **Contradiction.** Stale text from Step 3, before `Over` was added. |
| 2 | `Unit.progress` "only ever grows, and stops at the lane's end next to the keep" | `Game.unitsReachKeep` runs right after `moveUnits` in the same tick. A unit that reaches the end is removed at once. It never "stops" anywhere you can see. | **Stale** (Step 3 behaviour; Step 5 changed it). The clamp in `moveUnit` still exists but has no observable effect. |
| 3 | "In `Planning` … `Game.step` does nothing" | `step` is not exported from `Game`. Only `steps` is. | Imprecise. The same applies to the module doc comment in `Game.elm` line 27–28 ("advanced … by `step`"). |
| 4 | `ToggleFrameTimeReadout`: "the F key is pressed (either case)" | `Main.keyDecoder` reads only `key`. It ignores modifier keys and `repeat`, so **Ctrl+F / Cmd+F (browser Find) also toggles the readout**, and holding F toggles it on every auto-repeat. | Omission (and a small bug, see 7.4). |
| 5 | Board click: "a click on a lane tile becomes `DeployToLane lane`" | True, but the lane is looked up with `Level.laneAt`. That function reads the global `Level.level`, not `model.game.level`. The deploy buttons also list `Level.level.lanes`. | Omission. It hides the two-sources-of-truth problem (section 4). |
| 6 | `DeployToLane`: "pays and orders the unit, if affordable and the game isn't over" | `Game.deploy` also refuses a lane that is not in `game.level.lanes` (`List.member`, compared by structure). | Minor omission. |
| 7 | `RestartGame`: "The clock, selection and readout are kept" | Also `hoveredTile`. And if the clock is `Paused`, the new game starts paused. | Minor omission. |
| 8 | `Over`: "`battle` is frozen … so the board can still show it" | `Main.battleEntities` shows the units for `Over`, but not the shots. Any bolt in flight on the last tick disappears. | Minor omission. |
| 9 | (not mentioned) | The HUD's keep HP during `Planning` comes from `game.level.keepHp`, computed in `Main.keepHp`. | Omission. This is game knowledge living in `Main` (section 4). |
| 10 | (not mentioned) | Animation frames keep running in `Planning` and `Over`, where nothing moves. The whole scene is redrawn at the display's refresh rate while idle. | Omission (see 6). |

`docs/OPEN-QUESTIONS.md` matches the code. The cooldown (40 ticks = 0.67 s),
the damage range and the unit table are all correct.

## 2. Modeling

**Good:**

- `Game.Phase = Planning (List Order) | Assault Battle | Over Outcome Battle`.
  Units exist only in `Assault`/`Over`, and only `Over` carries an outcome.
  "Won but still running" and "units walking during planning" cannot be
  written.
- `Game.Clock.Clock = Running Float | Paused`. The paused state has no
  accumulator, so stale time cannot survive a pause.
- `FrameReadout = ReadoutHidden | ReadoutShown (List Float)`. A hidden
  readout cannot hold samples.
- `Main.Model` has no booleans and only one `Maybe` (`hoveredTile`), which
  is a genuine "maybe".
- `Game.Level` now uses `start` plus `( Heading, Int )` legs, and the keep is
  `{ southWest, northEast }`. This fixes the previous review's "diagonal leg"
  and "non-rectangular keep" findings.

**Problems:**

1. **Impossible end states can be represented, and `Game` exposes every
   constructor.** `Game` exports `Phase(..)`, `Outcome(..)` and the record
   aliases `Battle`, `Unit`, `Tower` and `Shot`. In TypeScript terms, the
   whole state is a public object literal type with no constructor
   functions. These states type-check but should not exist:
   - `Over Victory battle` with `battle.keepHp > 0`.
   - `Assault battle` with `battle.keepHp == 0`. `decidePhase` turns this
     into `Over` at the end of the tick, but nothing stops it being built.
   - `Over Defeat battle` with units still on the field or orders waiting.
   - `Unit.hp` of 0 or below, or above `maxHp`. `Tower.cooldown` below 0.
     Duplicate `Unit.id`s, or `nextUnitId` lower than an existing id. The
     targeting tie-break ("lowest id") assumes ids are unique.
   - `budget` below 0.

   The tests build these states on purpose, for example
   `MainProgramTest.endedIn`, `OutcomeTest.battle` and
   `CombatTest.duelWithSeed`. That is the reason everything is exposed. A
   cleaner split: keep `Phase` opaque to `Main` and give it read-only
   accessors (`Game.outcome : Game -> Maybe Outcome`, `Game.keepHp`,
   `Game.units`, `Game.shots`). Give the tests a separate
   `Game.Internal`/test-fixture module if they need to build raw states. At
   minimum, `Over` could carry the outcome evidence. For example, `Victory`
   implies keep HP 0, so `Over Victory` does not need a stored `keepHp`.
2. **The game stores `level`, but the rest of the app ignores it.** See
   section 4. The `Game.level` field and the global `Level.level` are two
   sources of truth for one fact.
3. **Lanes have no identity except their whole record.** `Order.lane` and
   `Unit.lane` hold a full `Lane` record. `deploy` checks
   `List.member lane game.level.lanes`, and `isLaneClear` compares
   `unit.lane /= lane`. Both use structural equality, like a deep-equal in
   TS. Two lanes with the same name, start and legs would be the same lane.
   Every unit also carries a copy of its lane's legs. It works today. A
   `LaneId` custom type, with the level as the lookup table, is the usual fix
   and would make "lane not in this level" impossible instead of checked at
   run time.
4. **`Game.Unit.Stats.name` is a display string inside the simulation.**
   It is used only by `Main.unitButton`. This is harmless, but labels
   belong in `Main` or `Render`.
5. **The number of units has no explicit cap.** It is bounded only because
   the budget never grows: 200 / 10 = at most 20 units, plus as many waiting
   orders. Nothing states or tests that bound. If income or refunds are
   added, `units` and `waiting` become unbounded. Bolts, by contrast, have
   `maxShots` (see 6).

## 3. Weakened checks (`98d5a57..HEAD`)

`review/` (config, rule, rule tests), `package.json` and the check scripts
are **unchanged** in this range. No `elm-review` ignores or suppressions were
added, no fuzz `runs` count or seed was pinned, and `Test.skip`/`Test.todo`
appear nowhere.

Every change to tests and fuzzers, per commit:

| Commit | File | Change | Flag |
| --- | --- | --- | --- |
| `0f9f7a6` | `tests/MainProgramTest.elm` | The opening test also expects "Budget: 200". The three mouse tests moved into a `mouseOverBoard` group **unchanged**. Added HUD flows, a board click that deploys, and pause/resume. | Tightening. |
| `0f9f7a6` | `tests/GameTest.elm`, `tests/Game/ClockTest.elm`, `tests/Game/LaneGeometryTest.elm`, `tests/MainTest.elm` | Added. Includes fuzz invariants over random action sequences, and a clock fuzz over any `Float` (NaN and infinities included). | New. Coverage gaps in 3.2 and 3.3. |
| `da27b26` | `tests/GameTest.elm` | "a new game starts in planning…" went from comparing the **whole** game record to checking only `.budget` and `.phase`. | **Narrowed (minor).** The new `level` and `seed` fields are no longer compared. They are inputs to `init`, so the risk is small, but `Expect.equal (Game.init Level.level seed)`-style equality was available (`Random.Seed` supports `==`, and the restart test uses it). |
| `da27b26` | `tests/GameTest.elm` | Walking and spawning tests now use `quietGame`, a copy of the level **with no towers**. | **Narrowed, with a stated reason** (towers would kill units mid-test). The invariants still run on the real level. Acceptable, but no example-based test now checks walking or spawning with towers present. |
| `da27b26` | `tests/GameTest.elm` | The determinism fuzz now also fuzzes the seed (`fuzz2 Fuzz.int`). Added a bolt-cap invariant. | Tightening. |
| `da27b26` | `tests/Game/CombatTest.elm` | Added, 10 tests. | New. Fine. The commit says it was mutation-checked. |
| `5842a22` | `tests/GameTest.elm` | "a unit stops at the end of its lane, next to the keep" (asserted `progress == laneLength`) became "a unit that reaches the end of its lane leaves the field" (asserts `units == []` after 5000 ticks). | **Replaced because the design changed** (units now leave). That is legitimate. Note that the new assertion is weak by itself: `units == []` after 5000 ticks would also pass if units died or vanished for any other reason. `OutcomeTest` covers the "hits the keep" part properly. |
| `5842a22` | `tests/Game/CombatTest.elm` | `mapBattle`'s fallback changed from `Planning _ -> game` to `_ -> game`, so it now silently does nothing on `Over` as well. | **Loosened helper (minor).** If a setup ever produced an `Over` game, `mapBattle` would skip the change without failing. Today the only caller (the bolt-cap test) starts from `Assault`, and the length assertion would catch a skipped setup. |
| `5842a22` | `tests/Game/OutcomeTest.elm` | Added, 10 tests. Two invariants were added to `GameTest`: keep HP ≥ 0, and "once over, stays over". | New. The second one is weak, see 3.2. |
| `5842a22`, `bf1dd78` | `tests/MainProgramTest.elm` | Added victory/defeat HUD tests (using an injected `Over` state), restart tests and readout-toggle tests. | Tightening. |
| `bf1dd78` | `tests/FrameReadoutTest.elm`, `tests/MainTest.elm`, `tests/GameTest.elm` | Added readout tests, key decoding tests and a restart test. | New. Fine. |
| `0f9f7a6` | `elm.json` | `elm/random` moved from indirect to direct dependencies. | Expected result of `elm install elm/random`. No effect on checks. |

Nothing was removed outright. The narrowings above are small and mostly
explained in the commit messages. The real gap is not a weakened test but a
fuzzer that never reaches the states its invariants are about.

### 3.1 How the tests drive state

Many tests build states by hand, for example
`{ game | phase = Over Victory { … } }` in `MainProgramTest.endedIn`. This
is quick, but these tests prove only that the HUD renders a state. They do not
prove the simulation can reach it. With a hand-built state, the "Keep HP: 0"
shown on victory comes from the test's own literal `keepHp = 0`. No
program-level test plays a game to victory or defeat through `update`.

### 3.2 The action fuzzer almost never ends a game

`GameTest.actionsFuzzer` makes up to 40 actions: random deploys, `Start`, and
`Tick 0..300`. To measure what it reaches, I copied the project to a temp
directory outside the repo and added a `Test.reportDistribution` probe with
1000 runs. The repo is untouched. Result:

| Label | Share of runs |
| --- | --- |
| at least one bolt fired | 65% |
| reached `Over Defeat` | 0.9% |
| reached `Over Victory` | **0%** |

So with the default 100 runs, **"once the game is over it stays over"** sees
an ended game in about one run in a hundred, and never sees a victory. The
same is true of "keep HP never goes negative": keep HP only drops when units
reach the keep, which the fuzzer rarely achieves. These invariants pass
mostly because their precondition is never met.

Fixes, any of these:

- Add a fuzzer biased towards playable games, for example "deploy N rams to
  one lane, start, tick a lot" with random N and seed. OPEN-QUESTIONS says
  that strategy wins. Also fuzz from hand-built near-end states.
- Use `Test.fuzzWith { runs = …, distribution = Test.expectDistribution [ ( Test.Distribution.atLeast 10, "reaches Over", … ) ] }`
  so the suite *fails* if the fuzzer stops reaching end states. elm-test 2.x
  supports this.

### 3.3 Other test gaps

- **`ClockTest`'s fuzz never feeds a bad carried value.** The doc comment
  on `Clock.accumulate` promises its guarantees "for any inputs (including
  NaN and infinities)". The first argument is only fuzzed over
  `floatRange 0 (tickMs * 0.999)`. The code does sanitize it, but the claim
  is untested. Use `Fuzz.float` for both arguments.
- **"a paused clock runs no ticks" uses `Fuzz.niceFloat`**, which excludes
  NaN and infinities, unlike the other clock fuzzes. The `Paused` branch
  ignores the delta, so the effect is nil. Still, it should use the same
  fuzzer as the others.
- **No test checks units' movement towards the keep in world space.** For
  example, nothing checks that a unit's x grows towards the keep over time.
  `LaneGeometryTest` covers `pointOnLane` on the North lane only. Check its
  fuzz over the South lane too.

## 4. Simulation/rendering split

- **No `Game.*` module imports `Scene3d`, `WebGL`, `Browser` or `Html`.**
  I checked every import in `src/Game.elm` and `src/Game/*.elm`. `Game`
  imports `Duration`, `Game.*`, `Length`, `Point2d`, `Quantity` and `Random`.
  `Game.Clock` imports nothing. `NoRenderingInGame` passes. `FrameReadout` is
  a top-level module, not under `Game`, and is also pure.
- **The rule's gaps from the previous review remain.** It checks direct
  imports only, and its block list misses `Svg`, `VirtualDom`, `Camera3d` and
  `Math.*`. Changing it needs owner approval, and it was not changed.

**Game rules or game knowledge in `Main` and `Render.*`:**

1. **`Main` and `Render.*` read the global level, not the game's level.**
   The level is used in four places:
   - `Main.deployButton` (via `viewHud`, line 189): `Level.level.lanes`
   - `Main.laneClick` (line 318): `Level.laneAt`, which reads `level.lanes`
     in `Game.Level` (line 124)
   - `Render.Structures.entity`/`keep`: `Level.level.towers`,
     `Level.level.keep`
   - `Render.Board.laneTiles`/`spawnTiles`: `Level.level.lanes`

   Meanwhile `Game.deploy` checks lanes against `game.level.lanes`, and
   towers fire from `game.level.towers`. If `Main` ever starts a `Game` on a
   different level (the reason `Game.level` exists, per STATE.md), the board
   would draw one level and simulate another. Clicks would produce lanes that
   `deploy` silently rejects. Fix: make `Level.laneAt` take a `Level`, have
   `Main` pass `model.game.level`, and have the `Render.*` functions take the
   level as an argument. Build the static meshes from it once, for example
   when the level is chosen and stored in the model, not in `view`.
2. **`Main.keepHp`** (lines 256–266) decides that the keep's HP before the
   assault is `game.level.keepHp`. This is a small rule, but it belongs in
   `Game` as `Game.keepHp : Game -> Int`. Otherwise a second caller (a
   render effect, for example) will re-derive it.
3. **`Main.viewBattleCounts`** and the `case model.game.phase` in
   `viewHud`/`battleEntities` reach into `Battle` directly. This is not a
   rule, but it is the reason `Battle` must be exposed (section 2.1).
4. **`Render.Units`** (unit health shading) and **`Render.Shots`** (bolt
   flight arc and position from `ticksLeft`) are presentation only. This is
   fine.
5. **`Main.laneClick`** turns a tile into a lane with the game's own
   function, `Level.laneAt`. That is the right direction, apart from the
   global-level issue above.

## 5. Game-loop safety

| Requirement | Status | Where | Tested? |
| --- | --- | --- | --- |
| Frame deltas clamped | **Yes.** 0–250 ms; NaN and negative values become 0, +∞ becomes 250. | `Game.Clock.sanitize`, `accumulate` | Yes. `ClockTest` fuzzes the delta over all floats (`Fuzz.float` includes NaN and ±∞). The carried value is not fuzzed (3.3). |
| Ticks per frame capped | **Yes.** At most 5 per frame. Excess time is dropped, and the leftover is always < 1 tick. | `Clock.accumulate` | Yes, in `ClockTest` (10 s frame, fuzz) and end to end in `MainTest` ("a 10-second frame runs only the capped number of ticks", which compares with `Game.steps 5`). |
| Pauses when the tab is hidden | **Yes.** `TabVisibilityChanged Hidden` sets `Clock.Paused`. While paused, `subscriptions` drops `onAnimationFrameDelta` and `advance` returns 0 ticks. Resuming is manual. | `Main.update`, `Main.subscriptions` | **Partly.** `MainTest` and `MainProgramTest` call `update (TabVisibilityChanged Hidden)` directly. **No test covers `subscriptions`.** It is not exported from `Main` (`module Main exposing (Model, Msg(..), init, keyDecoder, main, update, view)`), and `MainProgramTest` builds the program without subscriptions. If someone deleted the `onVisibilityChange` line, or inverted the `isPaused` check, every test would still pass. |

Notes:

- **The 250 ms clamp is effectively dead code.** 5 ticks is 83.3 ms, so any
  delta above about 83 ms is already cut by the tick cap. The clamp changes
  nothing that matters, but it suggests to readers that up to 250 ms is
  caught up. The real behaviour is that below about 12 fps the game runs in
  slow motion. That is a sensible choice; document it as the actual rule.
- **Resuming does not produce a huge delta.** In `elm/browser` 1.0.2,
  `Browser.AnimationManager.onEffects` resets `oldTime` to `now` when the
  animation subscription is re-added. So the first `FrameElapsed` after
  `ResumeGame` is one normal frame, and `Clock.resume` resetting the carried
  time to 0 is consistent with that.
- **What to add:** expose `subscriptions` from `Main`. Then, in
  `MainProgramTest`, use `ProgramTest.withSimulatedSubscriptions` (it needs
  a `SimulatedEffect` mapping for `onAnimationFrameDelta` and
  `onVisibilityChange`), or at least test `Main.subscriptions` on a paused
  vs running model. Asserting on `Sub` values directly is not possible in
  Elm, so the simulated-subscriptions route is the real fix. The previous
  review asked for this before the loop landed (its action item 7).

## 6. Draw count

- **Static geometry:** the board is still merged into 4 `Mesh.facets`
  meshes, built once as top-level constants (`Render.Board`). This is
  unchanged and good.
- **Structures are still not merged.** `Render.Structures.entity` is a
  top-level constant, so nothing is rebuilt per frame. But it is 2 keep
  blocks plus 3 primitives × 6 towers = **20 draw calls** for geometry that
  never moves. This was flagged in the previous review and not addressed.
- **Meshes are not built in `view`.** `Render.Units` (`Scene3d.block`) and
  `Render.Shots` (`Scene3d.sphere`) create entities per frame. I checked
  `elm-3d-scene` 1.1.0 `Scene3d/Entity.elm`: `block` and `sphere` both draw
  the shared `Primitives.block` / `Primitives.sphere` mesh with a transform
  (lines 1355–1361 and 1215–1221). So no geometry is uploaded per frame. Each
  unit and each bolt is still one draw call.
- **Caps:** bolts are capped at `Game.maxShots = 32` in the simulation
  (`Game.addShot`). They are tested by example (`CombatTest`, "live bolts
  are capped") and by fuzz (`GameTest`, "live tower bolts never exceed the
  cap"). Units have **no explicit cap**. The budget limits them to 20 (see
  2.5). Nothing else counts as an effect.
- **Worst case today:** 4 (board) + 20 (structures) + 1 (hover) + 20 (units)
  + 32 (bolts) = **77 draw calls**. That is fine. The commit message reports
  a 200-unit stress test at 60 fps on an M4 GPU, but the stress settings
  were not committed, so it cannot be repeated.
- **Idle redraws:** `Main.subscriptions` keeps `onAnimationFrameDelta`
  subscribed in `Planning` and `Over`, where `Game.steps` does nothing.
  Every frame still produces a new model (the clock's carried time changes),
  so Elm calls `view` and `elm-3d-scene` redraws the whole WebGL scene at
  the display's refresh rate, even on a finished game. Subscribe to frames
  only during `Assault`, or make the clock idle outside `Assault`.

## 7. Other findings

1. **Repeated geometry in the hot path.** `Game.Level.pointOnLane` and
   `laneLength` rebuild the lane's `Polyline2d` from its legs on every call.
   Per tick, `Game.nearestTarget` calls `unitPosition` twice per unit per
   tower (once in the `List.filter`, again in `List.sortBy`). `moveUnit` and
   `unitsReachKeep` each call `laneLength` per unit. With 6 towers, 20 units
   and up to 5 ticks per frame, that is about 1,500 polyline builds per
   frame. It is cheap at this size and the stress test passed, but a
   precomputed path per lane (computed once per level) would remove it. Also,
   `Game.unitPosition` could be computed once per unit per tick, before the
   towers fire.
2. **There is no render interpolation.** The simulation runs at a fixed
   60 Hz, and `view` draws the last tick's positions. The accumulator's
   leftover is not used. On a 120 Hz or 144 Hz display, units move on
   every other frame (or irregularly), which shows as judder. On a 60 Hz
   display, timing jitter can occasionally give 0 or 2 ticks in one frame.
   The usual fix is to render at `previous + (current − previous) × (leftover / tickMs)`.
   This is not urgent for a slice. Note it in OPEN-QUESTIONS.
3. **`README.md` "Layout" is stale again.** It says
   "`Game.*` is the pure simulation (board, level, and later units and
   towers)". Units, towers, combat, the clock and `FrameReadout` all exist now.
   The README was not touched in this range.
4. **The keyboard shortcut is too eager** (`Main.keyDecoder`). It fires
   on Ctrl+F / Cmd+F, which the browser uses for Find, and on every
   auto-repeat while F is held. Decode `ctrlKey`, `metaKey`, `altKey` and
   `repeat`, and reject the event when any is true. Add those cases to the
   `MainTest` key-decoding test.
5. **Hiding the tab during `Planning` forces a Resume click** even though
   nothing was running. The status line then reads "Paused (the tab was
   hidden).". This is a small UX issue. Consider pausing only during
   `Assault`.
6. **`FrameReadout` formatting edge cases** (`FrameReadout.summary`,
   `oneDecimal`). An average of 0 gives `1000 / 0` = `Infinity` fps. A NaN
   delta (the readout records the raw, unclamped delta) prints "NaN".
   `oneDecimal` prints −0.5 as "0.5", because `//` truncates towards zero
   and `modBy` is always positive. Real deltas are positive, so these are
   cosmetic, but `record` could store `max 0` of the delta.
7. **`Msg(..)` is now exported from `Main`.** The previous review praised
   the opaque `Msg`. Step 3 opened it so tests can call `update` directly.
   That is a reasonable trade for an application's `Main`, but it is also
   what allows `MainProgramTest` to inject state through `startWith`
   instead of driving the UI (3.1).
8. **Seed handling is careful.** `Random.step` is threaded through
   `fireTowers` and stored back into `game.seed`. `restart` reuses the
   current seed, and determinism is fuzz-tested with fuzzed seeds. The only
   source of randomness is the fixed `2026` in `Main.init`, which is
   documented in OPEN-QUESTIONS.
9. **Quadratic list building.** `waiting ++ [ order ]` and
   `new ++ [ newUnit … ]` in `spawnWaiting`, `towers ++ [ … ]` in
   `fireTowers`, and `orders ++ [ order ]` in `deploy` are all O(n²). With
   n ≤ 20 this is irrelevant. Mention it only if counts grow.
10. **Good practices worth keeping:** a pure, deterministic simulation with
    fixed ticks. Phases and the clock modelled as custom types, not
    booleans. The bolt cap enforced in `Game` and tested. Commit messages
    that list every test changed and why, and that record mutation checks.
    Every top-level value has a type annotation. The HUD uses real
    `<button>` elements with `aria-pressed`.

## Action items (priority order)

1. Make the fuzz invariants meet their preconditions. Add a fuzzer or
   fixtures that reach `Over Victory` and `Over Defeat` often, and use
   `Test.expectDistribution` so coverage cannot silently drop (3.2).
2. Expose `Main.subscriptions` and test it with
   `ProgramTest.withSimulatedSubscriptions`. Cover "hidden → no frames",
   "resume → frames again" and "a 10 s frame through the real subscription"
   (5).
3. Make `Game.level` the only source of the level. `Level.laneAt` should take
   a `Level`, and `Main` and `Render.*` should read `model.game.level` (4.1).
   Move `Main.keepHp` into `Game` (4.2).
4. Narrow `Game`'s exposed surface. Make `Phase` opaque to `Main` and add
   accessors, so impossible end states cannot be built outside `Game`. Move
   raw-state builders into a test-only module (2.1).
5. Fix `STATE.md`: "two-case union", "stops at the lane's end", the
   reference to the unexported `Game.step`, the key-modifier behaviour, the
   global-level lookup, and the idle redraws (1). Fix the `README.md` Layout
   section (7.3).
6. Reject modifier keys and auto-repeat in `keyDecoder` (7.4). Stop
   animation frames outside `Assault` (6).
7. Lower-priority: precompute lane paths (7.1), add an explicit unit cap or
   a test of the budget bound (2.5), merge the static structures into one
   mesh per material (6), plan render interpolation (7.2), and fuzz the
   clock's carried value over all floats (3.3).

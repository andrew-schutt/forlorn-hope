# Review: Phase 3 siege, 2026-12-10

Scope: the five commits after `6278998` on branch `phase-3-siege`
(`8783fdf` tower HP, `a9684f5` gates, `3c96d3e` level 5 The Gatehouse,
`9320f6e` stress-check note, `c8bc5d3` gate progress fuzz). I read the code
first and the docs second, and compared them.

How this was verified:

- `npm run check` on `c8bc5d3`, clean tree: exit 0. elm-test 332 passed,
  0 failed; elm-review "no errors"; elm-format clean; review-rule tests 8
  passed; `vite build` ok; `tools/check.sh` "tools: ok".
- `git diff 6278998..HEAD` read in full for `src/`, `tests/`, `tools/`,
  `review/` and the docs. `review/` (config, rule, rule tests,
  `review/suppressed/`), `elm.json`, `review/elm.json`, `package.json` and
  `tools/check.sh` are unchanged.
- To check the Gatehouse claims I copied `src/`, `elm.json` and
  `tests/Support/` into a scratch folder outside the repo and ran a
  throw-away elm-test file there that plays armies with
  `Support.Siege.playOut` and prints the result. The repo was not touched.
  The same scratch copy timed 200 units held at a gate (section 6).
- I did not play the game in a browser, did not re-run
  `tools/browser/stress.sh` or `tools/balance/run.sh`, and did not break
  code on purpose to see tests fail. Where I say a test "could pass for the
  wrong reason", that comes from reading it.

## Summary

The new mechanics are well built. Towers are `Standing { hp, cooldown } |
Destroyed` and units are `Walking | Attacking { gate, cooldown }`, so
"a destroyed tower with a cooldown" or "a walking unit with an attack
timer" can't be written. Gate rules are pure, sit in `Game`, and have unit
tests plus two fuzz tests. The level validator gained four gate rules, each
with a rejection test. No check was weakened in a way that matters today.

Main findings:

1. **The Gatehouse doesn't teach what its docs and briefing say** (7.1).
   The briefing shown to the player says "Footmen alone won't break it",
   and DECISIONS says the gate HP was chosen so "no number of footmen" is
   enough. In fact 20 footmen on the Gated lane break the 500 HP gate on
   every seed I tried (8 of 8). They lose only because too few of them
   are left to finish the keep (keep left at 30 to 50 of 120). The par-army
   test only checks the final result, so it can't tell the two apart.
2. **One test was loosened without saying so** (3.2): the stalled-Approach
   test in `ParArmyTest` used to check "some tower is cooling down"; it now
   checks "some tower isn't at full HP and ready", which a damaged tower
   would also satisfy once Phase 4 adds tower damage. The commit message
   says "what they check is the same".
3. **STATE.md is stale in one place and slightly off in three** (section 1).
4. **`Game.towers` and `Game.gates` behave differently while planning**
   (2.2): towers are an empty list, gates are the level's gates at full HP.
   That forces `Render.Structures` to merge two tower lists by tile.

## 1. STATE.md vs reality

The `Model`, `Screen`, `Session` and `Msg` listings match `src/Main.elm`
exactly (3 model fields, 2 screens, 4 session fields, 11 messages), and the
message table matches `updateModel` / `updateSession` row by row. `Game`,
`Phase`, `Battle`, `Gate`, `Tower`, `TowerCondition`, `Unit`, `UnitAction`,
`Setup`, `Definition` and the validator rules match the code. The numbers I
checked are right: tick 1/60 s, budgets 100 to 240, keep HP 50 / 120,
archer 100 HP, footman 2 and ram 30 gate damage every 60 ticks, readout
clamp 0.01 ms to 60 s, `Campaign.start` dropping duplicates.

Mismatches:

1. **Stale: "The keep and towers (`Render.Structures`) are drawn straight
   from the game's level each frame"** (the paragraph after the
   `FrameReadout` bullet). Since `8783fdf`/`a9684f5`,
   `Render.Structures.entity` takes the level **and** `Game.towers` and
   `Game.gates`: destroyed towers are drawn as rubble and gates are drawn
   from the game's standing gates, shorter as they lose HP
   (`Main.scene`). Gates aren't mentioned in that paragraph at all.
2. **Step 2 of the tick** says units at a gate "count down and hit it when
   ready ... once a second". True after the first hit, but the first hit
   lands on the same tick the unit arrives (it arrives with cooldown 0;
   `Game.attackGates`). `GateTest` "each hit takes the unit kind's gate
   damage off the gate" relies on that. Worth one clause.
3. **`TowerKind` bullet**: "`Tower.stats` gives its range, cooldown and
   damage range". It now also gives `maxHp`. Likewise the `UnitKind` bullet
   doesn't mention the new `gateDamage` and `attackCooldownTicks` (they are
   described later, in the step list, so this is minor).
4. **"Lane geometry"** in the `Game.Level` section lists `laneTiles`,
   `laneLength` and `pointOnLane`, but not `Level.gateStop`, which is
   exposed and used by `Game`. (It is described in the `UnitAction`
   paragraph, so this is a completeness point.)

DECISIONS.md and OPEN-QUESTIONS.md have the Gatehouse errors in 7.1, and
one more small one: OPEN-QUESTIONS says the Gated lane has "one" tower. Two
towers cover the Gated lane past the gate: (8, 2) and (10, 4). The second
also covers the Open lane, so the "five on Open, one on Gated" count only
works if each tower is counted once. The same "past only one" phrase is in
the doc comment on `Level.gatehouse`.

## 2. Modeling

### 2.1 New types (good)

- `TowerCondition = Standing { hp, cooldown } | Destroyed` (`src/Game.elm`).
  In TS: `{ kind: "standing", hp, cooldown } | { kind: "destroyed" }`.
  A destroyed tower has no HP to go negative and no cooldown to count down.
  `fireTowers` has to match `Destroyed` explicitly. Good.
- `UnitAction = Walking | Attacking { gate : Tile, cooldown : Int }`. The
  attack cooldown only exists while attacking. Good.
- Gates are removed from `Battle.gates` at 0 HP, so every gate in the list
  has 1..maxHp HP (fuzz-checked in `GateTest`).
- `Level.Problem` gained `GateOffLane`, `GateTooCloseToSpawn`,
  `GatesShareTile`, `GateHpBelowOne`. Each is tested by an example, and
  the definition fuzzer now varies gates.

### 2.2 `Game.towers` vs `Game.gates` while planning

`Game.towers` returns `[]` while planning ("None until the assault
starts"), but `Game.gates` returns the level's gates at full HP while
planning. As a result `Render.Structures.entity` takes three inputs (the
level, the game's towers and the game's gates). It draws the **level's**
tower list and asks `isRubble` whether the **game's** list has a
destroyed tower at the same tile. Two sources of truth are joined by tile.
They agree today, because `Game` only builds towers from the level. If
`Game.towers` returned the level's towers as `Standing` at full HP while
planning, as `gates` does, the renderer could draw `Game.towers` directly
and `isRubble` would become a simple `case`. Low priority, but it would
make the two readers consistent before Phase 4 adds tower damage.

### 2.3 States still representable that shouldn't be (inside `Game` only)

These are internal to the opaque `Game`, so only `Game`'s own code could
create them:

- A unit can be `Attacking { gate = t }` with a `progress` that isn't
  `Level.gateStop lane t`, or attacking a tile that isn't on its lane.
  `walk` only ever sets both together, and the "never past a gate" fuzz
  test would catch the most likely mistake. Noted, not a defect.
- `Gate.maxHp` is copied into every battle gate rather than looked up from
  the level. Harmless, and convenient for the HUD and the renderer.

### 2.4 `setTowerHp` can bring a destroyed tower back

`Game.setTowerHp` (tagged `@test-helper`) turns `Destroyed` back into
`Standing` when given HP above 0. The real rules have no way back from
`Destroyed`, and the doc says so. Since `@test-helper` doesn't stop game
code from calling it (CLAUDE.md), when Phase 4 adds real tower damage it
should go through a separate function that can't resurrect towers, not
through `setTowerHp`.

### 2.5 Records with several `Maybe`s or booleans

None in the new code.

## 3. Weakened checks (`6278998..HEAD`)

### 3.1 Configuration

No changes to `review/`, `elm.json`, `review/elm.json`, `package.json` or
`tools/check.sh`. `review/suppressed/` is still empty. No `Test.skip`,
`Test.only`, `Test.todo` or `Debug.` anywhere in `src/` or `tests/`.

`@test-helper` tags: one removed from `Game.towers` (correct: the renderer
now uses it), two added (`Game.setTowerHp`: only tests can damage towers
until Phase 4, which the owner chose; `Render.Structures.isRubble`: used by
`entity` in the same module and exposed for its test). Both are proper uses.

### 3.2 Tests and fuzzers changed

| Test | Change | Assessment |
| --- | --- | --- |
| `CombatTest` "towers start ready" | was `(tile, cooldown == 0)`; now `(tile, Standing { hp = maxHp, cooldown = 0 })` | Stronger (also checks HP). |
| `FixtureTest` towers on the field | same change | Stronger. |
| `TowerTest` archer stats | adds `maxHp = 100` | Stronger. |
| `ParArmyTest` "The Approach's naive army stalls ... towers still cooling down" | was `List.any (\t -> t.cooldown > 0)`; now `List.any (\t -> t.condition /= Standing { hp = maxHp, cooldown = 0 })` | **Slightly loosened.** See below. |
| `LevelTest` "describes problems in plain English" | four gate problems added | Stronger. |
| `LevelTest` `followsTheRules` (oracle for the definition fuzzer) | two gate clauses added | Stronger, with a caveat below. |
| `LevelTest` `changeFuzzer` | new weight-3 branch that sets 0–2 random gates | Stronger overall; see below. |
| `ParArmyTest` `parArmies` | Gatehouse entry added | Stronger, but see 7.1. |

**The `ParArmyTest` loosening.** The test's own comment says it is checking
that the run stopped while towers were still cooling down (so it stopped at
the stall, not at the 20 000-tick limit). The new expression is true if any
tower is cooling down **or damaged or destroyed**. Nothing damages towers
today, so it is equivalent now, but in Phase 4 a sapper that dents a tower
would make it pass even if the run went on to the tick limit. Commit
`8783fdf` says "what they check is the same", which overlooks this. Fix:
match the case directly, for example
`case t.condition of Standing s -> s.cooldown > 0; Destroyed -> False`.

**Commit-message accuracy.** `a9684f5` says "no existing test changed".
It changed three things in `LevelTest` (the describe-problem test,
`followsTheRules`, and `changeFuzzer`). All three are strengthening, so
nothing needed approval, but hard rule 6 asks that test changes be stated.

**`followsTheRules` copies the implementation.** The new clause
`List.any (\lane -> List.member gate.tile (List.drop 2 (walk lane)))` is
the same expression as `Level.problems` (`List.drop 2 (laneTiles lane)`).
`walk` is the test's own lane walker, so this isn't fully circular, and the
"two tiles" boundary is pinned by example tests ((0, 7) and (1, 7)
rejected, (2, 7) accepted). Fine as is; noted so nobody "fixes" both to
the same wrong number.

**Fuzzer weighting.** The new gate branch has weight 3 out of the
fuzzer's total, so each of the older branches now runs a little less often
for the same run count. This is a small dilution, not a removed case.

### 3.3 New tests

`TowerHpTest` (8, including a fuzz), `GateTest` (13, including two fuzz
tests), `Render/StructuresTest` (2), gate HUD tests in `MainProgramTest`
(2), the gate tests in `LevelTest` (1 accepted layout, 5 rejections). Two weak spots:

- `TowerHpTest` "a damaged tower that still stands keeps firing" ends with
  `List.all (\hp -> hp < max)` over the units. `List.all` of an empty list
  is `True`, so if the ram were ever missing (for example the fixture
  dropped it), the test would pass while checking nothing. Assert the
  list, as the neighbouring test "a destroyed tower never fires" does.
- `GateTest` "no unit is ever past a standing gate" checks only the final
  tick of each run, on a level with no towers. A unit that slipped past a
  gate and was then released when the gate fell wouldn't be caught. The
  newer progress fuzz checks every tick; the "past a gate" check could do
  the same cheaply.
- Not tested: two gates on one lane. The validator allows it and
  `Game.nextGate` sorts gates by distance to handle it, but no test and no
  built-in level has two gates on a lane.

## 4. The simulation/rendering split

- No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, `Html`, or
  anything under `Render`, `Main`, `LevelInPlay` or `FrameReadout`. The
  `NoRenderingInGame` rule (now including `LevelInPlay` and `FrameReadout`,
  from `6278998`) enforces this and passed.
- `Render.Structures` gained `gate`, `rubble` and `isRubble`. All three are
  drawing decisions: the barrier height is `0.9 * hp / maxHp` with a 0.15 m
  floor; rubble is drawn where the game says `Destroyed`. No game rules.
- `Main.viewGates` formats gate HP for the HUD. It is presentation; it
  reads `Level.gates` only to decide whether to show the line at all.
- No new rules in `Main`.

## 5. Game-loop safety

Unchanged since the Phase 2 review and still sound. `Game.Clock`,
`Main.wantsAnimationFrames` and their tests are untouched by these commits:

- Frame deltas are clamped (NaN and negative count as 0, at most 250 ms),
  and ticks per frame are capped at 5. Both are fuzz-tested in
  `ClockTest`; the wiring is tested in `MainTest`.
- Hiding the tab pauses during the assault, tested in `MainTest` and
  `MainProgramTest`. A stalled assault asks for no frames.
- New mechanic, checked by reading: units held at a gate can't freeze the
  game for good, because every unit kind does at least 1 gate damage (a
  test enforces it), so every gate eventually falls. A gate out of every
  tower's range with high HP would leave "Assault in progress." on screen
  for a long time at 60 fps. No built-in level does this; worth a
  validator or HUD thought if levels come from elsewhere later.

## 6. Draw count

- Static board geometry is still merged into four meshes per level and
  built once in `LevelInPlay.start`, not in `view`.
- Keep, towers, rubble and gates use elm-3d-scene's shared block and
  cylinder primitives, built in `view` each frame. They are cheap to build,
  but **each block is still its own draw call**: a tower is 3, rubble 4, a
  gate 3. The Gatehouse is about 25 draws for structures. That is fine at
  this size. The module comment "drawing many of them is cheap" is true for
  building, not for draw calls.
- Bolts are capped at `Game.maxShots` (32) and units on the field at
  `Game.maxUnitsOnField` (200). Gates are capped by the level. No new
  effects.
- The stress check was re-run after gate and rubble meshes (DECISIONS:
  16.7 ms average), but its level has no gates, so it doesn't exercise the
  new per-tick gate logic (`Game.nextGate` rebuilds a lane's tile list for
  every unit and gate on every tick, and `attackGates` builds its list with
  `++ [x]`, which is quadratic). I timed it in the scratch copy: 200
  footmen held at an unbreakable gate for 3000 ticks took under 0.5 s in
  Node, so under 0.2 ms a tick and under 1 ms for a 5-tick frame. Not a
  problem now.
- Units at a gate all stand at exactly the same point, so 20 footmen at the
  gate look like one. OPEN-QUESTIONS records "stand in a clump (no
  collision)" as known. It matters for this level in particular, because
  the player can't see how big the force at the gate is.

## 7. Other findings

### 7.1 The Gatehouse: footmen do break the gate (main finding)

What the code and docs say:

- `Level.gatehouse` doc comment: "Footmen alone die at the gate".
- The level's **briefing, shown to the player**: "Footmen alone won't
  break it."
- DECISIONS: "The gate's HP was chosen with the balance tool so that one
  ram is enough and no number of footmen is."
- `ParArmyTest`: "The Gatehouse (teaches that a gate needs a ram)", with
  "20 footmen on the Gated lane" as the army that loses.

What happens. I played the losing par army (20 footmen, Gated lane) with
`Support.Siege.playOut` on seeds 1–8:

| Seed | Result | Gate HP at end | Keep HP at end |
| --- | --- | --- | --- |
| 1 | Defeat | broken | 50 |
| 2 | Defeat | broken | 40 |
| 3 | Defeat | broken | 30 |
| 4 | Defeat | broken | 40 |
| 5 | Defeat | broken | 50 |
| 6 | Defeat | broken | 40 |
| 7 | Defeat | broken | 40 |
| 8 | Defeat | broken | 40 |

Why (my arithmetic from the stats, not measured): footmen arrive at the
gate faster than the one tower in range, (8, 2), can kill them (about one
every 2.3 s), so a crowd builds up. Each footman
does 2 a second, and together they bring down 500 HP in roughly 20 s. Then
the survivors walk past (8, 2) and (10, 4), and 7 to 9 reach the keep (70
to 90 damage of 120). They fall 3 to 5 footmen short.

Why it matters:

- The player is told footmen can't break the gate, then watches them break
  it. The lesson the level teaches is "rams are more efficient", not "a
  gate needs a ram".
- The margin is thin. A small change to footman HP, archer damage or keep
  HP could turn footmen-only into a win. `ParArmyTest` would catch a full
  flip, but not the drift toward one, and it doesn't check the gate at all.
- OPEN-QUESTIONS notes that a 300 HP gate let 20 footmen through "two times
  in three". At 500 they still get through every time; it's the keep that
  now stops them.

Options for the owner: (a) keep the numbers and fix the briefing, the doc
comment and DECISIONS to say what happens; or (b) retune (for example more
gate HP, or a tower that covers the gate better) so footmen really can't
break the gate, and add an assertion to the Gatehouse par test that the
gate still stands after the footmen-only army. Either way the par test
should check the thing the level is meant to teach.

### 7.2 Smaller points

- `Game.attackGates` uses `List.any` over all gates for each attacking unit,
  and `moveUnit` does the same. With one gate this is nothing; noted only
  alongside 6.
- `Main.viewGates` shows "Gates: 500 / 500 HP, 300 / 300 HP" without saying
  which gate is which. Fine with one gate per level; needs a label (lane
  name) once a level has two.
- The gate drawing is a square that fills the tile with posts on one
  diagonal, the same for every lane direction. Purely visual.
- `tools/README.md`, `CLAUDE.md` and the balance report were updated for
  the fifth level (65 s). I didn't run the balance tool.

### 7.3 Good practices worth keeping

- Both new state machines are custom types, as the roadmap suggested, with
  the reasons in DECISIONS.
- The spawn-blocking corner case (a gate on the tile after the spawn) was
  found during design, turned into a level rule, and tested.
- "Every unit kind damages gates" is a test, which keeps the game from
  being able to hang forever at a gate.
- The test helpers that build gated levels (`GateTest.gated`,
  `MainProgramTest.gatedLevel`) fall back to a gateless level when
  rejected, and each has a test that fails if that fallback is used.
- The fixture `assaultUnderWay` was extended so it can't put a unit past a
  standing gate, and that is tested.

## Action items (priority order)

1. Decide what The Gatehouse should teach (7.1). Either fix the briefing,
   `Level.gatehouse` doc comment, DECISIONS and OPEN-QUESTIONS to match the
   real outcome, or retune so footmen can't break the gate and add a "gate
   still stands" assertion to the Gatehouse par test.
2. Restore the `ParArmyTest` stalled-Approach check to "a tower is cooling
   down" by matching `Standing` (3.2), and note it in the commit message.
3. Fix STATE.md: the stale `Render.Structures` paragraph, the first gate
   hit on arrival, `Tower.stats` `maxHp`, and `gateStop` (section 1). Fix
   "one tower on the Gated lane" in OPEN-QUESTIONS and the
   `Level.gatehouse` comment.
4. Make "a damaged tower that still stands keeps firing" fail on an empty
   unit list (3.3).
5. Check "never past a standing gate" on every tick, not only the last
   (3.3), and add a test with two gates on one lane.
6. Low priority: have `Game.towers` return standing towers while planning,
   like `Game.gates`, and simplify `Render.Structures` (2.2); keep
   `setTowerHp` out of the Phase 4 damage path (2.4); label gates in the
   HUD once a level has more than one (7.2).

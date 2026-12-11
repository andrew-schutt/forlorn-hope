# Review: Phase 5 defenders, 2026-12-11

Scope: the 11 commits after `d685846` on branch `phase5-defenders`, from
`4ba4637` (step 0: abilities and targeting as data, towers while planning)
to `24ac144` (the last stress-check note). That is three new tower kinds
(ballista, oil cauldron, lookout tower), one new level feature (tar pits),
four new levels (10 to 13: Heavy Bolts, Boiling Oil, Tar Road, The
Lookout) and the step-0 refactor the Phase 4 review asked for. The last
review ended at `b798c34`; the commits between it and `d685846` (that
review's fixes and docs) were read for section 3 only.

How this was verified:

- `npm run check` on `24ac144`, clean tree: exit 0. elm-test 500 passed,
  0 failed (45 s); elm-review "I found no errors!"; elm-format clean;
  review-rule tests 8 passed; `vite build` ok; `tools/check.sh`
  "tools: ok". The whole check took 3 min 36 s (2 min 12 s at the last
  review).
- `git diff d685846..HEAD` read in full for `src/` and `tests/`;
  `git diff b798c34..HEAD` read for `tests/`, `review/`, `package.json`,
  `elm.json` and `tools/`. Every Phase 5 commit message compared with its
  diff. `src/Main.elm`, `src/Game.elm`, `src/Game/Tower.elm`,
  `src/Game/Unit.elm` and `docs/STATE.md` read in full; the Phase 5
  parts of DECISIONS and OPEN-QUESTIONS read.
- I did not play the game in a browser, did not run
  `tools/browser/stress.sh` or `tools/balance/run.sh` by hand (the
  balance report does run inside `tools/check.sh`), and did not break
  code to see tests fail. Where I say a test could pass for the wrong
  reason, that comes from reading it.

## Summary

A clean phase. The step-0 refactor did what the Phase 4 review asked:
unit abilities are one custom type, no rule checks a unit by name any
more, and `Game.towers` returns the level's towers while planning, so the
renderer's join-by-tile is gone. Each defender came with its own test
file and each level with tests of the mechanic it teaches, including
"swap the new defender out and the lesson flips" tests in both
directions. No check was weakened, and the commit messages name their
test changes accurately.

Main findings, none of them bugs in play:

1. **STATE.md still says `Game.towers` is empty while planning**
   (section 1, item 1). That was the point of step 0, and the table
   further down the same file says the opposite.
2. **The lookout tower's numbers are partly fake** (2.1). A tower kind's
   stats always have a `damage` and a `cooldownTicks`; the lookout's are
   placeholders that nothing reads (`Roll { min = 0, max = 0 }`, 60), and
   its "never shoots" rule is a targeting rule that targets nobody. A
   custom type with a "shoots" case and a "spots" case would make that
   impossible to write.
3. **The four "with the defender swapped out" levels in ParArmyTest have
   no "the fallback isn't used" check** (3.3), the same gap the Phase 4
   review asked to close for the other test levels. If one of them were
   ever rejected, the test would silently play The Approach, and some of
   the "wins without it" halves would still pass.
4. **The campaign script's wait time is out of date and too short**
   (7.1): the instructions say wait 3.5 minutes (210 s), but the last run
   took 235 s.

## 1. STATE.md vs reality

The `Model`, `Screen`, `Session` and `Msg` listings still match
`src/Main.elm` exactly (3 model fields, 2 screens, 4 session fields, 11
messages). `Main.elm` was not touched this phase, and the `Msg` table
still matches `updateModel` and `updateSession` row by row. The `Game`
record, `Phase`, `Battle`, `Gate`, `Tower`, `TowerCondition`, `Shot`,
`Unit` (with `abilityCooldown`) and `UnitAction` listings match
`src/Game.elm`. The ten-stage tick list now matches `Game.step` in order
(`moveUnits`, `attackGates`, `sapTowers`, `unitsReachKeep`, `ageShots`,
`fireCatapults`, `fireTowers`, `removeDead`, `spawnWaiting`,
`decidePhase`), including the tar half-step and the lookout cooldown.
The `Ability`, `Damage` and `Targeting` listings match
`Game.Unit` and `Game.Tower`. Keep HP and budget numbers for all 13
levels match `src/Game/Level.elm`. `Definition` (with `tarPits`) and the
three new level rules match `Level.problems`.

Mismatches:

1. **"While planning, `Game.towers` is empty and every tower is drawn
   standing"** (STATE.md line 136, in the paragraph on how the keep,
   towers and gates are drawn). Since step 0, `Game.towers`
   (`src/Game.elm`, `towers`) returns the level's towers, all `Standing`
   at full HP with cooldown 0, while planning, and `Render.Structures.entity`
   draws that list directly. The "Reading a game" table at line 332 of
   the same file says this correctly, so the file contradicts itself.
2. **The `Damage` listing says `Roll` is the "archer: 8-12, random"**
   (line 102). The cauldron's fixed 15 is also a `Roll`
   (`Roll { min = 15, max = 15 }` in `Tower.stats`), so it draws from the
   seed once per unit hit, like the archer. Step 7 does say "a roll uses
   the seed, once per unit hit", but a reader of the listing would assume
   the cauldron doesn't touch the seed. It matters only for anyone
   reasoning about determinism or about why adding a cauldron changes the
   archers' rolls on the same level.
3. **"Reading a level"** (line 485) lists the level's read functions but
   not `tarPits` or `tileAt`, which are exposed and used by `Game`
   (`tileAt` is mentioned in the tick's step 1; `tarPits` only as a
   `Definition` field).
4. **The lookout's stats aren't described as unused.** Line 97-98 says
   `Tower.stats` gives every kind "its range, cooldown, `maxHp`, `damage`
   and `targeting`". For the lookout, `cooldownTicks` and `damage` are
   never read (the code comment in `Tower.stats` says so; STATE doesn't),
   and `range` means "how far it spots" rather than "how far it shoots".
   See 2.1.
5. Minor: the board-meshes bullet (line 127) still describes the merged
   meshes without the new tar mesh (one more draw call), and doesn't say
   that a tar pit on a spawn tile is drawn as spawn (see 7.3).

Doc comments in the code with the same kind of staleness:

- `src/Game/Tower.elm` line 49, the `Targeting` doc: "Which unit in range a
  tower shoots (`Game.chooseTarget`)". The function is now
  `chooseTargets` (it returns a list since the cauldron).
- `src/Game/Unit.elm` line 51, the `Taunt` doc: same stale
  `Game.chooseTarget`.

## 2. Modeling

### 2.1 A tower kind that doesn't shoot still has shooting numbers

`Game.Tower.Stats` is one flat record for every tower kind:

```elm
type alias Stats =
    { name : String
    , range : Length
    , cooldownTicks : Int
    , damage : Damage
    , maxHp : Int
    , targeting : Targeting   -- Nearest | MostHp | Everyone | Spotter { fasterPercent }
    }
```

The lookout's entry is
`{ range = 2 m, cooldownTicks = 60, damage = Roll { min = 0, max = 0 }, targeting = Spotter { fasterPercent = 25 } }`,
with the comment "It never fires, so its cooldown and damage are never
used." In TypeScript terms: every tower config has `damage` and
`cooldownMs` fields, and for one kind they're filled with dummies and an
`if (targeting.kind === "spotter") return []` keeps them from mattering.

What that allows that should be impossible:

- A `Spotter` with real damage, or a shooter with `Roll { 0, 0 }`: both
  compile and pass `Level.fromDefinition`. The TowerTest "every kind's
  damage is sensible ... and its cooldown positive" happily validates the
  lookout's placeholders, so the test is checking numbers nobody uses.
- A standing lookout carries a `cooldown` in `Standing { hp, cooldown }`
  that is always 0 and means nothing (`fireTowers` counts it down from 0
  each tick).
- `range` has two meanings: reach for shooters, spotting radius for
  `Spotter`.

`Spotter` sits in `Targeting` because, as DECISIONS says, "whom it shoots"
is the question every other kind answers there. That's a fair reason for
now, but the next support tower (or a shooter with a different damage
type) will add another workaround. A shape like

```elm
type Role
    = Shoots { cooldownTicks : Int, damage : Damage, targeting : Targeting }
    | Spots { fasterPercent : Int }
```

with `range` and `maxHp` beside it would make "a lookout with damage"
unwritable, and the "sensible numbers" test would only see real numbers.
Not urgent: `Game` is the only reader and the dummy values are inert.

### 2.2 The cauldron's fixed damage is a random roll

`Cauldron`'s `damage = Roll { min = 15, max = 15 }`. `hitDamage` calls
`Random.step (Random.int 15 15)` for each unit a pour hits, which always
gives 15 but still advances the seed. So the same seed gives different
archer rolls on a level depending on how many units a cauldron happened
to hit before. It's still deterministic, and harmless today, but a
`Fixed Int` case in `Damage` would say what is meant and leave the seed
for real rolls.

### 2.3 Step 0's ability type (good, one small leftover)

`Game.Unit.Ability = NoAbility | Taunt | Sap { towerDamage } | Shell Ranged`
replaces Phase 4's mix of a `ranged : Maybe` field, a `towerDamage : Int`
field and `kind == Sapper` checks. I searched `src/Game.elm` for any rule
that compares a unit kind by name: there are none; everything goes
through `Unit.taunts`, `Unit.saps`, `Unit.towerDamage` and `Unit.ranged`.
The catapult-only `reload` is now `abilityCooldown`.

Leftover: `Unit.saps kind = towerDamage kind > 0`. A kind written as
`Sap { towerDamage = 0 }` would silently not sap at all. The test that
the sapper's tower damage is at least 1 still guards the one real case.
Reading `saps` from the `Sap` constructor (as `taunts` reads `Taunt`)
would remove the second source of truth.

### 2.4 `Game.towers` while planning (done)

The Phase 3 and Phase 4 reviews' note is closed: `Game.towers` returns
`readyTowers level` while planning, `startAssault` builds the battle's
towers with the same function, and `Render.Structures.isRubble` and
`towerHealth` now take one `Game.Tower` instead of joining by tile. Two
TowerTest tests pin this ("while planning, the towers are the level's,
every one standing at full HP and ready" and "starting the assault
doesn't change the towers").

### 2.5 Records with several `Maybe`s or booleans

None in the new code. Tar pits are a plain `List Tile` on the level,
validated (on a lane, one per tile, not under a gate); they live on the
level, not the battle, because nothing can change them. That matches the
owner's "indestructible lane feature".

### 2.6 Representable-but-unreachable states (internal only)

- A `Tower` of kind `Lookout` with `Standing { cooldown = n > 0 }`: only
  reachable through `setTowerHp` keeping a cooldown that was already 0.
  Harmless.
- A tower's cooldown set while a lookout stood, kept after the lookout
  falls: by design and documented in DECISIONS ("a lookout destroyed
  mid-wait shortens only the wait already under way").

## 3. Weakened checks

### 3.1 Configuration

No changes since `b798c34` to `review/` (config, rule, rule tests),
`review/suppressed/` (still empty), `elm.json`, `review/elm.json`,
`package.json` or `tools/check.sh`. No `Test.skip`, `Test.only` or
`Test.todo` anywhere in `tests/`. No `elm-review` disable comments or
`Debug.` in `src/`. `tools/` changes are additions: balance-report rows
for levels 10-13 and campaign-script par armies.

### 3.2 Existing tests changed, `b798c34..d685846` (the Phase 4 review's fixes)

All stronger or new; nothing removed or loosened:

- `CatapultTest`, `SapperTest`, `TauntTest`, `GateTest`: new "the test
  level offers every unit and has its towers/gate (the fallback isn't
  used)" tests, as that review asked.
- `CatapultTest` "it hits a tower in its range but out of the archer's"
  now also fails if the catapult isn't on the field.
- `SapperTest` "other units walk past towers" now expects the exact list
  of non-sapper kinds walking past (before, an empty field passed). New:
  "not beside the last tile" and "a sapper passing a tower beside the
  last tile walks into the keep and leaves the tower whole" (the fix for
  that review's 7.1).
- `GateTest` armies now use every unit kind (was footmen and rams) on a
  level offering all of them.
- `ParArmyTest`: new Drawing Fire test that the par army gets at least 3
  footmen to the keep on every seed, and 10 footmen alone get none there.

### 3.3 Existing tests changed, `d685846..HEAD` (this phase)

Each matches its commit message:

- **TowerTest** "the archer tower keeps the slice's numbers": now
  expects `damage = Roll { min = 8, max = 12 }` and `targeting = Nearest`
  instead of `damageMin`/`damageMax`. Same numbers, plus targeting:
  stronger.
- **TowerTest** "every kind's damage range is the right way round and its
  cooldown positive" became "every kind's damage is sensible (a roll the
  right way round and not negative, or a share of max HP from 1% to
  100%) and its cooldown positive". The roll check is exactly the old
  one (`min <= max`, `min >= 0`); the share check is new. Not loosened.
  (It also passes the lookout's placeholder `Roll 0-0`; see 2.1.)
- **CombatTest** "a ready tower damages a unit in range by its damage
  roll": reads the archer's roll from the new `Damage` type. If the
  archer's damage weren't a roll, the fallback `{ min = 1, max = 0 }`
  makes it fail, and the `List.length >> Expect.equal 1` beside it stops
  an empty list passing. Equivalent.
- **SapperTest**, **CatapultTest**: read `Unit.towerDamage` and
  `Unit.ranged` instead of record fields. Same assertions.
- **Render.StructuresTest**: the three tests now take towers from
  `Game.towers`. "While planning nothing is rubble" now checks the real
  planning towers instead of an empty list. On its own it would pass if
  `Game.towers` returned `[]` while planning, but TowerTest's planning
  test catches that. The health test now compares lists
  (`[ 0.25 ], [ 1 ], [ 1 ]`), so a missing tower fails it. Stronger.
- **LevelTest**: the "accepts exactly the definitions that follow the
  rules" fuzzer now also fuzzes tar pits, and its own model of the rules
  checks them. The "describeProblem" test lists the three new sentences.
  Stronger.
- **GameTest**: the fuzz level now has a tar pit on each lane, so every
  game-wide invariant (progress never decreases, HP and budget never
  negative, games stay over) also runs over slowed units. Its "fallback
  isn't used" test checks the tar pits. Stronger.

### 3.4 New tests, and where they are weak

New files: `BallistaTest`, `CauldronTest`, `TarPitTest`, `LookoutTest`,
and about 220 new lines in `ParArmyTest`. They are good: each defender's
rule is pinned by examples and at least one fuzz test, and each level
has a "swap the defender out and the result flips" test. Weak spots:

1. **No "not the fallback" check for the four comparison levels in
   `ParArmyTest`** (`heavyBoltsWithArchers`, `boilingOilWithArchers`,
   `tarRoadWithoutTar`, `lookoutRemoved`, lines 409-460). Each does
   `Level.fromDefinition ... |> Result.withDefault Level.approach`. The
   Approach has a lane called "Road", offers only footmen, and its par
   army is 10 footmen. So if `lookoutRemoved` were ever rejected, "2
   shieldbearers then 16 footmen ... win on at least 18 without the
   lookout" would play The Approach: the shieldbearers aren't offered
   and are skipped, 10 footmen are bought, and they win. The test would
   pass while saying nothing about the lookout. Today none of these
   edits can make a level invalid (changing a tower's kind on the same
   tile, or removing towers or tar), so this is a guard against future
   rule changes, not a live bug. It is the exact pattern the Phase 4
   review asked to close in the other test files, and every new test
   file this phase (Ballista, Cauldron, TarPit, Lookout) did add the
   guard. One line per level would do it, for example checking each
   level's name and tower kinds.
2. **`CauldronTest` "however many units a pour hits, bolts never pass the
   cap"** (line 122) can't fail for the reason it names. It starts with
   no bolts and runs one tick with one cauldron, so at most one bolt
   exists afterwards, and even a cauldron that added a bolt per unit hit
   would go through `addShot`, which enforces the cap by itself. It
   only fails if `addShot` itself breaks, which `GameTest` already
   covers. DECISIONS cites it as "a fuzz test checks the cap with up to
   60 units in reach". The test that does guard "one bolt per pour" is
   the example "a pour on six units shows one bolt", and the commit says
   breaking it fails that one. To make the fuzz test useful, it could
   assert exactly one new bolt per pour, or start from 31 live bolts.
3. **The Lookout's flip tests use looser thresholds than the others.**
   "2 shieldbearers then 16 footmen win on at most 1 of 20 seeds" and "4
   then 12 win on at most 2", where every other level's "loses" checks
   are "none of 20". These are new tests, not loosened ones, and the
   commit says why (1-3 wins in 50 in the balance report). Worth knowing
   that the lookout's lesson is a little softer than the others'.
   Similarly Tar Road's "at least 17 without the tar" (not 18) is the
   exact count, as its comment says.
4. **The lookout boundary isn't tested**: towers exactly 2 m away
   (straight two tiles) are sped up, and towers at 2.24 m (a knight's
   move) aren't. `LookoutTest` tests 1 m (sped up) and 3 m (not). The
   level relies on (7, 5) being exactly 2 m from (5, 5); ParArmyTest's
   "three archers stand within its 2 m" test uses its own `distance`
   with `<= 2`, which agrees with the game today. Low risk.

## 4. The simulation/rendering split

- No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, `Html` or any
  `Render` module (checked with grep; the `NoRenderingInGame` rule passed
  in the check). `LevelInPlay` imports `Render.Board`, but it is a
  top-level module that pairs a game with its meshes by design, not a
  `Game.*` module.
- `Render.Structures` gained three meshes (ballista, cauldron, lookout),
  each switching only on `TowerKind` and the tower's health fraction.
  `Render.Board` gained a tar mesh. Neither knows any rule.
- `Main` was not changed this phase. All new rules (most-HP targeting,
  area pours, the share-of-max-HP damage, tar half-steps, the lookout
  cooldown) live in `Game.chooseTargets`, `Game.hitDamage`,
  `Game.walk`, `Game.cooldownAfterShot` and `Game.Level.tileAt`.
- One drawing choice hides a rule: a tar pit on a spawn tile is drawn as
  spawn (see 7.3). That is a presentation decision in `Render.Board`, not
  a rule in the renderer.

## 5. Game-loop safety

Unchanged and still sound. `Game.Clock`, `Main.update`,
`Main.wantsAnimationFrames` and their tests weren't touched this phase:

- Frame deltas are clamped (NaN and negative count as 0, at most 250 ms)
  and ticks per frame are capped at 5. Fuzz-tested in `ClockTest` with
  `Fuzz.float`, so NaN and infinities are included.
- Hiding the tab pauses the clock during the assault; tested in
  `MainTest` (lines 84-170) and `MainProgramTest`. A stalled assault and
  a paused clock ask for no animation frames.
- New ways to get stuck, checked by reading: tar halves a step but never
  zeroes it (`Quantity.half` of a positive speed; fuzz-tested on a lane
  that is tar end to end, and every kind crosses such a lane within twice
  its usual time). The lookout never fires, but it has no effect on
  `isStalled` or `decidePhase`. A cauldron or ballista can't produce
  a shot without a living target, so `isStalled` still becomes true when
  the field empties.

## 6. Draw count

- Static board geometry is still merged and built once in
  `LevelInPlay.start`, not in `view`. The tar tiles are one more merged
  mesh, so one more draw call per board.
- Every new tower kind is 3 shared primitives (blocks or cylinders), the
  same as the archer tower, so a tower is 3 draw calls whatever its
  kind. No mesh is built in `view`.
- Bolts are still capped at `Game.maxShots` (32), and a cauldron pour
  adds one bolt however many units it hits. Units are capped at 200.
- Per-tick work grew a little: every walking unit now calls
  `Level.tileAt`, which rebuilds the lane's tile list, on every tick,
  **even on levels without tar**. A cheap fix is to skip the lookup when
  the level has no tar pits. Each tower shot also scans all towers for a
  lookout in reach. DECISIONS records a stress run after each step at
  16.7 ms average, 19 ms worst, so this is fine; I did not re-run it.
  The stress scenario has no towers, so the cost of many cauldron
  targets or the lookout scan has only been estimated, not measured
  (DECISIONS says so).

## 7. Other findings

### 7.1 The campaign script's wait time is out of date and too short

`tools/browser/scenarios/campaign.js` (lines 5-7) says "Let drive.mjs
wait about 3.5 minutes (the GPU run took 235 s for thirteen levels)".
3.5 minutes is 210 s, less than 235 s, so following the instruction would
end the run before The Lookout is won and report it as stuck.
`tools/README.md` (line 70) still says "Wait about 3.5 minutes (171 s on
the GPU for nine levels)". Both should say about 4.5 minutes, and the
README should give the 13-level time.

### 7.2 Tower-kind information in the HUD

The HUD describes the selected unit but says nothing about tower kinds or
tar. The player learns what a ballista, cauldron or lookout does only
from the level briefing and from the shapes on the board. That's a design
choice, not a defect, but with four tower kinds and the "Spotter" rule
being invisible in play (nothing on screen shows which towers are sped
up), the owner may want to note it in OPEN-QUESTIONS when judging by
playing.

### 7.3 A tar pit on a spawn tile is invisible

`Render.Board.meshes` draws a tar pit on a spawn tile as spawn ("so the
player can see where units enter"), and `Level.fromDefinition` allows tar
there. So a level could slow units on a tile that looks like ordinary
spawn. No built-in level does this; DECISIONS records the choice. If a
future level uses it, it needs a visual cue.

### 7.4 Cauldron "everyone in range" and the owner's wording

The owner's Phase 5 answer in DECISIONS says the cauldron "hits everyone
on its tile". The implementation hits everyone within 1.5 m of the
cauldron's center, which covers about 2.2 m of road. DECISIONS explains
the change in its own entry, so this is consistent, just worth the owner
knowing the answer was reinterpreted.

### 7.5 Smaller points

- `Game.attackGates`, `sapTowers` and `fireCatapults` still build their
  unit lists with `done ++ [ x ]` in a fold (quadratic in units), as
  noted in Phase 4. Fine at 200 units.
- `cooldownAfterShot`'s rounding is `max 1 (ceil (usual × 100 / (100 +
  percent)))`, written as integer arithmetic. Correct for the three real
  cooldowns (32, 96, 120 are tested), and the `max 1` keeps a
  hypothetical 1-tick tower from reaching 0.
- The ballista's "most HP" compares HP left, not a share of max HP, so a
  wounded ram at 70 still beats a full footman at 30. Tested and intended.

### 7.6 Good practices worth keeping

- Every new level has a test that the new defender is what decides it:
  the same armies with the defender swapped for archers, or with the tar
  or lookout removed, flip from losing to winning. And for The Lookout, a
  test that the par army's sappers actually destroy the lookout on every
  seed. This is the Phase 3 lesson applied fully.
- Each commit says which deliberate break made which test fail ("letting
  rubble help fails the destroyed-lookout test", "a tar step of zero
  fails 5").
- When the ballista's roadmap numbers didn't produce its intended role,
  the change was tested, recorded in DECISIONS with the evidence, and
  put to the owner.
- Every new test helper level has a "the fallback isn't used" check,
  except the four in 3.4.1.

## Action items (priority order)

1. Fix STATE.md line 136 (`Game.towers` while planning), and the smaller
   items in section 1: the cauldron as a `Roll`, `tarPits` and `tileAt` in
   "Reading a level", the lookout's unused stats, the tar mesh. Fix the
   `Game.chooseTarget` references in `Game.Tower` and `Game.Unit` doc
   comments.
2. Add a "not the fallback" check for `heavyBoltsWithArchers`,
   `boilingOilWithArchers`, `tarRoadWithoutTar` and `lookoutRemoved` in
   `ParArmyTest` (3.4.1).
3. Fix the campaign wait time in `campaign.js` and `tools/README.md`
   (7.1).
4. Make the cauldron's bolt-cap fuzz test able to fail (3.4.2), or
   reword it and the DECISIONS line that cites it.
5. Before the next tower kind: consider splitting tower stats into a
   "shoots" and a "spots" case (2.1), a fixed-damage case for the
   cauldron (2.2), and reading `Unit.saps` from the `Sap` constructor
   (2.3).
6. Optional: skip `Level.tileAt` on levels without tar (6); a lookout
   boundary test at exactly 2 m (3.4.4).

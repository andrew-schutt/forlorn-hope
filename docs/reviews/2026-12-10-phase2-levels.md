# Review: Phase 2 levels, 2026-12-10

Scope: the three commits after `40bef39` on branch `phase-2-levels`
(`3f80d78` level names, briefings and units; `ccc29d0` level select and
campaign; `7eb17e7` three new levels). I read the code first and the docs
second, and compared them.

How this was verified:

- `npm run check` on `7eb17e7`, clean tree: exit 0. elm-test 280 passed,
  0 failed; elm-review "no errors"; elm-format clean; review-rule tests 7
  passed; `vite build` ok; `tools/check.sh` "tools: ok".
- `git diff 40bef39..HEAD` read in full for `src/`, `tests/`, `tools/`,
  `review/` and the docs. `review/`, `elm.json`, `review/elm.json`,
  `package.json` and `tools/check.sh` are unchanged.
- I did not run the game in a browser, and I did not change any code to
  confirm a test fails. Where I say a test "could pass for the wrong
  reason", that is from reading it, not from breaking the code.

## Summary

The work is in good shape. The campaign is modeled well (it stores "how
many are won", so out-of-order wins can't exist), the Phase 1 "level held
twice" item is closed by the opaque `LevelInPlay`, and every new rule
(offered units, locked levels, recording a win) has tests. No check was
weakened in a way that matters. The main findings:

1. **Per-level state lives at the top of `Model`, not inside `Playing`**
   (section 2.1). `clock`, `selectedUnit`, `hoveredTile` and `seed` are
   meaningful only on one of the two screens, and `update` resets them by
   hand in three places. `seed` is stale the whole time a level is being
   played.
2. **A stalled assault runs forever at 60 frames a second** (7.1). If every
   unit dies but money is left, the game stays in "Assault in progress"
   with nothing on the field, re-rendering the 3D scene every frame, and
   the HUD doesn't tell the player they need to send more. The first
   level's naive army ends exactly this way, so new players will hit it.
3. **Pressing F on the list of levels turns on an invisible readout** that
   keeps animation frames running (7.2).
4. **STATE.md has three factual mismatches** (section 1): a reference to
   `model.game`, which no longer exists; keep HP "120" for every level; and
   where a chosen level's seed comes from.
5. **Three `MainTest` tests now compare `Maybe Game` values**, so they would
   pass if no level were being played (3.2). Small, but it is a loosening.

## 1. STATE.md vs reality

The `Model`, `Screen` and `Msg` type listings match `src/Main.elm` exactly
(7 model fields, 2 screens, 11 messages). The message table is right for
`ChooseLevel`, `ReturnToLevelSelect`, `SelectUnitType`, `StartAssault`,
`ResumeGame`, `RestartGame`, `ToggleFrameTimeReadout`, `PointAtTile`,
`FrameElapsed` and `TabVisibilityChanged`. The subscription rules match
`Main.wantsAnimationFrames`. `Game`, `Phase`, `Battle`, `Order`, `Unit`,
`Setup`, `Level.Definition` and the validator rules match the code.

Mismatches:

1. **"Board clicks" paragraph** says the lane is found with
   `Level.laneAt (Game.level model.game)`. `Model` has no `game` field any
   more. The code is `Main.laneClick level`, where `level` comes from
   `Game.level (LevelInPlay.game play)` in `Main.viewPlaying`.
2. **"`keepHp` starts at the level's keep HP (120)"** (Battle section).
   The Approach has keep HP 50 (`Level.approach`); only the other three
   levels have 120.
3. **"`seed`: when a level is chosen, its game starts from this."** Only
   true when choosing from the list. When "Next level: …" is clicked after
   a victory, `ChooseLevel` runs while a level is still being played, and
   `Main.seedNow` uses the current game's seed, not `model.seed`. The
   result is the same rule ("carry the random state forward"), but the
   sentence describes the wrong source. See 2.1 for why this matters.
4. **`DeployToLane` row** says the game pays "if the level offers it, it's
   affordable and the game isn't over". `Game.deploy` also requires the
   lane to be one of the level's lanes. (STATE's "Changing a game" section
   omits this too.) Minor.
5. **"Frames still feed the frame-time readout if it is shown, but the
   readout's button is only on the HUD, so it can only be shown by pressing
   F."** Accurate as far as it goes, but it reads as if the readout then
   appears. On the list of levels, `Main.view` calls only
   `viewLevelSelect`, which never draws the readout. See 7.2.

## 2. Modeling

### 2.1 Per-level fields at the top of `Model` (main finding)

`Model` (in `src/Main.elm`) is:

```elm
{ campaign, screen : Screen, seed, clock, selectedUnit, hoveredTile, frameReadout }
type Screen = ChoosingLevel | Playing LevelInPlay
```

Four of those fields belong to one screen only:

| Field | Meaningful when | What the code does to keep it honest |
| --- | --- | --- |
| `clock` | `Playing` (only a game ticks) | reset to `Clock.start` in `ChooseLevel`, `ReturnToLevelSelect` and `RestartGame` |
| `hoveredTile` | `Playing` (only then is there a board) | reset in `ChooseLevel` and `ReturnToLevelSelect` |
| `selectedUnit` | `Playing` (it must be one of the level's units) | set in `ChooseLevel` from `Level.units`; kept otherwise |
| `seed` | `ChoosingLevel` only | ignored while playing; `seedNow` reads the game's seed instead |

In TypeScript terms this is `{ screen: "list" | {play}, clock, hovered, selected, seed }`
where it should be
`{ screen: { kind: "list", seed } | { kind: "playing", play, clock, hovered, selected } }`.

States this allows that should be impossible:

- On the list of levels: a paused clock, or a hovered tile. Today
  `ReturnToLevelSelect` resets both, and a test checks the clock
  ("Back to levels mid-assault leaves the level, and a pause doesn't
  follow the player out"). But this is exactly the Phase 1 bug (2.1 in the
  previous review: "a paused clock survives Restart") in a new place:
  every new way of leaving or entering a level has to remember the resets.
- While playing: `seed` holds a value that is out of date as soon as the
  first tower fires. Nothing reads it while playing today, because
  `seedNow` checks the screen first. Any future code that reads
  `model.seed` directly while a level is played gets the wrong seed.
- While playing: `selectedUnit` can be a unit the level doesn't offer (for
  example `SelectUnitType Footman` on a rams-only level). The HUD can't
  send that message, and `Game.deploy` refuses the unit, so it is harmless,
  but the deploy buttons are then all disabled with no unit highlighted.

Suggested shape: move `clock`, `hoveredTile` and `selectedUnit` into the
`Playing` variant (or into a record next to `LevelInPlay`), and `seed` into
`ChoosingLevel`. Then leaving or entering a level builds a fresh record and
there is nothing to forget. `wantsAnimationFrames` and `statusText` would
read the clock from the screen.

### 2.2 `Campaign` (good) and how it tells levels apart

`Game.Campaign` stores `{ levels, wonCount }`. Won levels are always the
first `wonCount`, so "level 3 won while level 2 is locked" can't be
represented, and `recordWin` only moves `wonCount` forward when the level
is the open one, so it can't pass the end of the list. Good modeling, and
the fuzz tests in `tests/Game/CampaignTest.elm` check the invariants.

Two things to know:

- Levels are identified by Elm structural equality (`==` on the whole
  `Level`). `Campaign.start` accepts any list, including duplicates and
  the empty list. With two equal levels, `indexOf` always finds the first,
  so the second could never be won and the campaign would stall. The only
  guard is the test "the built-in levels have distinct names". That is
  enough for the built-in campaign; a `Campaign.start` that rejected
  duplicates would make it structural. Low priority.
- A level changed with `Level.withBudget` or `Level.keepTowers` is a
  different value, so it isn't "in" a campaign built from the original.
  `ChooseLevel` with it silently does nothing (tested: "choosing a level
  that isn't in the campaign does nothing"). This is correct, but worth
  knowing for Phase 3+ if level variants are added.

### 2.3 `Level.units` is a list that is never empty

`Level.fromDefinition` rejects an empty unit list (`NoUnits`), but the type
is `List UnitKind`, so `Main.updateModel`'s `ChooseLevel` branch still
needs `List.head ... |> Maybe.withDefault model.selectedUnit` for a case
that can't happen. A non-empty type (`( UnitKind, List UnitKind )`, or an
opaque one) would remove the fallback. Low priority.

### 2.4 Levels the validator accepts but players can't win

`fromDefinition` doesn't check that the starting budget buys at least one
offered unit, or that the keep can be reached by what the budget buys. A
level with budget 5 and only footmen (cost 10) passes and is lost the
moment the assault starts. Built-in levels are covered by the par-army
tests, so this only matters once levels come from elsewhere. Note it in
OPEN-QUESTIONS if it isn't wanted now.

### 2.5 Records with several `Maybe`s or booleans

None found in the new code. `Standing` is a three-case union, not two
booleans; `Screen` is a union. Good.

## 3. Weakened checks (`40bef39..HEAD`)

### 3.1 Configuration

No changes to `review/` (config, rule, rule tests, `review/suppressed/` is
still empty), `elm.json`, `review/elm.json`, `package.json` or
`tools/check.sh`. No `Test.skip`, `Test.only`, `Test.todo` or `Debug.`
added anywhere.

`@test-helper` tags: two were removed because game code now uses the
functions (`Game.seed`, `Level.all`), and two were added
(`Main.startCampaign`, `Game.Unit.all`). Both new tags are correct uses:
`startCampaign` is called by `init` inside `Main` but exposed only for
tests; `Unit.all` lost its only production caller when `decidePhase`
switched to the level's offered units.

### 3.2 Tests and fuzzers

Every removed test line, and where it went:

| Removed | Now | Assessment |
| --- | --- | --- |
| `ParArmyTest`: "6 rams and 2 footmen on the North lane win on at least 18 of 20 seeds" and "20 footmen split across both lanes win on none of 20 seeds" | Same armies, same thresholds, in the `parArmies "Two Roads …"` block | Unchanged. Fine. |
| `MainTest`: "a new game on a level draws that level's board, not the default one" | `LevelInPlayTest`: "starting a level builds that level's board, not the default one", same level, same assertion | Moved, as the commit says. Fine. |
| `MainTest`: three assertions on `model.game` | Same assertions on `gameOf model : Maybe Game` | **Slightly loosened.** See below. |

The loosening: `MainTest`'s "a 10-second frame runs only the capped
number of ticks", "Restart after a pause starts a fresh clock…" and "while
the tab is hidden, frames don't advance the game" now compare
`gameOf a` with `gameOf b`, where `gameOf` returns `Nothing` when no level
is being played. If `ChooseLevel` (used by the `playing` helper) ever
stopped starting a level, both sides would be `Nothing`, and the first and
third tests would pass while checking nothing. Other tests would fail in
that case ("choosing the open level starts a game on it"), so the suite as
a whole still catches it, but these tests no longer guard themselves.
Fix: make `gameOf` fail the test when there's no game, or assert `Just`
first.

Also worth knowing: the tests' `withGame` helper goes through
`LevelInPlay.mapGame`, which **silently ignores** a change that puts the
game on a different level. A test that sets up a game on the wrong level by
mistake would keep the old game and might pass for the wrong reason. All
current uses keep the level, so nothing is wrong today.

Additions (all strengthen the suite): `AvailableUnitsTest` (6 tests incl.
a fuzz), `CampaignTest` (11 incl. two fuzzers), `LevelInPlayTest` (3),
the level-select tests in `MainTest` and `MainProgramTest`, new rejection
cases in `LevelTest`, and two new branches in the definition fuzzer (level
name and unit list) with `followsTheRules` extended to match.

Two weak spots in the new tests:

- `ParArmyTest` "every built-in level has par armies above" compares
  `Level.all` with a hand-written list of four levels. It doesn't look at
  the `parArmies` entries, so it forces whoever adds a level to edit that
  list, not to add a par army. Building the par-army tests from a list of
  `{ level, wins, loses }` records and asserting
  `List.map .level parList == Level.all` would make it real.
- `ParArmyTest` "an army that spends the whole budget is always played to
  the end" still only uses Two Roads. The three new levels have no such
  test.

## 4. The simulation/rendering split

- No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, `Html`, or
  anything under `Render` or `Main`. `NoRenderingInGame` enforces this and
  passed. `Game.Campaign` imports only `Game.Level`.
- The new `src/LevelInPlay.elm` imports both `Game` and `Render.Board`. It
  is wiring, at the same layer as `Main`, so this is fine. But the review
  rule only forbids import **prefixes**: a `Game.*` module importing
  `LevelInPlay` (or `FrameReadout`) would not be flagged, and would pull in
  rendering through it. Consider adding `LevelInPlay` and `FrameReadout`
  to `forbiddenPrefixes` in `review/src/NoRenderingInGame.elm`. That
  tightens a check, so it doesn't need the weakening approval, but tell the
  owner.
- `Render.*` is unchanged since the last review and has no game rules.
- **Rules in `Main`:** two small campaign rules sit in
  `Main.updateModel`: "a locked level can't be started" (the
  `Campaign.standing … Just Locked` case) and "after every message, a won
  game is recorded" (`Main.recordVictory`). Both just call `Game.Campaign`,
  and both are tested through `Main.update`, so this is a mild point. A
  `Campaign.canPlay : Level -> Campaign -> Bool` would move the first into
  the pure layer where it can be unit-tested without `Main`.

## 5. Game-loop safety

Unchanged since Phase 1 and still sound:

- Deltas are clamped: `Game.Clock.accumulate` treats NaN/negative as 0 and
  caps a frame at 250 ms.
- Ticks per frame are capped at 5 (`Clock.maxTicksPerFrame`). Fuzz tests in
  `tests/Game/ClockTest.elm` cover any float including NaN and ±Infinity;
  `MainTest` "a 10-second frame runs only the capped number of ticks"
  checks the wiring (with the `Maybe` caveat in 3.2).
- Hiding the tab pauses during the assault (`TabVisibilityChanged Hidden`),
  tested in `MainTest` and `MainProgramTest` (Resume flow).
- New in Phase 2 and correct: the pause can't follow the player out of a
  level, because `ReturnToLevelSelect` and `ChooseLevel` reset the clock
  (tested). It is still a manual reset (see 2.1).
- As before, the real `Browser.Events` subscriptions can't be tested in
  elm-program-test; `wantsAnimationFrames` is tested as a pure function.

## 6. Draw count

Unchanged in `Render.*` since the last review:

- Static board geometry is merged into four meshes per level
  (`Render.Board.meshes`: ground, grass, lane, spawn).
- Meshes are built outside `view`, in `LevelInPlay.start`, once per level
  chosen (including each replay; that is a one-off cost per choice).
- Keep and towers use elm-3d-scene's shared primitives, built per frame
  but cheap.
- Bolts are capped at `Game.maxShots` (32), units on the field at
  `Game.maxUnitsOnField` (200). Each unit is one entity (one draw call),
  so 200 units is about 200 draw calls; this was measured in Phase 1 with
  `tools/browser/stress.sh`, which was updated for the campaign and still
  restores `src/` from git.

## 7. Other findings

### 7.1 A stalled assault runs forever (UX and CPU)

`Game.decidePhase` declares defeat only when nothing is on the field,
nothing is waiting and the budget can't buy any offered unit. If units die
and money is left, the game stays in `Assault` with nothing happening,
by design (DECISIONS: "the game then waits for more orders").

Consequences:

- `Main.wantsAnimationFrames` is true for the whole `Assault` phase, so the
  app runs `update` and re-renders the 3D scene 60 times a second while
  nothing moves, until the player deploys, restarts or leaves.
- The HUD says "Assault in progress." and "0 on the field, 0 waiting to
  enter". Nothing tells the player that they can (and must) send more.
- The Approach's naive army (5 footmen, half the budget) ends this way on
  every seed. The tutorial level is where new players are most likely to
  under-spend, so this is the most likely way a new player sees it.
- `tests/Support/Siege.playOut` runs such games to its 20 000-tick limit.
  That is why the balance report went from 15 s to 50 s, and it slows the
  par-army tests. A "nothing can change without the player" check
  (no units, no waiting, assault) could end the simulation early.
- The roadmap says the naive army "must lose"; on The Approach it never
  loses, it stalls. The test checks "wins on none", which is accurate.
  DECISIONS explains this, so this is a note, not a defect.

Suggestion: a distinct status text when the field and queue are empty
("Your units are spent. Send more, or restart."), and either stop asking
for animation frames in that state or treat it as a reason to pause the
clock. Both are pure decisions that can be unit-tested.

### 7.2 F on the list of levels turns on an invisible readout

`ToggleFrameTimeReadout` works on any screen. On the list of levels the
readout is never drawn (`Main.view` → `viewLevelSelect` has no readout),
but once it is "shown", `wantsAnimationFrames` is true, so the app takes
every animation frame and re-renders the list 60 times a second with no
visible effect. When the player then chooses a level, the readout appears
already on. Either draw the readout on the list too, or ignore the
shortcut there. A test like the existing "on the list of levels, frames
don't start anything and aren't asked for", with the readout toggled
first, would pin down whichever behavior is chosen.

### 7.3 `Main.recordVictory` runs after every message

Correct and idempotent, as DECISIONS says. It runs on mouse moves too; the
cost is one status check, plus a structural `==` on up to four levels
after a victory. Not a problem at this size; noted only because the cost
grows with the campaign length and level size.

### 7.4 Docs and tools

- `tools/README.md` and the balance report are updated and accurate as far
  as I could check from the code (I did not run `tools/balance/run.sh`).
- `tools/browser/scenarios/victory.js` polls every 250 ms with
  `setInterval` and never clears the interval if "Next level: Two Roads"
  never appears. Harmless in a scenario; mentioned for completeness.
- The commit messages describe the test changes honestly (hard rule 6),
  except that `ccc29d0` calls the `MainTest` changes "unchanged in what
  they check", which overlooks the `Maybe` point in 3.2.

### 7.5 Good practices worth keeping

- `Campaign` stores a count, not a set, making illegal progress
  unrepresentable instead of tested against.
- `LevelInPlay` closes the Phase 1 "level held twice" item with an opaque
  type and a test that a game on another level is refused.
- Offered units are enforced in `Game` (`canDeploy`, `deploy`,
  `decidePhase`, and the test fixture), not just hidden in the HUD, with a
  fuzz test that nothing un-offered is ever ordered.
- The disabled "locked" button is backed by a check in `update`, so a
  locked level can't be started even if a click gets through.
- Each built-in level has a par army and a naive army, and the balance
  tool was extended to every level.

## Action items (priority order)

1. Move per-level fields into `Playing` and `seed` into `ChoosingLevel`
   (2.1). Update STATE.md in the same commit.
2. Handle the stalled assault (7.1): a clear HUD message, and no
   60 fps work while nothing can move. Consider ending `Siege.playOut`
   early in that state.
3. Decide what F does on the list of levels (7.2) and test it.
4. Fix STATE.md mismatches 1–5 in section 1.
5. Make the `MainTest` `gameOf` comparisons fail when no level is being
   played (3.2).
6. Tie "every built-in level has par armies" to the actual par-army list,
   and run "spends the whole budget is played to the end" on every level
   (3.2).
7. Low priority: add `LevelInPlay` and `FrameReadout` to the review rule's
   forbidden imports (4); a `Campaign.canPlay` (4); a non-empty unit list
   (2.3); duplicate-level guard in `Campaign.start` (2.2); validator check
   that the budget buys an offered unit (2.4).

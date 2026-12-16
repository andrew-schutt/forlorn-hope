# Independent review: Phase 10, decisions in the assault

- Date: 2026-12-15
- Branch: `phase-10`, at commit `6a20a05`
- Range reviewed: `git log fdcad6a..6a20a05` (16 commits: the design
  answers, the Elm groundwork, the briefing rewrite, rally, the queue with
  take-back, and the player review)
- How: I read the code (`src/`, `tests/`, `review/`) and the git history
  and diffs. I did not run the game or the checks, and I changed no code.
  Where I describe behaviour that no test covers, I worked it out by
  reading the code. I say so each time.

Severity labels: **High** (a bug a player will hit, or a check that is
weaker than it claims), **Medium** (wrong behaviour in a rarer case, or a
doc that misleads), **Low** (tidy-up or design note).

---

## Summary

The phase is in good shape. The groundwork does what the roadmap asked:
`Stalled` is now part of `Status`, `Ticks` is an opaque type that can't
go negative, catch-all branches are gone from `Game.*`, `Unit.all` and
`Tower.all` are built from an exhaustive `after` function, and the HUD
and level list have moved out of `Main`. Rally and take-back are pure
functions in `Game`, guarded by fuzzed invariants, and the commit
messages name every changed test. No check was weakened.

Things worth fixing:

1. **Medium.** A rally "aim" that lapses is not cleared. It comes back
   on its own when rally becomes usable again: at the start of the next
   wave, or after a take-back refunds enough money. The next board click
   on a lane then spends 15 on a rally instead of sending a unit (2.1).
2. **Medium.** Game time during a stall depends on whether the frame-time
   readout is shown. With it shown, tower and rally cooldowns keep
   counting down. With it hidden, they freeze. This is the code cause of
   the player review's "frozen cooldown" finding (5.2).
3. **Medium.** `docs/STATE.md` still describes `abilityCooldown` in three
   places, although the groundwork removed it (1.1).
4. **Low.** The commands a level offers aren't validated: a level can
   list rally twice and gets two buttons (7.1).
5. **Low.** `NoRenderingInGame` doesn't list the two new view modules,
   `Hud` and `LevelSelect` (4.3).

---

## 1. STATE.md compared with the code

I compared `docs/STATE.md` with `src/Main.elm`, `src/Hud.elm`,
`src/Game.elm`, `src/Game/Command.elm`, `src/Game/Ticks.elm` and
`src/Game/Level.elm`.

**These match:** `Model`, `Screen`, `LevelList` and `Session` (including
the new `aim : Hud.Aim`); all 20 `Msg` constructors and what
`updatePlaying` and `updateLevelSelect` do with each one; `Effect`;
`Game`, `Phase`, `Defences`, `Battle` (including `cooldowns`), `Unit`
(including `hurry` and `ability`), `Hurry`, `AbilityState`,
`UnitAction`, `TowerCondition`, `Status` and `Progress`; the
animation-frame rule; `boardClick`; `takeBack`; `command`, `canCommand`
and `commandCooldown`; `Ticks`; and the step order (step 0
`coolCommands`, then move units with `easeHurry`, and so on).

**Mismatches:**

1.1 **Medium. `abilityCooldown` is described, but it no longer exists.**
Commit `0152235` replaced it with `AbilityState`. STATE.md still uses
the old name in three places:
   - Line 588, the fixture section: "units start walking, with
     `abilityCooldown` 0 (a catapult is ready to fire)". In the code,
     `assaultUnderWay` sets `ability = abilityStateOf unit.kind` and
     `hurry = NotHurried`.
   - Line 634, step 6: "each counts down its `abilityCooldown`". The
     catapult's timer is now the `Ticks` inside `Shells`.
   - Line 641, step 6b: the same for the priest's `Heals`.
   (Line 502 uses the name only as history, which is fine.)

1.2 **Low. "Reading a level" (line 761) doesn't list `commands`**, the
reader this phase added (`Level.commands`). It also leaves out
`laterWave` and `firstWaveOf`, which `Game` and `Hud` use. The
`Definition` block above it does show the `commands` field.

1.3 **Low. The "valid level" rules don't say whether commands are
checked.** They aren't (see 7.1). A reader of STATE would assume the
"none listed twice" rule for units also covers commands.

1.4 **Low. The aim's lapse is described, but not the fact that it comes
back.** STATE (lines 95–98) says an unusable aim "counts as
`NotAiming`, so the board goes back to sending units without the aim
having to be cleared". That is accurate, but it leaves out that the
stored `Aiming` is still there and becomes live again (2.1). DECISIONS
("Phase 10: rally") says the aim "lapses", which a reader will take to
mean it is gone.

1.5 **Low. The fixture section doesn't say the fixture starts with no
command cooldowns** (`cooldowns = []`, in `Game.assaultUnderWay`), or
that every fixture unit starts `NotHurried`.

---

## 2. Modeling

2.1 **Medium. `Session.aim` keeps a stale `Aiming` that comes back.**
`Main.updatePlaying` clears the aim in only two places: on
`UseCommandAt` and on `RestartGame`. Everything else reads the aim
through `Hud.aimed aim game`, which turns it into `NotAiming` while
`Game.canCommand` is false. When `canCommand` becomes true again, the
old `Aiming Rally` is live again. Two ways this happens (worked out by
reading the code; no test covers either):

   - **Across waves.** On Reinforcements, the player clicks Rally during
     wave 1 and doesn't use it. Wave 1 ends, so the aim lapses and board
     clicks send units during the break. The player clicks "Start wave
     2": `startAssault` resets `cooldowns` to `[]`, the budget covers 15,
     and the aim comes back. The button reads "Cancel rally", and the
     next click on a lane tile becomes `UseCommandAt` instead of
     `DeployToLane`, spending 15.
   - **Within a wave.** The player aims, then spends the budget below 15
     with the deploy buttons (the aim lapses), then takes an order back
     with "−". The refund makes `canCommand` true again, and the aim
     comes back.

   The test "an aim that can no longer be used lapses" (`tests/MainTest.elm`)
   checks only the lapse, not what happens afterwards.

   This is the same "state that should be impossible" problem the
   project has removed elsewhere. Two possible fixes: clear `aim` in
   `update` whenever `Hud.aimed` would say `NotAiming` (for example,
   normalise it after every message, the way `recordVictory` runs after
   every message), or store nothing and decide again on each click.
   Either way, add a test with the wave case.

2.2 **Low. The type allows a unit's `ability` to disagree with its
`kind`.** A `Unit` has `kind : UnitKind` and `ability : AbilityState`
side by side. A footman with `Shells …`, or a catapult with
`NoTimedAbility`, can be written. `Shells` and `Heals` also carry a copy
of the kind's numbers (`Unit.Ranged` and `Unit.Healing`), which could
drift from `Unit.stats`. Only `Game` builds units, through
`abilityStateOf`, and `UnitAbilityTest` checks the result, so no rule
breaks today. The doc comment's promise ("keeps that case for life")
comes from discipline, not from the type. Store only the timer and read
the numbers from the kind, or make the per-kind state the only source.

2.3 **Low. `Battle.cooldowns : List ( Command, Ticks )` allows two entries
for the same command.** `canCommand` prevents this in play, and
`commandCooldown` takes the first entry. A custom type can't be a `Dict`
key, so this is a reasonable choice for now. With more commands, a
record with one field per command, or a function from `Command` to
`Ticks`, would make duplicates impossible.

2.4 **Low (already in OPEN-QUESTIONS).** A lookout's `Standing` still has
a `cooldown` it never uses, and the wave number is still a plain `Int`
(deferred to Phase 11).

2.5 **Low. `Hud.Aim` is part of `Session`'s state but lives in a view
module.** `Main` uses `Hud.aimed` and `Hud.inAssault` to make `update`
decisions: whether a click rallies, and whether Pause or a speed change
is applied. These are app rules rather than game rules, so the split
still holds. Still, a state type and its rule would sit better in their
own small module, as `UnitChoice` does, than in the side panel's view
module.

What is good here: `Progress` inside `Assault` removes the old
"stalled while planning" combination; `Ticks` makes a negative cooldown
impossible; and `Hurry`, `Effect` and `AbilityState` are custom types
with no Boolean flags.

---

## 3. Changes to checks since the last review (`fdcad6a..6a20a05`)

`review/` and the check tooling did not change. `git diff --stat
fdcad6a..HEAD -- review/ tools/ package.json .github` is empty, so no
rule, suppression or check command changed.

Test changes by commit. I read each diff.

- **`60ea5d0` ("stalled" in the status):** `Game.isStalled` was removed,
  and every test that called it now reads `Game.status`: OutcomeTest,
  WaveTest, ParArmyTest, UnitLimitTest, MainTest, and the helpers in
  LevelInPlayTest, FixtureTest, Support.Siege and Support.Invariants.
  Every old `Expect.equal Assault` now names `Running` or `Stalled`, so
  each is the same check or stronger. "Planning and finished games are
  never stalled" now expects `[Planning, Over Defeat]`, which is
  stronger. Invariants' `waitsForPlayer` lost its `_ ->` and now names
  every status. **Nothing was loosened.**
- **`89a6587` (`Ticks`):** about 16 test files were changed only to
  build values with `Ticks.fromInt` and read them with `Ticks.toInt`.
  The same numbers are checked. One check is now true by construction:
  in Support.Invariants, a standing tower's `Ticks.toInt cooldown >= 0`.
  The commit says it was kept, not removed, which is fine. **Watch
  this:** `Ticks.fromInt` silently turns a negative stat into 0. The
  "sensible numbers" tests (TowerTest, GateTest, PriestTest,
  CommandTest) check for `>= 1`, so a typo like `-40` still fails as 0,
  but only because those tests exist. **Nothing was loosened.**
- **`0152235` (`AbilityState`):** one PriestTest expectation changed
  from `[0, 0]` to `[Heals heal 0, NoTimedAbility]`. This is stronger,
  and the commit says so.
- **`c7c7e47`, `e09c42b`, `e30368d`:** the tests added (`Unit.all` and
  `Tower.all` follow `after`) are new. The `Hud` and `LevelSelect` split
  changed no test.
- **`86030cd` (briefings):** a new `BriefingTest` and one new MainTest
  test. No existing test changed.
- **`0bd04df`, `4dbf622`, `a9610df` (rally):** new RallyTest,
  CommandTest and MainTest tests ("rally in the HUD"), and new
  ParArmyTest tests. **Made stronger:** GameFuzzTest's level now offers
  every command and its random actions include `Use`; its first test's
  name and assertion grew to cover `Level.commands`. Support.Invariants
  uses commands during each wave and adds two invariants. The wave
  length in the all-levels fuzz is now `max ticksPerWave (sum of
  waits)`, which is never shorter than before.
- **`5bc5b45` (queue):** new TakeBackTest and MainTest tests. The fuzzers
  gained `TakeBack` actions.

**No test was removed, skipped or loosened.** Three notes on coverage:

3.1 **Low. The fuzzers' `TakeBack` always names the order that is
really at that place** (`takeBackAt` in Invariants, and the `apply` in
GameFuzzTest). So the "stale panel" refusal path, where the order
doesn't match, is never fuzzed. Only `TakeBackTest`'s single example
covers it. A fuzzed take-back with a random order would cover it.

3.2 **Low. "Naive armies still lose with rally used" was checked with
one greedy player.** `Support.Siege.RallyTheCrowd` rallies at every
chance, on the biggest crowd. DECISIONS' own table shows this player
does worse than not rallying on Heavy Bolts, The Gauntlet and The
Lookout. So the per-level "win on none" tests show that this strategy
fails, not that rally can't make a naive army win. They also drop units
to keep money for rallies, which weakens the naive army before it
rallies. The commit is honest about the player, and the Kill Zone
"really rallies" test is a good guard. Still, the owner should read
these tests as a lower bound, not proof.

3.3 **Low.** Nothing tests the stale-aim case in 2.1, the
readout-dependent stall timing in 5.2, or rally used while paused
(7.3).

---

## 4. The simulation and rendering split

4.1 **No `Game.*` module imports `Scene3d`, `WebGL`, `Browser` or
`Html`.** I grepped every `import` in `src/Game.elm` and
`src/Game/*.elm`. The new `Game.Command` and `Game.Ticks` import only
`Length` and each other.

4.2 **No game rule is in `Render.*`.** `Render.Rings.reach` and
`Render.Rings.hurried` only place meshes. `Render.Units` picks whether
to draw the hurry mark from `unit.hurry`, which is a display choice.
`Render.Shots` only converts `Ticks`. In `Main`, `aimRing` reads the
command's radius from `Command.stats` to draw it, and `rangeRings`
decides which rings to show (presentation). `Hud.commandButton` turns
ticks into seconds for the label. No game outcome is decided outside
`Game`.

4.3 **Low. The `NoRenderingInGame` rule's list of forbidden imports**
(`review/src/NoRenderingInGame.elm`, `forbiddenPrefixes`) has `Render`,
`Main`, `LevelInPlay` and `FrameReadout`, but not the two view modules
this phase created, `Hud` and `LevelSelect` (nor the Phase 9 modules
`UnitChoice` and `SavedProgress`). Today an import cycle would stop most
`Game.*` modules from importing `Hud`, because `Hud` imports them. But
`Game.World`, for example, is not imported by `Hud`, so it could import
`Hud` and get `Html` indirectly without the rule noticing. Adding names
to the list makes the rule stricter, so it is not "weakening a check",
but the owner should still approve it as a rule change.

4.4 **Low. A board click's meaning is decided in the event decoder, not
in `update`.** `Main.clickDecoder` captures the `session` as it was at
the last render, calls `boardClick`, and fails on purpose when the
click does nothing. Before this phase, the decision depended only on
the level, which never changes. Now it depends on the aim and the live
game (`canCommand`), so the handler holds a snapshot of state. In
practice the DOM re-renders every frame, so the snapshot is at most one
frame old. Still, a single `BoardClicked Tile` message, decided in
`update`, would be easier to test, would make the failing decoder
unnecessary, and is the usual Elm pattern. It would also make 2.1
easier to fix.

---

## 5. Game-loop safety

5.1 **These hold, and are tested.** `Game.Clock` has not changed since
the last review. `Clock.advance` clamps each delta to 0–250 ms, treats
NaN and negative values as 0 (`ClockTest`, fuzzed with `Fuzz.float`,
which includes NaN and infinities), and caps ticks at 5 per frame (10 at
2× speed), with a test for a 10-second frame. Hiding the tab pauses the
clock during the assault (`Main.updatePlaying`, `TabVisibilityChanged
Hidden`). That is tested in MainTest (lines 110–207, 290) and
MainProgramTest (line 281). `wantsAnimationFrames` is tested as a pure
function, which is the right approach because elm-program-test can't
simulate `Browser.Events`.

5.2 **Medium. How much game time passes during a stall depends on the
dev readout.** `Main.wantsAnimationFrames` asks for frames when the
status is `Assault Running` **or** the frame-time readout is shown. In
a stalled assault (`Assault Stalled`), frames therefore arrive only
while the readout is on, and each frame runs `Game.steps`. Those steps
still count down tower cooldowns (`fireTowers`), rally cooldowns
(`coolCommands`) and unit hurry. So:
   - with the readout hidden, Rally's "ready in 5 s" freezes. This is the
     player review's "Rally's cooldown freezes when the field is empty"
     finding, and this is its cause;
   - with the readout shown (the F key works in the hosted game too),
     the same stall lets every cooldown run out, so towers are ready the
     moment the player sends more units.

   The tower half of this existed before Phase 10. The existing
   ParArmyTest "stops when the assault stalls" even notes that towers
   are still cooling at the stall. But the outcome of a game should not
   depend on a debugging display. Two options: let `Game.status` report
   `Running` while any command cooldown is still counting down (frames
   then keep coming until it is ready), or skip `Game.steps` when the
   game is stalled and the readout is the only reason for frames. Either
   fix needs a test.

---

## 6. Draw calls

6.1 **Static geometry is merged.** The board tiles are merged into one
mesh per colour (`LevelInPlay`, built once per level, never in `view`).
Unchanged.

6.2 **Meshes are built outside `view`.** The new rings
(`Render.Rings.unitRing` and `markRing`, from one `ringMesh` function)
are top-level constants, built once and scaled and moved per use. Good.

6.3 **Caps.** Bolts are capped at `Game.maxShots` (32) and units on the
field at `Game.maxUnitsOnField` (200). **New this phase:** each hurried
unit adds one draw call (`Render.Units.unitEntity` now groups the body
with `Render.Rings.hurried`). The unit cap still bounds this, but the
worst case goes from about 4–5 to 5–6 draw calls per unit: 200 units,
all rallied, all hurt. I found no record in the commits or DECISIONS
that `tools/browser/stress.sh` was run again with rallied units. Rally's
1.5 m reach makes "all 200 hurried" unlikely, but it is worth one
stress run. Alternatively, draw the mark only when the camera is close,
or batch the marks.

---

## 7. Other findings

7.1 **Low. Commands aren't validated.** `Level.fromDefinition` reports
`UnitListedTwice` and `UnitLimitedTwice`, but there is no equivalent for
commands. `commands = [ Rally, Rally ]` is accepted, and
`Hud.viewCommands` would then draw two Rally buttons and repeat the
description line. Add a `CommandListedTwice` problem, to match the
units.

7.2 **Low. After the game is over, the queue still shows take-back
buttons.** `Hud.viewQueue` doesn't look at the status, and
`Game.waiting` still returns `battle.waiting` in `OverPhase`. A victory
with orders still waiting therefore shows "Queue: 3 × Footman −", and
the buttons do nothing (`takeBack` refuses in `OverPhase`). Hide the
queue, or disable the buttons, once the game is over.

7.3 **Low. Rally can be aimed and used while the game is paused.**
`AimCommand` and `UseCommandAt` don't check the clock. The player review
relied on this ("I used Pause to aim Rally"). It is probably the right
choice, since `deploy` and `takeBack` also work while paused, but
DECISIONS doesn't record it and no test pins it down. Record it as a
decision so it isn't "fixed" by accident later.

7.4 **Low. Rally can be bought with nobody in reach, including during a
stall.** `canCommand` doesn't look at the field. This is a design
choice, and RallyTest "it costs the same with nobody in reach" pins it.
The player review found it costly, and combined with 5.2 the cooldown
then freezes as well. The owner's call.

7.5 **Low. The between-waves status line still uses `Maybe.withDefault
False`** (`Hud.runningStatusText`). The case it covers can't happen. It
is already recorded as open in OPEN-QUESTIONS. I mention it only
because it moved from `Main` to `Hud` this phase, not because it is new.

7.6 **Low. A take-back removes the last bought unit of that kind from
`Game.bought` (`removeLast`)**, which may not be the order taken back.
Only counts per kind matter (`remaining`), so the result is correct. A
short comment saying why would help the next reader.

7.7 **Note, not a defect.** `Unit.after`, `Tower.after` and
`Command.after` force a decision when a new kind is added, but they
don't force the *right* one. The commit `e09c42b` says so: a new kind
given `Nothing` and linked from nowhere would still be left out. The
tests that pin each full list close that gap.

---

## What I verified, and how

- Read every source and test diff in `fdcad6a..6a20a05`, and all of
  `src/Main.elm`, `src/Hud.elm`, `src/Game/Command.elm`,
  `src/Game/Ticks.elm`, and the changed parts of `src/Game.elm`,
  `src/Game/Level.elm`, `src/Game/Unit.elm`, `src/Game/Tower.elm` and
  `src/Render/*.elm`.
- Grepped `src/Game*.elm` for forbidden imports, catch-all `_ ->`
  branches and `Maybe.withDefault`. There are no catch-alls on the
  game's types. Each remaining `withDefault` is a real default (for
  example, "no cooldown entry means ready"), apart from 7.5.
- Read every test-related commit message against its diff for
  rule 6 (no weakened checks) and the commit-message rule (name every
  changed test).
- I did **not** run `npm run check`, the browser runner or the stress
  test. Findings 2.1 and 5.2 come from reading the code, not from
  running it. A test for each should confirm them before they are fixed.

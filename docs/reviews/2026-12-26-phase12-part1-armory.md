# Independent review: Phase 12, part one: the armory

- Date: 2026-12-26
- Branch: `phase-12-armory`, at commit `eb68e0e`
- Range reviewed: `846f178..eb68e0e`. That is Phase 12 part one, and also
  the work merged since the last review: telemetry, the parallel CI, the
  rebuilt gate, the split into `Game.Battle`, `Game.Lane`, `Game.Levels`
  and `Session`, and pointing at towers by their tops.
- What I read: the state, simulation, campaign, save, armory and HUD code in
  full; most of `Render.*`; `docs/STATE.md`; and the diffs of `tests/`,
  `review/`, `tools/` and CI. I compared the mechanical renames in the tests
  by script, not line by line.
- What I ran:
  - `npm run check`: passed (1,413 game tests, 20 review-rule tests, and the
    build, format and tools steps).
  - In a separate copy of the repo, with its own dev server: `progress.mjs`
    passed, `levels.mjs` won 19 of 19 levels, and `layout.mjs` passed 36 of
    36 layouts on four levels.
  - Also in the copy: ten deliberate breakages (3.2) and a few throwaway
    tests, named where I use them.
- What I did not do: play the game by hand, run `touch.mjs`, look at the
  armory on a phone-sized screen, or measure frame times. No code was
  changed.

Severity: **High** (a bug players will hit, or a check weaker than it
claims), **Medium** (wrong in a rarer case, or a doc that misleads),
**Low** (tidy-up or design note).

## Summary

No High findings. The armory's rules are pure functions in `Game.Armory`
and `Game.Campaign`, a second step without a first can't be written, and no
existing check was weakened without a recorded reason.

Worth fixing before merge:

1. **Training can become invisible and stuck** if a later version inserts a
   level (Medium, 7.1). Part two retunes the campaign, so this could happen
   soon.
2. **Nine of the 28 upgrades change no number the player can see** (Medium,
   7.2).
3. **Five of ten deliberate breakages passed every quick test** (Medium,
   3.2). One would let the player lose a game between waves by opening the
   armory.
4. **`STATE.md` has mismatches**, mostly around the rebuilt gate and the new
   parts of saved progress (Medium, section 1).

---

## 1. STATE.md against the code

The `Model`, `Screen`, `Session` and `Effect` types and every `Msg`
constructor match the code, and so do the tables of what `update` does. The
mismatches:

**1.1 (Medium) The rebuilt gate is missing from the tick.** Line 730 says
steps 0 to 9 are `Battle.tick` "in this order". `Battle.tick` also runs
`rebuildGates`, after healing and before the towers fire. No step mentions
it. The bullets describing `Battle` list the field `broken` but never
explain it.

**1.2 (Medium) "No unit is ever past a standing gate (fuzz-tested)"** (line
630) is no longer true. On Crossroads a gate can be rebuilt behind units that
already went through; `GateTest` checks exactly that. The fuzz rule now says
no unit is *inside* a standing gate.

**1.3 (Low) "A fallen gate isn't drawn"** (line 254). A gate being rebuilt is
drawn as posts with an open gateway (`Render.Structures.entity`). The header
comment of `Render.Structures` has the same mistake.

**1.4 (Medium) `Progress` has two more fields.** Line 136 gives it as
`{ won, bests }`. It also has `reached` and `upgrades`. The same bullet
describes what `Campaign` holds inside without mentioning either. The later
sections on saving and the armory do cover them.

**1.5 (Low) Keep HP "from 30 to 150", in `Game.Level`** (line 576). Boiling
Oil went from 30 to 45 in this phase, so the lowest is now 40 (Drawing Fire),
and the levels live in `Game.Levels`. `OPEN-QUESTIONS.md` repeats the 30.

**1.6 (Low) Unit numbers.** Lines 194 to 196 say the game rules read
abilities through `Unit.ranged` and others. `Unit.ranged` and `Unit.healing`
are now for tests only; the battle reads the unit's own `AbilityState`.
Lines 212 and 786 say a ballista takes half the *kind's* maximum HP. It takes
half the struck unit's maximum, training included (`Battle.hitDamage`).

**1.7 (Low) Signatures and lists.**

- `Aim.inForce aim game` (line 112): the arguments are the other way round.
- `LevelInPlay.start level seed` (line 148): it takes the upgrades first.
- "Its two screens" (line 4): there are three, and `ArmoryScreen` is not
  named there.
- "Reading a level" (line 930) omits `gateRepair`, `firstLane`,
  `isLastWave` and `reserveDescription`.

## 2. Modeling

The core types are good. `Training` is `Untrained | OneStep | TwoSteps`, like
a discriminated union, so step two without step one can't exist. Renown is
calculated, not stored, so it can't be paid twice. The armory screen holds
only a random seed.

**2.1 (Low) An upgrade isn't tied to a unit that can use it.** `Change` in
`Game.Armory` is one union for all kinds. `MoreHealing` on a footman compiles,
would be described to the player, and would do nothing, because
`Unit.mapHeal` ignores other abilities. A good test (`ArmoryTest`, "every
upgrade makes its unit better at exactly the one thing it says") catches
this today.

**2.2 (Low) The upgrades are held twice.** `Game` and the `Battle` inside it
each store `upgrades`. Costs use the first and units entering the field use
the second, so they could disagree. Only `Battle.begin` sets the second,
and the fuzz invariants compare the units with the first. Passing the
upgrades into `Battle.tick` would remove the copy.

**2.3 (Low) A unit's ability is held twice.** `Unit.stats.ability` and
`Unit.ability` both carry the shell's or heal's numbers. They agree because
only `newUnit` sets them. The state could hold just the timer.

**2.4 (Low) The armory view loosens a strong type.** `ArmoryScreen.viewKind`
turns `Training` into a pair of `Maybe Choice`, which can say "second but not
first". It is local and harmless.

**2.5 (Low) Goals can be impossible.** `Level.fromDefinition` rejects goals
below 1, but accepts a budget goal larger than all the money the level ever
gives. `GoalTest` covers the built-in levels, so this matters only for
levels from elsewhere.

## 3. Changes to checks since `846f178`

**Verdict: nothing was weakened without a recorded reason.** No test is
skipped or marked `only` or `todo`. `review/` has only additions, there are
no suppressions, and `package.json`'s check commands are unchanged. I
compared test names between the two commits: apart from renames that follow
the module split, the only ones to disappear are the four retuned tests
below.

### Every change that matters

| Change | Effect |
| --- | --- |
| New rules `NoMissingTypeExpose`, `NoPrematureLetComputation`, `NoUncheckedLevel` (with four tests) | Stronger |
| Fuzz invariants: half the games have a trained army; each unit's numbers are checked | Stronger |
| Fuzz invariants: no gate both standing and broken; no unit inside a standing gate | Stronger |
| Fuzz invariant "a broken gate stood again" | **Loosened** for rebuilt gates only: when due, at full HP. Design change, recorded |
| `SpamTest`: rams at all seven trainings, on 5 seeds each | Stronger (the untrained test keeps its seeds) |
| New `GoalTest`, `ArmoryTest`, `ArmoryScreenTest`, `TelemetryTest` | Stronger |
| `PickingTest`: towers and gates pointed at by their tops, on every level | Stronger |
| `ParArmyTest`, Out of Reach, Shield Wall, Boiling Oil | Armies changed with the levels. Win thresholds are the same |
| `ParArmyTest`, the rally test | Now 5 shieldbearers, not 3. Same thresholds (0, and at least 15, of 20) |
| `Support.Fixtures` | The renamed test levels now have fixed goals (20 budget, 3 survivors) |
| CI: `npm run check` and the browser checks are split over machines | Same checks. A verdict job fails unless every part succeeded, and `deploy-guard.mjs` checks the split |
| `layout.mjs` doesn't draw the board while clicking through the HUD | Recorded. It now fails if the board isn't redrawn before its picture is taken |
| `progress.mjs` uses a fixed seed, and checks the armory | Recorded. It had failed by chance on about 1 seed in 55 |
| `touch.mjs` keeps tapping until a tower is described *and* a unit ordered | Follows the new pointing. Both are still required |

### Gaps

**3.1 (Low) The commit message misses changed test support.** `eb68e0e`
does not name `Support.Fixtures` (new goals) or `Support.Siege` (new way to
play a trained army). The project's rule is to name every test that changed.

**3.2 (Medium) Five of ten breakages went unnoticed.** I ran each against
the armory-related tests, then ran the survivors against every test except
`AllLevelsFuzzTest` and `ParArmyTest`. These five still passed:

- **Opening the armory between waves drops the game.** I changed the
  `BetweenWaves` branch of `OpenArmory` in `Main.updateModel` to open it. The
  only test tries it mid-assault. No button offers this today, so the guard
  is the only protection.
- **`Campaign.canTrainMore` ignoring second steps.** The button after a
  victory would vanish for a player who can afford only second steps.
- **The list's armory button always highlighted**, even with nothing
  affordable.
- **"Loud prayers" having no effect in battle.** `ArmoryTest`'s battle tests
  cover the other kinds of change, but not healing range.
- **A `?level=` test level ignoring training.** Dev server only.

The five that were caught: recording the wrong budget figure, showing the
wrong one at victory, keeping training the renown can't cover, and swapping
the goals in the save and in the HUD.

**3.3 (Low) `NoRenderingInGame` hasn't followed the new modules.** The rule
lists forbidden modules by name, and was extended when `Hud`, `LevelSelect`
and `LevelInPlay` appeared. `Session`, `BoardView`, `ArmoryScreen` and
`Telemetry` (a port module) are not listed. Nothing in `Game.*` imports them
today.

## 4. The simulation/rendering split

Clean. No `Game.*` module imports `Scene3d`, `WebGL`, `Browser` or `Html`.
I found no game rule in `Render.*` or `Main`:

- `ArmoryScreen` asks `Campaign.canTrain`, and `Campaign.train` checks again.
- `Main.recordVictory` passes on the numbers from `Game.savings` and
  `Game.survivors`; `Game.Campaign` decides what they earn.
- `Main` does decide that the armory opens only between games. That is
  navigation, not a battle rule.

`Game.Armory.describe` and `Unit.describe` produce player text inside
`Game.*`. That keeps the words in step with the numbers, and it is plain
strings, not HTML.

## 5. Game-loop safety

All in place and unchanged in behaviour:

- **Frame time is clamped** to 0–250 ms, including NaN and infinity
  (`Clock.accumulate`, fuzz-tested).
- **Ticks are capped** at 5 a frame, 10 at double speed; the rest is dropped
  (tested in `ClockTest` and `MainTest`).
- **Hiding the tab pauses the assault**, and frames then don't advance the
  game (tested in `MainTest` and `MainProgramTest`).
- **The armory asks for no animation frames**, like the list of levels.

As before, no unit test can exercise the real browser subscriptions.

## 6. Draw count

- Static tiles are merged into five meshes per level, built in
  `LevelInPlay.start`, never in `view`. Ring meshes and unit shapes are
  constants.
- Bolts are capped at 32 and units on the field at 200.
- Towers, gates and units are separate draw calls (3 or 4 each), on shared
  meshes. A gate being rebuilt still costs its three.
- The armory adds no 3D drawing.

**6.1 (Low)** The 200-unit stress figures predate this phase. Units now carry
their own numbers, which should cost next to nothing, but I did not measure
it and found no record that anyone has.

## 7. Anything else

**7.1 (Medium) Training can be stuck where the player can't reach it.** The
armory lists only `Campaign.knownKinds`: units offered on won and open
levels. `Campaign.restore` keeps all saved training without comparing it
with that list. If a new version inserts a level early in the campaign, the
levels after it lock again, so their units disappear from the armory while
their training still costs renown.

I confirmed it with a throwaway test: a save with every level but Kill Zone
won, and a trained priest. The armory then knows only footmen and rams, 3 of
18 renown stays spent on the priest, and no "Give up" button is shown for it.
It clears once the inserted level is won. Either treat trained kinds as
known, or give up hidden training on loading. A hand-edited save can also
arrive with units the player hasn't met.

**7.2 (Medium) Many upgrades show no effect.** `UnitText.summary`, used by
both the armory card and the HUD, gives HP, speed and keep damage, and a
priest's healing. A throwaway test found nine upgrades that leave that text
unchanged: Crowbars, Iron head, Long ropes, Grapples, Axes, Steel picks,
Heavy stones, Long arm and Drilled crew. The button says "+15 damage to
gates", but the player is never told the ram's gate damage was 30, so they
can't judge the choice. For the catapult, three of its four upgrades are
affected.

**7.3 (Low) Two budget figures at a victory.** The victory line shows
`Game.savings` (queued orders and unused waves included), while "Budget:" in
the same panel shows `Game.budget`. With orders still queued they differ, for
example "35 budget left" beside "Budget: 25". The goal is also worded as
"budget left", and nothing on screen says queued orders count.

**7.4 (Low) Renaming a level pays twice.** Renown counts every saved name,
including names no level has. If "The Approach" were renamed, its old win
would keep paying and winning the renamed level would pay again; a throwaway
test gave 2 renown for that one level. Paying for unknown names is
deliberate, so that nothing is taken away. It just means level names must
not change without converting old saves. `SavedProgress.kindKey` already
protects unit names this way; levels have no such key.

**7.5 (Low) The one-kind army table is out of date.** `OPEN-QUESTIONS.md`
says it was measured before Shield Wall's and Boiling Oil's keeps changed.
Rerun it before part two uses it. It also records that shieldbearers alone
win on eight levels with enough training. The roadmap's goal, that no
single kind wins, is openly deferred to part two.

**7.6 (Low) Winning events don't say what was earned.** `level.won`
(`Session.outcome`) carries only the level and wave. Adding budget left,
survivors and goals reached would show whether the targets are set well,
which is what part two needs to know.

**7.7 (Low) Stale comments.**

- `Game.Levels.all` says levels are written "with the `Level` constructor
  directly"; they use `Level.builtIn`.
- `Tower.ShareOfMaxHp`, `Battle.healUnits` and `Unit.Healing` still say
  "its kind's max HP", which training can now exceed.

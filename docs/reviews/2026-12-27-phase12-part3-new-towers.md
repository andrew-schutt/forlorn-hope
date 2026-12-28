# Review: Phase 12, part three (new towers, marking, levels 16–19)

- Date: 2026-12-27. Branch `phase-12-towers` at `6ed296a`, compared with
  `72ad97a`, where the last review ended. That range also holds the answers
  to part two's reviews (`12e0c94`), so they are covered here.
- For a reader who knows TypeScript, not Elm. No code was changed. Every
  experiment ran in a separate copy.

## In short

The structure is sound: the simulation and the drawing are still apart, the
game loop is safe, and no check configuration was touched. Four things
deserve attention before merging:

1. **The Marksman, the level "where marking decides", falls to footmen alone
   after one 3-renown upgrade** (7.1). The test that says "no single kind
   wins" only tries untrained armies.
2. **Switching the mark between two towers makes sappers strike far faster
   than they should** (7.2). Three shipped levels have the layout for it.
3. **On a touch screen, tapping a tower to read about it also changes the
   sappers' orders** (7.3).
4. **`STATE.md` misses the new `marked` field, half of `Targeting`, and what
   a click on a tower does** (section 1).

## What I ran

| Check | Result |
| --- | --- |
| `elm-test`, everything | 1639 passed, 0 failed (12 min, on a machine busy with other work) |
| Compile `--optimize`, elm-review, elm-format, review-rule tests (21), `vite build`, `tools/check.sh` | all clean |
| `layout.mjs` on the four new levels and The Last Keep, all 9 window sizes | 45 of 45 ok |
| The Marksman in Chrome on the GPU, cannon marked with the panel's button | played for 7.5 s; mark, ring, towers and panel drawn as described |

I did not run `levels.mjs`, `touch.mjs`, `stress.sh` or the weekly fuzz run.
I also made deliberate breaks in the code to see which tests notice (3.3).

## 1. STATE.md against the code

`Main.Msg`, `Session.Msg`, `LevelSelect.Msg` and `ArmoryScreen.Msg` are all
listed, and what the tables say `update` does is right apart from the rows
below. Mismatches:

1. **The `Game` record leaves out `marked`.** The code block lists seven
   fields; `State` in `src/Game.elm` has eight. `marked : Maybe TowerId`
   appears only in a bullet much further down.
2. **`type Targeting` shows three cases of seven.** `SpecialistsFirst`,
   `ThroughNearest { halfWidth }`, `Lob { radius, flightTicks, blindSpot }`
   and `JumpingFromNearest { jumps, reach }` are missing. The text under it
   says the taunt overrides `Nearest` and `MostHp`; it overrides all but
   `Everyone`.
3. **"Board clicks" doesn't mention marking.** It says a click that neither
   uses a command nor hits a lane becomes `PointAtTile`. In
   `BoardView.boardClick`, a click on a markable tower becomes `MarkTower`.
   The `PointAtTile` row of the message table has the same gap.
4. **Tick step 7 says a tower adds "one bolt, to the first target, however
   many it hit".** A storm spire adds one `Spark` per jump (up to five), a
   cannon's `Ball` is drawn to the end of its range, not to its target, and
   a mortar adds none until its shell lands. The comment on
   `Battle.fireTower` is wrong in the same way.
5. **"Only a crowd passes it on"** (the storm spire, step 7) is false at a
   bend. See 7.5.
6. **`Shot`** is described as going from a tower to a unit or from a catapult
   to its target, "both drawn the same way". A `Burst` goes nowhere, and there
   are now four looks.
7. **`UnitAction`** says a walking sapper stops for "the first standing tower
   beside its lane" with no word of the mark. (The tick steps have it right.)
8. **Chapters:** it still lists "The hard road", which is gone. The code has
   "Engines of war" and "The last lines".
9. **`Session.play`** is commented as "the game, and the board meshes"; it
   now holds the range ring meshes too. The `LevelInPlay` bullet is right.
10. **"Reading a game"** has no row for `shells` or `queue`. `queue` is
    explained in passing elsewhere.

Stale text outside STATE.md:

- `src/Game/Levels.elm`: The Watch is still "Level 18". It is level 22, and
  The Storm is also called level 18.
- `src/Game/Armory.elm`, `price`: "one less than the 57 the nineteen levels
  can pay" and "pays 19". Now 13 less than 69, and 23.
- `CLAUDE.md` calls both Phase 11's levels and the new ones "levels 16–19".
  Phase 11's are now 20–23.
- `src/Game.elm`: the comment on the `Game` type lists the functions that
  change a game and leaves out `markTower`.

## 2. Modeling

**Better than before.** `held : List HeldEntry` replaces a list of holding
roads and a separate list of held units, so a unit held at an open road can't
be written. `Aimed` (hit now, lob a shell, or hold fire) is a good internal
type: "hits" always has at least one unit. Each `Targeting` case carries only
its own numbers.

Still possible to write, though wrong:

1. **`Shot` with `look = Burst`** needs `from` and `to` to be the same point,
   which only a comment says. This is a job for a union: arrows, balls and
   sparks have two ends, a burst has one place. The roadmap already plans
   this for Phase 13. (Low.)
2. **`marked` can name a tower that has fallen.** The doc says so and
   `markedTower` filters it out. Tower ids are never reused, so it does no
   harm. `markedTower` also still answers after the game is over, and that
   does cause a bug (7.4). (Low.)
3. **`held` can list a road twice.** `hold` removes the old entry first, so it
   doesn't happen. (Low.)

There is no record with several `Maybe`s or booleans standing in for a state.

## 3. Changes to tests, fuzzers and checks

`review/`, `package.json`, `.github/`, `elm.json`, `tools/check.sh`,
`tools/quick-tests.sh`, `tools/ci/` and `tools/fuzz/` are **unchanged**. No
test was deleted or skipped, no ignore or suppression was added, and no fuzz
run count was lowered.

### 3.1 Every change to an existing test

| File | Change | Verdict |
| --- | --- | --- |
| `Support/Invariants` | Random marks added, a shell invariant added, random-game type gains `marks` | Stronger |
| `Support/Invariants`, "a mustered unit entered the field without a charge" | The count (field grows by no more than were queued) was **replaced** by a check on road and kind | **Mixed, see 3.2** |
| `AllLevelsFuzzTest`, `MainTest` | 19 levels became 23 | Follows the design |
| `ArmoryTest` | "costs **one** less than the campaign can pay" became "**13** less" | Follows the design, but see below |
| `CampaignTest` | Renown left 15, 18 became 19, 22 | Follows the design |
| `LevelTest` | "The hard road" became "Engines of war" | Follows the design. "The last lines" is never looked up |
| `TowerTest` | Lists gain four kinds | Follows the design |
| `CauldronTest`, `CombatTest`, `FixtureTest`, `OutcomeTest` | Fixtures name a shot's `look` | Neutral |
| `HoldHudTest` | New label for Charge; new tests | Stronger |
| `EntriesTest` | Least gap 15 cm became 20 cm; front rank 0.58 became 0.68 m; new tests | Stronger |
| `HoldTest`, `GoalTest`, `ParArmyTest` | Only additions | Stronger |
| `Support/LongGames` | Comment only | Neutral |
| `layout.mjs`, `touch.mjs`, `stress-last-keep.js` | Hold every road, mark by tapping, 32 rams held | Stronger |

`ArmoryTest`'s old number was a design rule: a perfect campaign almost buys
everything. At 13 to spare it no longer guards anything. The commit names the
change, and OPEN-QUESTIONS records that choices run out sooner, so this is
disclosed, not hidden.

### 3.2 One invariant is not strictly stronger

Commit `12e0c94` lists the mustered-unit rule under "Stronger". The new form
catches a wrong road or kind, which the old one missed. But it dropped the
count: two rams entering when one was queued now passes. Keep both. (Low.)

### 3.3 New tests that miss what they claim

I broke the code on purpose and ran every test file except the fuzz, par-army,
goal, spam, combination and long-game ones. Three of twelve breaks were
caught there. A fourth, a sapper walking through a gate on its way to the
mark, was caught by the fuzz tests when I ran those too. These eight were
**not** caught. Only the first was also tried against the slow test files, so
one of those may notice some of the others:

| Break | Why it matters |
| --- | --- |
| The mortar ignores shieldbearers. **I also ran this one against `CombinationTest`, `ParArmyTest`, `GoalTest` and both fuzz files: still not caught** | DECISIONS says "the taunt works on all four". It is tested for three |
| A shell vanishes when its mortar falls | STATE and `landShells` both promise the opposite |
| The sniper shoots specialists at any distance | Its 6 m reach is the level's design |
| The cannon's ball is twice as wide | No test pins who it narrowly misses |
| A spark that jumps shows only its first leg | The player can't see who was hit |
| `MarkTower` no longer sets the hovered tile | STATE promises it for touch screens |
| `canMark` ignores that the game is over | |
| The mortar's inner ring is drawn at full range | `RingsTest` counts rings, not their size |

`MarkHudTest`'s first test says "one on the road still sends a unit", but it
turns whatever the click gives into the expected value
(`Maybe.map (always (MarkTower first))`). It would pass if clicking the road
marked a tower. Compare with `DeployToLane` instead. (Medium, as a group.)

## 4. Simulation and rendering

**Clean.** No `Game.*` module imports `Scene3d`, `WebGL`, `Browser` or
`Html`, and `NoRenderingInGame` still enforces it. The rules for marking,
shells and targeting are all in `Game` and `Game.Battle`. `BoardView` and
`Hud` ask `Game.canMark` and `Game.markable`; the panel's button only decides
which tower comes next in the list.

The 0.5 m rim around the board is now written out three times:
`Render.Rings.rim`, `margin` in `Render.Board.groundMesh`, and four corners in
`Render.Camera`. If one changes, rings stop at the wrong edge and `RingsTest`,
which has its own copy, still passes. Share one constant. (Low.)

## 5. Game-loop safety

**Unchanged and sound.** `Game.Clock` clamps each frame to 250 ms and runs at
most 5 ticks, or 10 at 2× speed. Hiding the tab pauses during an assault.
All of it is tested (`ClockTest`, `MainTest`). A shell in the air keeps an
assault from counting as stalled, so frames keep coming until it lands; that
is tested too.

**Cost of the new rule.** With 200 units on The Last Keep, in Node, CPU time
per tick:

| Units | Before | Now |
| --- | --- | --- |
| Rams | about 0.6 ms | about 0.65 ms |
| Sappers | about 2.1 ms | about 3.0 ms |

Fine at 60 fps, even at two ticks a frame. But the extra work is spent when
nothing is marked: `markedAhead` lists every tower beside the road for every
sapper, every tick, and only then looks for the mark. Returning early on
`Nothing` would remove it. `stress.sh` only ever sends rams, so it can't see
this. (Low.)

## 6. Draw count

- Board tiles are still merged, one mesh per colour. Range rings are built
  once per level in `LevelInPlay.start`, never in `view`, one draw call each.
- Shots are capped at 32. Shells have no cap of their own, but a mortar's
  shell flies 45 ticks and its reload is at least 120, so there is never more
  than one per mortar, and the fuzz tests check that. Each is two draw calls.
- One spire shot uses up to five of the 32 places, so several spires firing
  together can push other towers' bolts off the screen early. Only the
  picture suffers. (Low.)
- The stress check runs on The Last Keep, which has none of the new towers, so
  no performance run has drawn a spark, ball, shell or burst. (Low.)

## 7. Anything else

### 7.1 One cheap upgrade beats The Marksman without its lesson (high)

`CombinationTest` says "no single kind ... wins on any of 20 seeds", but only
with untrained units. I ran every kind with every training, as many as the
budget buys, on seeds 1 to 10:

| Level | One kind alone that wins at least 8 of 10 |
| --- | --- |
| The Marksman | 28 footmen, or shieldbearers alone, with only the first upgrade of step one (3 renown): 10 of 10. Scouts alone, the same: 10 of 10 |
| Down the Barrel | Shieldbearers alone, same single upgrade: 10 of 10. Sappers alone, two steps: 8 or 10 of 10 |
| Falling Fire | Shieldbearers alone, two steps: 10 of 10 |
| The Storm | none |

Plain wins have paid 18 renown by The Marksman, so nearly every player will
have such an upgrade. For them marking the cannon decides nothing, though
DECISIONS says it "decides the level". The roadmap asks for no winning army of
one kind "at any upgrade level" (Phase 12, item 3), and `SpamTest` already
tries every training, but only for rams.

The retune is part four's job, so this could wait, but it should be written
down: OPEN-QUESTIONS lists what these levels leave for the retune and doesn't
mention it. At the least, say so there, and say in the test's name that the
armies are untrained.

### 7.2 Switching the mark resets a sapper's wait (medium)

`Battle.nextStop` always starts sapping with a cooldown of zero, and a sapper
that changes tower goes through it. So each change of mark lands a blow at
once. Where two towers face each other across a road, both have the same
stopping place, and the player can switch between them.

One sapper against two such towers, 200 HP in all:

| Mark | Ticks to destroy both |
| --- | --- |
| Left alone | 182 |
| Switched every 10 ticks (6 clicks a second) | 62 |
| Switched every tick | 8 |

The Reserve, The Watch and The Last Keep have such pairs (nine in all,
counting every place a later wave or a reserve can put a tower, so not all
stand in one game). The gain is for every sapper at the spot at once. Carry the
old cooldown over when a sapper changes tower without walking.

### 7.3 Tapping a tower to read about it gives an order (medium)

A phone has no hover, so tapping a tower is how its description and range are
shown. On a level with sappers that tap now also marks it, and a second tap
takes the mark off. Looking at another tower mid-battle therefore sends
sappers away from the one they were working on. Nothing lets a touch player
look without ordering. Options: mark only from the panel's button on touch
screens, or let the first tap describe and a second one mark.

### 7.4 After the game, the panel still says "click to let it be" (low)

Once the game is over, pointing at the marked tower shows "Your sappers go for
it; click to let it be." The click does nothing (`canMark` is false), and the
red arrow stays. I reproduced it on The Marksman after a defeat.
`Hud.hoverText` checks `markedTower` before `canMark`.

### 7.5 A marching column does pass sparks on, at bends (low)

`Tower.elm`, STATE and DECISIONS say units marching in line, 0.75 m apart, are
too far apart for a 0.7 m jump. That is measured along the road. Round a corner
the straight-line gap shrinks to as little as 0.53 m. On The Marksman, with
only the spire standing, a column in perfect order loses two units' worth, not
one, at its first bend. `EnginesTest` tries only the straight. The effect is
small and may be welcome, but the docs shouldn't rule it out.

### 7.6 The panel's tower numbers mean nothing on the board (low)

The button reads "Cannon 4", but no tower on the board has a number. The count
is over standing towers only, so when an earlier one falls the same marked
cannon becomes "Cannon 3". The red arrow is what really tells the player. The
kind alone, or a number that stays put, would be clearer.

### 7.7 The quick check is now far from quick (low)

`tools/quick-tests.sh` runs every file but three slow ones. The new
`CombinationTest` isn't among those three and took 84 s by itself here, on a
busy machine. CLAUDE.md still promises "about 5 s". DECISIONS leaves the
change to the owner, rightly, but written before this file made it worse.

### 7.8 One commit was red (low)

`14b9c4a` made 23 levels while `MainTest` still expected 19; `663475b` fixed
it two commits later. The project's rule is to commit after each green step.

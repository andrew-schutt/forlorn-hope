# Independent review: Phase 11, campaign depth

- Date: 2026-12-25
- Branch: `phase-11`, at commit `2daf629`
- Range reviewed: `git log 6a20a05..2daf629` (the Phase 10 review fixes,
  phone and tablet support, and Phase 11)
- What I read: `src/` (the drawing modules `Render.Units` and
  `Render.Picking` only in part), `docs/STATE.md`, and the git history and
  diffs for `tests/`, `review/`, `tools/` and CI.
- What I ran, all in a separate copy of the repo:
  - `npm run check`: passed (1187 game tests, 16 review-rule tests, and
    the build, format and tools steps).
  - 13 deliberate breakages, each against the quick test set: all 13 were
    caught (section 7.1).
  - Three small throwaway tests, named where I use them.
- What I did not do: play the game, run any browser script
  (`levels.mjs`, `layout.mjs`, `touch.mjs`, the stress run), or measure
  frame times. No code was changed.

Severity labels: **High** (a bug a player will hit, or a check that is
weaker than it claims), **Medium** (wrong behaviour in a rarer case, or a
doc that misleads), **Low** (tidy-up or design note).

---

## Summary

No High findings. The new rules (the reserve, crossing roads, best
results) are pure functions in `Game.*`, and every breakage I tried in
them was caught by a test. The simulation/rendering split holds, and the
game-loop guards are intact.

Worth fixing before merge:

1. **`docs/STATE.md` has fallen behind** (Medium, 1.1–1.4). It says some
   board clicks produce no message, which is false; it says every game
   uses seed 2026, which is false; and its keep HP and budget figures are
   wrong for many levels.
2. **The level list can say "20 of 19 won"** and then hide the "Every
   level won" line (Low, 7.2). This is older than this phase and needs an
   unusual save.
3. **The worst case for draw calls has moved** to The Last Keep, at
   roughly 100 before any units, and has not been measured as such (Low,
   6.2).

One owner-visible design point: "budget left" does not mean the same
thing in every win (7.3).

---

## 1. STATE.md against the code

The `Model`, `Session`, `Screen`, `Flags` and `Effect` types, all 20 `Msg`
constructors, the game's phases and the order of a tick match the code,
apart from the following.

**1.1 (Medium) Board clicks.** Lines 322–324 say a click that neither
sends a unit nor uses a command "produces **no message at all**, because
the event decoder fails on purpose". Since the phone work, the click
decoder in `src/Main.elm` (line 784) falls back to `PointAtTile tile`. That
is how a tap shows a tower's description. STATE's own `Msg` table
(line 288) says so, so the document contradicts itself. The working note
in `CLAUDE.md` (lines 107–108) about off-lane clicks rests on the same old
behaviour.

**1.2 (Medium) The random seed.** Line 146 says the game "is still
deterministic from seed 2026". `main.js` now passes a random seed on each
visit; 2026 is only the fallback, and what test levels use. The flags
paragraph has it right.

**1.3 (Medium) Keep HP.** The list at line 508 is out of date. The code
has:

| Level | Keep HP | | Level | Keep HP |
| --- | --- | --- | --- | --- |
| The Approach | 50 | | Boiling Oil | 30 |
| Two Roads | 120 | | Tar Road | 45 |
| The Long Way | 120 | | The Lookout | 60 |
| Kill Zone | 90 | | The Gauntlet | 60 |
| The Gatehouse | 60 | | Reinforcements | 120 |
| Drawing Fire | 40 | | Crossroads | 100 |
| Shield Wall | 40 | | The Reserve | 140 |
| Sappers' Road | 60 | | The Watch | 110 |
| Out of Reach | 60 | | The Last Keep | 150 |
| Heavy Bolts | 70 | | | |

Wrong in STATE: Kill Zone, The Gatehouse, Shield Wall, Heavy Bolts and
Boiling Oil. Missing: the last four levels. Pointing at `Game.Level`
instead of copying the numbers would stop this recurring.

**1.4 (Medium) Budgets.** Line 419 gives the range as 100 to 250. Kill
Zone starts with 330; Crossroads and The Watch with 280. The
example of a level with waves names only Reinforcements; The Reserve
(170, then 200) and The Last Keep (180, then 200) have them too.

**1.5 (Low) When an aim counts.** Line 106 lists "no assault, too dear,
cooling down" as the reasons an aimed command stops counting. There is a
fourth: no units on the field (`Game.canCommand`). The doc comment on
`Hud.aimed` omits it too. The same passage says the aim need not be
cleared; `Main.dropLapsedAim` now does clear it.

**1.6 (Low) `RegroupPhase`.** The prose at line 437 does not mention
`struckKeep` and `answered`, though the type block above it shows them.

**1.7 (Low) "Reading a level".** The list at line 842 omits `commands`
(also reported last time, item 1.2) and newer readers such as
`laterWave`, `firstWaveOf` and `waveAfter`.

**1.8 (Low) Other stale lines.**

- Line 249 gives The Gatehouse's 25 draw calls as the example; it is no
  longer near the worst case (6.2).
- Line 88 calls 1280 × 720 the smallest window supported, as does the
  comment on `Render.Layout.smallestWindow`. Phones are smaller.
- `CLAUDE.md` says Phases 11–13 are not started.

## 2. Modeling

This improved. Hit points (`Game.Hp`), lanes, and wave numbers are now
opaque types: like a TypeScript class with a private constructor, other
modules can't build an invalid one. I found no record whose booleans or
optional fields together encode a hidden state. (`UnitLimits` has seven
optional numbers, but they are independent.)

What remains is all Low:

**2.1 Reserve towers are keyed by lane name.** `ReserveTower.tiles`
(`src/Game/Level.elm`, line 207) is a list of `(lane name, tile)` pairs.
That allows a lane to be missing, listed twice, or misspelled, so three
validation errors exist to catch those. The built-in levels skip that
validation when built and rely on a test to run it. If a bad name got
through, `Level.arriving` would silently place no tower. Holding the
reserve tile on the lane itself would remove all three errors.

**2.2 Ids are stored twice.** Towers and gates live in a dictionary keyed
by id, and each also holds its own id, so the two could disagree.
`Support.Invariants` checks in fuzzed games that ids are unique and that a
tower keeps its id, but nothing compares the key with the id inside.

**2.3 A unit can hold the id of a gate that has gone.** Every reader must
handle "not found". `DECISIONS.md` records this as accepted.

**2.4 Best results sit beside the wins, not in them.** `Campaign.bests` is
a separate dictionary, so a best for an unwon level can be represented.
`recordBest` and `restore` both guard against it, and removing the guard in
`restore` failed a test.

## 3. Changes to checks since `6a20a05`

**Verdict: nothing was weakened without a recorded reason.** No test is
skipped or marked `only` or `todo`. Between the two commits, plain tests in the source went from
651 to 734 and fuzz tests from 42 to 47. No fixed fuzz run count and
no distribution check was lowered. `review/suppressed`, `review/elm.json` and
`package.json` did not change.

### Review rules, scripts and CI

| Change | Effect |
| --- | --- |
| New rule `NoCatchAllInGame`, with 7 tests | Stronger |
| `NoRenderingInGame` also forbids importing `Hud` and `LevelSelect` | Stronger |
| `tools/check.sh` also tests the browser helper and compiles the army search | Stronger |
| Balance report fails if a level is missing | Stronger |
| `progress.mjs` checks more | Stronger |
| CI: `desktop-only.mjs` removed, `touch.mjs` added | Replaced; the feature it checked is gone. Owner approved 2026-12-20 |
| `layout.mjs`: four phone sizes added, where the HUD may scroll; Start assault must be in view at 1280 × 720 and up | Desktop rules unchanged |

### Tests removed, reversed or loosened

| Test | What changed | Reason |
| --- | --- | --- |
| `LevelTest`, "a unit limited twice" | Removed | The new `UnitLimits` type makes it impossible. Recorded |
| `OutcomeTest`, ram against the keep | Reversed: a ram now hits no harder than a footman | Design change |
| `LevelTest`, lanes must start on the spawn edge | Loosened: any board edge | Design change (new layouts) |
| `LevelTest`, lanes may not share tiles | Loosened: they may cross | Design change |
| `GameFuzzTest`, the fuzz level | Keep HP 120 → 80; required distribution unchanged | Owner approved 2026-12-24 |
| `ParArmyTest`, Two Roads | Winning army is now 24 footmen (was 4 rams and 8 footmen); "a split wins none" replaced by two stronger tests | Level retuned |
| `ParArmyTest`, Kill Zone | Footman limit 20 → 18; "one ram fewer loses" added | Level retuned |
| `ParArmyTest`, rally | Moved from a Kill Zone copy to Boiling Oil; same thresholds | Recorded |
| `TakeBackTest`, `UnitLimitTest`, `WaveTest`, `MainTest`, `MainProgramTest` | Setups, budgets or label text changed to fit the new levels | Follows the design |
| `TowerTest`, `FixtureTest`, `GateTest` | Comparisons now ignore the id | Ids are new; `Invariants` checks they are unique |

Ram limits were dropped from Two Roads, The Long Way, The Gatehouse and
Shield Wall. `SpamTest` now also asserts that Kill Zone and Boiling Oil
still need theirs and that no other level limits rams.

### Gaps

**3.1 (Low) The dedicated wave fuzz levels have no reserve.** Both
`GameFuzzTest` (line 205) and `tools/fuzz/LongFuzzTest.elm` (line 124) set
`reserve = []`. Reserves are fuzzed only through the shipped levels The
Reserve and The Last Keep. I measured what those random games do in 2000 runs each:
the reserve would answer one road in 26% and 35% of them, and every road
in the rest. So both paths are exercised, but giving the wave level a
reserve would be cheap.

**3.2 (Low) The Watch's "no single kind wins" test tries each road, but
not a split.** Crossroads' test tries the split as well. I ran the missing case
(each kind, split over both roads, 20 seeds): none ever wins. The level is
fine; the test could say so.

**3.3 (Low) Two tests expect exactly `[ 20, 0 ]` wins**
(`ParArmyTest.elm`, lines 427 and 563). A harmless balance change that
wins 19 of 20 would fail them. Thresholds, as used elsewhere in that file,
would be steadier.

**3.4 (Low) `DECISIONS.md` contradicts itself on ram limits.** Lines 1088
and 1099 say they stay; a later entry removes most of them. A short
"superseded" note on the older lines would help.

## 4. The simulation/rendering split

Clean. I searched `src/Game.elm` and `src/Game/` for imports of `Scene3d`,
`WebGL`, `Browser`, `Html`, `Svg`, `VirtualDom`, `Render`, `Main` and
`Hud`, and found none. elm-review enforces most of this and passed.

I found no game rule in `Main` or in the `Render.*` code I read. Which road the reserve
answers is decided in `Game.readPlayer`; the HUD only prints it. `Main`
passes the victory's numbers to `Campaign.recordBest`, which decides what
to keep.

## 5. Game-loop safety

All in place, and tested:

- **Frame time is clamped** to 0–250 ms (`Game.Clock`). NaN, infinite and
  negative values are handled.
- **Ticks per frame are capped** at 5, or 10 at double speed; the
  remainder is dropped. Removing the cap failed three tests.
- **Hiding the tab pauses the assault.** Removing that failed three tests.
- **A stalled assault stops asking for frames.** Widening the condition
  failed two tests.

As before, elm-program-test can't exercise the real browser subscription,
so that last piece of wiring is not covered by an automated unit test.

## 6. Draw count

**6.1 What is good.** The board is merged into five meshes, built once when
a level starts, not in `view`. Range-ring meshes are constants. Shots are
capped at 32 and units on the field at 200; removing the unit cap failed a
test.

**6.2 (Low) The Last Keep is the new worst case.** With under ten units
sent, its reserve answers all three roads, giving 23 towers. By
my count from the code (not measured), that is about 69 draw calls for
towers, 23 for range rings during the break, and a few for the keep, gate
and board: roughly 100 before units. Units still dominate at 3–4 each. I
would run the stress check on this level, and close the item already open
in `DECISIONS.md` (200 units, all hurried by a rally) at the same time.

## 7. Anything else

**7.1 Deliberate breakages.** All 13 were caught:

- Reserve and waves: keep damage forgotten between waves; ties going to
  the later road; answering when nothing is in reserve; towers keeping
  their cooldown over the break; the HUD naming the wrong road.
- Saved progress: bests kept for unwon levels; negative numbers accepted.
- Loop: no tick cap; no pause on a hidden tab; frames requested while
  stalled.
- Other: no unit cap; the camera ignoring reserve towers; a tap that no
  longer points at a tower.

**7.2 (Low) The won count can be wrong.** `LevelSelect.elm` (lines 41 and
136) counts `Campaign.wonNames`. That includes saved wins that don't count
yet: later levels whose predecessors aren't won, and names no level has.
A throwaway test confirmed two cases:

- All 19 levels won plus one unknown name gives a count of 20. The screen
  would say "20 of 19 won", and the "Every level won" line, which needs
  the two numbers to be equal, would not appear.
- A save holding only Two Roads and Kill Zone gives "2 of 19 won", though
  neither shows as won.

A player would need a renamed, removed or newly inserted level, or an
edited save. This predates the phase. The fix is to
count levels whose standing is `Won`, with a regression test.

**7.3 (Low, for the owner) What "budget left" measures.** From reading the
code:

- Units still queued at the moment of victory were paid for, but their
  cost is not returned, so it lowers "budget left".
- On a level with waves, a win in wave 1 is scored without wave 2's money,
  so an earlier win can score lower than a later one.
- "Best: X budget left, Y alive" keeps each number's own best. The two
  may come from different games, so the line can describe a result nobody
  achieved. The code comment says this is intended; the screen doesn't.

**7.4 (Low) Saved results and older copies.** The save format gained
`best` but is still version 1. An older copy of the page, such as a tab
left open across a deploy, would read the save, ignore `best`, and drop it
the next time it saves. Two open tabs also overwrite each other, as before.

**7.5 (Low) Stale comment.** `Game.healUnits` (line 1829) says finding a
point on a lane "rebuilds the lane's path, too slow to repeat". Lane paths
are now worked out once, in the groundwork step.

**7.6 (Low) `touch.mjs` covers one level.** It plays only Two Roads. The
new layouts, with crossings and three roads, are the ones where a tap is
most likely to miss on a small screen.

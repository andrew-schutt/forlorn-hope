# Independent review: Phase 8, "See the battle"

- Date: 2026-12-13
- Branch: `phase-8-see-the-battle`, at `66a589c`
- Range reviewed: `d085180..66a589c` (12 commits: the Phase 7 review fixes,
  the Phase 7 player review, the Kill Zone retune, the CI change, and the
  Phase 8 work: layout check, side panel and fitted camera, high DPI, range
  rings, health bars, unit shapes, docs)
- Written for a reader who knows TypeScript but not Elm.

## How this was checked

- Read the code, not the docs first: `src/Main.elm` in full,
  `src/Game/Clock.elm`, `src/LevelInPlay.elm`, every new or changed
  `src/Render/*` module (`Bars`, `Rings`, `Layout`, `Camera`, `Units`,
  `Structures`, `Shots`, the overlay parts of `Board`), and the changed
  parts of `src/Game/Level.elm`. Then compared `docs/STATE.md` line by line
  against them.
- Read the full diff of every test, fuzzer, CI workflow and tool script in
  the range (`git diff d085180..HEAD`), and the commit messages.
- Checked elm-3d-scene 1.1.0's source in `~/.elm` to confirm that
  `Scene3d.quad`, `block` and `cylinder` reuse shared meshes (they do: e.g.
  `quadVertices` is one constant mesh placed by a matrix) and draw no shadow.
- Recomputed the unit colour check myself (a short Python copy of
  `Render.UnitsTest`'s maths) to see what it leaves out (finding 7.4).
- Ran `elm make --optimize` (passes), `tools/quick-tests.sh` (728 tests,
  all pass) and `elm-format --validate` on `src` and `tests` (clean).
  `npm run check:quick` itself failed at elm-review, but only because a
  balance run started by someone else was in progress and had copied
  `tools/balance/BalanceReport.elm` into `tests/` (see 7.8). I did not run
  the full `npm run check`, the browser scripts or the stress test, so the
  in-browser claims in `DECISIONS.md` (75 layouts, 15 levels won, 16.7 ms
  under stress) are the author's, not verified here.
- No code was changed.

Severity: **High** = wrong behaviour or a check that no longer guards what
it claims; **Medium** = a real gap worth fixing this phase; **Low** = tidy-up
or a note for later.

---

## 1. STATE.md vs reality

`docs/STATE.md` is accurate for this phase. I checked every field of
`Model`, `Screen`, `Session` and `Flags`, all 14 `Msg` constructors, and
each row of the message table against `updateModel`/`updateSession`, plus
the `Clock` section against `Game/Clock.elm`. All match, including the
subtle ones: a tab-hidden pause doesn't overwrite a player's pause
(`Clock.pause` keeps the first reason), `ChangeSpeed` is shown paused or
not, `RestartGame` keeps the speed but drops the pause, `WindowResized` is
the only message besides `ChooseLevel` that does anything on the list of
levels, and no `Cmd` is ever produced.

Mismatches and omissions, all minor:

1.1 **Low. A resize leaves a stale hovered tile.** The `WindowResized` row
says "the canvas, the camera and mouse picking follow it at the next draw".
True, but `Session.hoveredTile` is not re-picked: after a resize the camera
moves, so the yellow highlight, the hover line in the HUD, the white
lookout outlines and (in battle) the hovered tower's range ring stay on the
tile that *was* under the mouse until the mouse moves again. Harmless, but
STATE should say it (or `update` could clear `hoveredTile` on resize).

1.2 **Low. Health bars "from the assault on".** STATE and the comment on
`Main.battleEntities` say bars are drawn "from the assault on". The code
draws them in every status (`battleEntities`'s `_ ->` branch), which in
practice means: during the assault, *between waves* (damaged towers and
gates carry over, so their bars show while the player plans wave 2), and
after the end. That is sensible, but "between waves too" is worth saying
explicitly, since planning wave 1 shows none and planning wave 2 may show
several.

1.3 **Low. `Main.Ring` isn't described.** `Main` now exposes a `Ring`
record (`{ tile, kind, radius }`) for `rangeRings`. STATE describes
`rangeRings` but not that `radius` is copied from `kind`'s stats (see 2.3).

No mismatch in the `Game` sections: the only game-code change in the range
is Kill Zone's level data (`Game/Level.elm`), and STATE's level numbers
(keep HP, budgets) still match.

## 2. Modeling

Phase 8 added little state, and what it added is sound: `window` and
`pixelRatio` are plain values every screen needs, and `Session` stays the
only place for play-only state. Points:

2.1 **Low. Carried over and still open: the Phase 7 deferrals.**
`OPEN-QUESTIONS.md` ("Deferred from the Phase 7 review") said the wave
indexing in `Main.runningStatusText` (`List.drop (next - 2)`) and
`Main.viewDefenders` (`firstWave`) should get one source in `Game.Level`,
and called it "natural to do in Phase 8, which reworks the HUD". Phase 8
reworked the HUD layout but left both as they were. The indexing is
correct today (wave N's towers are `Level.waves` index N − 2), but it is
still game knowledge worked out in `Main`. Same for "stalled" being a
`Bool` beside `Status` that `Main.wantsAnimationFrames` and
`runningStatusText` combine by hand. Not a regression; just note that the
"natural" moment passed.

2.2 **Low. `Unit.abilityCooldown` exists for kinds without an ability**
(deferred in Phase 7, unchanged).

2.3 **Low. `Main.Ring.radius` duplicates `kind`.** `rangeRings` always sets
`radius = (Tower.stats kind).range`, so a `Ring` whose radius disagrees with
its kind can be built. It is view data built in one place, so the risk is
small; `Render.Rings` could read the range from the kind itself and the
record could drop `radius`.

2.4 **Low. `Render.Bars.Bar.fraction` is a bare `Float`** meant to be 0–1.
`bars` clamps it, so only a hand-built `Bar` could be out of range. Fine
as is.

No new impossible state in `Game`.

## 3. Weakened checks (since `d085180`)

Every change to tests, fuzzers, CI and tools in the range:

| Where | Change | Verdict |
| --- | --- | --- |
| `review/` | No change. `review/suppressed/` is empty. `ReviewConfig.elm` unchanged | OK |
| `package.json`, `tools/check.sh`, `tools/quick-tests.sh` | No change | OK |
| `.github/workflows/check.yml` (`d6d2465`) | **Narrowed:** the "every level won" job now runs only for pull requests into `main`, pushes to `main` and manual runs, not on every push | Owner's choice, recorded in DECISIONS prose. **But it is missing from the "Check changes approved by the owner" table**, whose preamble says "every change to them is listed here" (see 3.1) |
| `.github/workflows/long-fuzz.yml`, `tools/fuzz/run.sh` (`dca8aff`) | The `runs` input passes through an env var; `run.sh` rejects anything but a positive whole number | Tightening (security) |
| `tools/fuzz/LongFuzzTest.elm` (`dca8aff`) | Adds "sieges built as meant" and "wave level built as meant" guards, and 300 games each on the wave levels | Additions only |
| `tests/Game/ParArmyTest.elm` (`257500e`) | Kill Zone's "loses" army: 24 footmen split → 20 footmen split | Design change (footmen are now limited to 20, so 24 can't be bought; the old army would have bought the same 20). Disclosed. OK |
| same | `wholeBudget` helper now buys each kind up to its limit, cheapest first | Needed so "spends the whole budget ... is played to the end" still ends on Kill Zone. I checked the claim that it buys the same units on every other level: the cheapest kind is bought first and leaves less than its own cost, so nothing dearer is affordable; only Kill Zone's limited cheapest kind changes. OK |
| same | New Kill Zone group (4 tests) | Additions. One over-claims (3.3) |
| `tools/balance/BalanceReport.elm` | Kill Zone armies relabelled to the limit, one added | OK |
| `tests/Render/PickingTest.elm` (`3919657`) | **Loosened:** "the center of the screen picks the tile the camera is aimed at" (exact tile) → "picks a tile near the middle (within a fifth of its length, or one tile)" | Design change (the camera now centres the picture, which moves the aim on long boards). Disclosed in the commit and DECISIONS prose. Not in the approved-changes table, and I see no record that the owner approved it (3.1) |
| same | **Narrowed, not disclosed:** "the whole board is on screen, up to the height of the keep (2.4 m)" checked all four board corners at ground level *and* at 2.4 m, for five board shapes. Its replacement, "the whole board and its rim of ground are on screen", checks ground level only (with the 0.5 m rim) | The commit says the test "now includes the 0.5 m rim" but not that the 2.4 m corners were dropped. For shipped levels the new `framingTest` (15 levels × 6 windows) is stronger: it checks the real keep and tower tops are on screen and the picture fills 94% and is centred. For the abstract board shapes, nothing above the ground is checked any more (and their cameras are built with no tops at all). Net: stronger where it matters, but the commit message should have named the dropped part (3.2) |
| same | Fixed screen points moved to the new canvas (y-down, x-right tests); old 960×600 viewport kept for the two ground-level-camera tests; new tests for the board's share of the window; a new 11×7 shape and five window shapes | Additions / mechanical. OK |
| `tests/MainProgramTest.elm` | "moving the mouse to the canvas center hovers the tile the camera is aimed at" → "moving the mouse onto a tile's center hovers that tile" (projects tile (7, 4) with `Render.Camera.forLevel` and checks the decoder picks it); other mouse tests use new coordinates; two resize tests added | Equivalent strength for the wiring it tests. The rename changes what the test means (it no longer says anything about where the camera aims), which the commit describes only as "use the new canvas's coordinates". Minor |
| `tests/MainTest.elm` | Five `init` tests pass their level through a `withTestLevel` helper (same assertions); new "the window" group (7 tests) and "range rings" group (8 tests) | Additions. OK |
| New: `Render.BarsTest` (8), `Render.LayoutTest` (5, one a fuzz test with `Fuzz.float`, so NaN and ±Infinity are covered), `Render.UnitsTest` (6) | | Additions. Two BarsTest tests can pass vacuously (7.3) |

3.1 **Medium. The approved-changes table is behind.** `DECISIONS.md` says
every check change is listed in "Check changes approved by the owner". Two
changes in this range aren't: the CI narrowing (`d6d2465`, owner-approved
per the prose) and the PickingTest loosening (`3919657`, design-driven; I
found no owner approval for it). Hard rule 6 requires the owner's approval
for loosening a test. Ask the owner to confirm the PickingTest change, and
add both rows.

3.2 **Low. Name what was dropped.** The PickingTest commit message should
list that the 2.4 m corner check left the per-shape test (CLAUDE.md:
"Commit messages must name every test that changed").

3.3 **Low. A test name claims more than it checks.** ParArmyTest's
"footmen are limited to 20: 24 split across both roads won 12 of 50 seeds
once the rows were mirrored" only asserts `Level.unitLimit Footman
Level.killZone == Just 20`. The "12 of 50" is history, not something the
test checks. The behaviour that matters (the strongest footman-only army
loses) is checked elsewhere (the par-army "loses" entry, 20 footmen split).
There's no test that 20 footmen *all on one road* lose; that is only in the
balance report.

## 4. The simulation/rendering split

4.1 **Clean.** No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`,
`Html`, or any `Render.*` module (checked by grep; `NoRenderingInGame`
enforces it too). No `Debug.*` anywhere in `src` or `tests`.

4.2 **No game rule in `Render.*` or `Main`, with small judgement calls:**

- `Main.rangeRings` decides *which* rings show per game status. That is a
  presentation policy (the owner's choice), not a game rule, and it reads
  the range from `Tower.stats`, the same number the game uses
  (`Game.speedUp` and in-range checks use `(Tower.stats kind).range`), so a
  ring can't disagree with the rules. It would sit more naturally in
  `Render.Rings` than in `Main`, which is getting long (1,010 lines).
- `Render.Bars.bars` decides "hurt" as `hp < maxHp`: a reading, not a rule.
- `Render.Units.heading` works out facing from `Level.pointOnLane`: lane
  geometry, not a rule.
- The wave indexing in `Main` (2.1) is the one place where `Main` works out
  game facts itself.

## 5. Game-loop safety

5.1 **Frame deltas are clamped:** `Clock.accumulate` sanitises each delta to
0–250 ms (NaN and negatives become 0) and the carried time to 0–one tick.

5.2 **Ticks per frame are capped:** 5 at normal speed, 10 at 2×
(`ticksPerFrameCap`); excess time is dropped, not caught up, and the
leftover is always under one tick (with a guard against rounding).

5.3 **The game pauses when the tab is hidden**, during the assault only
(`updateSession`'s `TabVisibilityChanged Hidden`); nothing moves in other
statuses. `Visible` doesn't resume; the player does.

5.4 **Tested:** `MainTest` checks hidden → paused and no frames wanted,
that a player's pause keeps its reason, that hiding while planning does
nothing, and `wantsAnimationFrames` across statuses; the `Clock` maths is
fuzz-tested. The one untested line, the `Browser.Events` subscription
wiring itself, is a known limit of elm-program-test (recorded in
OPEN-QUESTIONS).

Nothing in Phase 8 touched the loop. Good.

## 6. Draw count

6.1 **Static geometry is merged where it is cheap to:** the board's tiles
are one mesh per colour (5 meshes), built once in `LevelInPlay.start`, never
in `view`. The new range ring is a single module-level mesh
(`Render.Rings.unitRing`), built once and scaled per tower.

6.2 **Structures are not merged** (about 25 draw calls on The Gatehouse,
each block its own call). Known and deferred in OPEN-QUESTIONS; fine.

6.3 **Medium. The per-unit draw cost tripled or more, and the note in
OPEN-QUESTIONS is stale.** Each unit used to be one block. Now:

- 3 or 4 entities per unit (`Render.Units.parts`), and
- 2 quads per health bar (`Render.Bars.entity`), one bar per hurt unit,
  damaged tower and damaged gate.

At the field cap of 200 units that is up to 800 draw calls for units plus
up to 400 for bars, plus 32 bolts (capped by `Game.maxShots`), structures,
rings and overlays: roughly 1,300 draw calls in the worst case. All use
elm-3d-scene's shared primitive meshes, so nothing is *built* per frame,
but every one is a separate WebGL draw. The author re-ran `stress.sh` after
the shapes and bars (200 footmen, 177 priests, and all 200 with bars, at
1× and 2×) and recorded 16.7 ms average on an Apple M4 GPU, which is
vsync-bound, so there is headroom on that machine. The risk is weaker GPUs
(Phase 9 plans that measurement). Meanwhile OPEN-QUESTIONS still says "the
worst case is about 80 draw calls"; please update it with the new number,
and note that bars have no cap of their own (they are bounded only by the
unit cap plus the number of towers and gates).

6.4 **Caps:** bolts capped at 32 (`Game.maxShots`), units at 200
(`Game.maxUnitsOnField`), no other effects exist yet. Fine.

6.5 **Low. Work redone every frame in `view`:**

- `Render.Camera.forLevel` runs its 20-step fitting loop (projecting about
  30–60 points each step) on every frame, and again inside the mousemove
  and click decoders on every mouse event. Its inputs (level and window)
  only change on `ChooseLevel` and `WindowResized`. Cheap enough today, but
  it could be computed once and kept in the `Session` (or `LevelInPlay`)
  and refreshed on resize.
- `Render.Units.heading` calls `Level.pointOnLane` twice per unit per
  frame, which rebuilds the lane path each time (the known "lane paths
  recomputed on demand" item). It adds up to 400 lane walks per frame at
  200 units, on top of the simulation's.

## 7. Anything else

7.1 **Medium. Phase 8's own regression guard isn't automated.**
`tools/browser/layout.mjs` (the "fold can't come back" check, roadmap
item 7) is not run by `npm run check` or by CI; only `levels.mjs` runs in
CI. The `PickingTest` framing tests cover the camera's *maths* in elm-test,
but not the page: CSS, the HUD fitting its panel, scrolling, the canvas
size in the DOM. Those are only checked when someone remembers to run
`layout.mjs`. Since the CI "levels" job already starts a dev server and
Chrome, adding `layout.mjs` there would make the guard real.

7.2 **Medium. Duplicated geometry numbers with nothing checking they
agree.** `Render.Structures.tops` and `fullHeight` repeat the sizes of
every tower, gate and the keep ("keep these in step with the drawing
functions below"), and `Render.Bars` hard-codes the gate's 1.1 m posts as
a bar height of 1.4 m. I checked them by hand and they match today
(archer 1.55 m, ballista 0.88, cauldron 0.83, lookout 2.05, gate posts
1.1, keep 2.4, half-widths too). But `PickingTest.framingTest` builds its
"picture" from `Render.Structures.tops` itself, so if a tower is redrawn
taller and `tops` isn't updated, the elm tests still pass and the tower's
top can be cut off at the screen edge. Only `layout.mjs` (manual, 7.1)
would catch it. Deriving `tops` from the same part lists the drawing uses
(as `Render.Units.outline` already does for units) would remove the
duplication.

7.3 **Medium. Two health-bar tests can pass vacuously.** In
`tests/Render/BarsTest.elm`, `gatedLevel` is built with
`Level.fromDefinition ... |> Result.withDefault Level.level`. If that
definition ever stops being valid (a future level rule, or a change to Two
Roads), it silently becomes Two Roads, which has no gates. Then:

- "a gate that has been hit has a bar over it" computes `gateHp = []`, so
  `List.all (< 1) [] == True` and the filtered bars are `[]`: it expects
  `( True, [] )` and gets `( True, [] )`. **Passes with no gate at all.**
- "a gate at full HP has no bar" filters for bars at (4, 7), finds none,
  and passes.

The commit says these were watched failing, so they work today; the
problem is that they can silently stop working. This is the same pattern
the Phase 7 review fixed in `LongFuzzTest` with "built as meant" guards.
Add a guard (e.g. assert `Level.gates gatedLevel` is non-empty, or
`Game.gates game` is non-empty inside the test). Many other test files use
the same `Result.withDefault` fallback; the ones I checked in MainTest's
ring tests would fail rather than pass on a fallback, but a sweep is worth
doing.

7.4 **Low. The colour check leaves out the spawn tile.**
`Render.UnitsTest` checks every unit colour against the lane and tar
colours only, copied as literals rather than taken from `Render.Board`.
Every unit enters on a spawn tile (`170 84 70`, a brick red). With the
test's own maths, under simulated protanopia the footman (`214 70 56`) is
10.3 from the spawn colour and the sapper 13.3, both under the test's
threshold of 15. (Under normal vision both are above 15.) A unit sits on
the spawn tile only briefly, so the impact is small, but the test's ground
list should include spawn and read the colours from `Render.Board` so it
follows any change there. (The check also compares flat colours, while the
scene lights units and ground with matte shading; it is a proxy, which
DECISIONS already calls a judgement call.)

7.5 **Low. `pixelRatio` is read once.** Browser zoom and moving the window
to another screen change `devicePixelRatio`; the game keeps the old one
until reload. Documented in STATE and OPEN-QUESTIONS; mentioned for
completeness. (A `matchMedia` listener would need a port.)

7.6 **Low. `CLAUDE.md` still says "Phases 8–12 are not started"**, while
`ROADMAP.md` says Phase 8 is built on this branch. Probably meant to be
updated after the reviews; worth not forgetting.

7.7 **Low. The camera fit has no convergence check.** `Render.Camera.camera`
runs a fixed 20 refinement steps and trusts the result. `framingTest`
proves it converges to within 1% on every shipped level at six window
shapes; a new level with an unusual shape (or a tall structure near an
edge) could need more steps and nothing at run time would notice. A fuzz
test over board sizes and window shapes, asserting "on screen and within
1% of 94%", would cover what the fixed list doesn't.

7.8 **Low. The balance tool and the quick check collide.**
`tools/balance/run.sh` copies `BalanceReport.elm` into `tests/` while it
runs. While it is running, `npm run check:quick` (and `elm-review` in the
full check) fails on that file (`Simplify` flags four `List.repeat 1`).
I hit this during the review. Either have elm-review ignore the temporary
copy, or have the balance run work from a separate directory, or at least
note in `tools/README.md` not to run them at the same time.

7.9 **Good things worth keeping.** The layout check was written first and
watched to fail; the camera is fitted by measurement rather than tuned by
eye, and tested on 90 level/window pairs; high-DPI is done with
supersampling so picking stays in CSS pixels, and a test checks the canvas
keeps its CSS size at 2×; `drawingScale` is fuzz-tested against NaN and
infinities; bars read by length and brightness, not red/green; the colour
check is a test instead of an opinion; the stress check was re-run after
each new mesh, as the roadmap asked.

---

## Summary of what to do

| # | Severity | What |
| --- | --- | --- |
| 3.1 | Medium | Add the CI narrowing and the PickingTest loosening to the approved-changes table; get the owner's OK on the PickingTest change |
| 6.3 | Medium | Update OPEN-QUESTIONS' draw-call worst case (about 1,300, not 80); note bars have no cap of their own |
| 7.1 | Medium | Run `layout.mjs` in CI |
| 7.2 | Medium | Make `Structures.tops`/`fullHeight` and the bar heights come from the drawing's own numbers, or test that they agree |
| 7.3 | Medium | Guard BarsTest's `gatedLevel` (and sweep other `Result.withDefault` fallbacks) so the gate tests can't pass with no gate |
| 1.1 | Low | Clear or re-pick `hoveredTile` on resize, or say so in STATE |
| 1.2, 1.3 | Low | STATE: bars show between waves; `Ring` |
| 2.1 | Low | The Phase 7 deferrals (wave indexing in `Main`, stalled as a `Bool`) are still open |
| 2.3 | Low | `Ring.radius` duplicates its kind's range |
| 3.2, 3.3 | Low | Name the dropped 2.4 m check; fix the over-claiming test name |
| 6.5 | Low | Cache the fitted camera per level and window |
| 7.4 | Low | Colour check: add the spawn tile, read colours from `Render.Board` |
| 7.6, 7.7, 7.8 | Low | CLAUDE.md status; camera fit fuzz test; balance tool vs quick check |

No game-logic bug was found, no review rule or suppression changed, and
nothing in the game loop regressed.

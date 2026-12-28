# Decisions

Why the project is the way it is: one entry per decision, with the reason
and, where the owner approved it, when. The brief it all started from is
[`SEED.md`](SEED.md). Game-design placeholders that are still open live in
[`OPEN-QUESTIONS.md`](OPEN-QUESTIONS.md); this file is for choices that are
settled, or were settled for a reason worth remembering.

Add an entry whenever a choice would surprise someone reading the seed.

## Check changes approved by the owner

The seed freezes the checks (hard rule 8). Every change to them is listed
here, with what it does: most tighten; the Step 0 smoke test was removed
on the owner's say, and the Phase 6 fuzzer budget loosens one fuzzer's
input (both marked).

| Date | Change | Why | Commit |
| --- | --- | --- | --- |
| 2026-12-09 | Added the `NoRenderingInGame` review rule, with its own tests | The seed's "Game.\* must not import Scene3d, WebGL, Browser or Html" was only a convention. The Step 0 review suggested enforcing it | `6e774a3` |
| 2026-12-09 | `npm run check` also runs the review rule's tests and `vite build` | The rule needs its own tests to be trusted, and the dev-server build can break without `elm make` noticing. Step 0 review | `6e774a3` |
| 2026-12-09 | Deleted `tests/SmokeTest.elm` (2 + 2 == 4) | A toolchain placeholder from Step 0. You chose to delete it once real game tests existed | `d748cf3` |
| 2026-12-10 | Widened `NoRenderingInGame` to `Svg`, `VirtualDom` and `Math` (linear-algebra) | Other ways to reach rendering from `Game.*`. Step 2 review | `65aec3a` |
| 2026-12-10 | `npm run check` also runs `tools/check.sh` | Keeps `tools/` from rotting: the balance report must compile and run, and the browser scripts must parse. The browser scripts aren't run, because they need Chrome and a dev server | `c6419f8` |
| 2026-12-10 | The unused-code check (`NoUnused.Exports`) also flags public functions in `src/` that only tests call. Functions that exist for tests on purpose carry `@test-helper` in their doc comment and are allowed | Code that only tests use is either dead or a test hook, and a reader should be able to tell which. 13 functions were flagged; all were deliberate test hooks and were tagged. Phase 1 review | "Flag public functions that only tests use" |
| 2026-12-10 | `NoRenderingInGame` also forbids `Game.*` from importing `LevelInPlay` and `FrameReadout` | The rule matched import prefixes only, so a game module could reach rendering through the app's own wiring modules. A tightening, with a new rule test. Phase 2 review | "Tighten the rendering rule; small review fixes" |
| 2026-12-11 | **Loosens a fuzzer's input:** GameTest's campaign fuzzer ("in games played to the end") plays its level with a budget of 230 instead of 200. Every assertion and all three distribution floors are unchanged | With the war priest among the fuzzed units, random armies won 19% of games, under the 20% victory floor, and the run stalled. At 230 the mix is back to 34% victory, 59% defeat, 64% a tower destroyed. The owner chose this over lowering the floor. The Phase 6 review notes the next weak unit may hit the floor again; weighting the fuzzer's unit mix would avoid that | `7004fc9` |
| 2026-12-11 | The HUD tests (`MainProgramTest`, and MainTest's rams-only and wave levels) run on Two Roads with its real ram limit again, not a copy with the limit removed (`uncapped`, added in `227fe40` without a recorded approval) | The Phase 6 review flagged the move to `uncapped` as a narrowing. The owner chose to move the tests back rather than approve it. Button labels now read "Ram (cost 30, 4 left)"; the "unaffordable" test uses footmen, because rams hit their limit before the money runs out (with the affordability check removed, it fails) | "Fixes from the Phase 6 review" |
| 2026-12-12 | **Adds** `tests/Game/AllLevelsFuzzTest.elm`: the game's invariants on every shipped level, and a distribution check that random games reach combat | The audit found the game-wide fuzzers ran on one level only. Owner's Phase 7 plan | `464a9c1` |
| 2026-12-12 | **Adds** CI (`.github/workflows/check.yml`): `npm run check` and the level runner on every push and pull request. `npm run check` itself is unchanged | Owner's Phase 7 answer. Merges aren't blocked by GitHub yet (branch protection needs GitHub Pro); see OPEN-QUESTIONS | `16d65f2` |
| 2026-12-12 | GameTest's two fuzz groups **moved unchanged** to `tests/GameFuzzTest.elm`; **adds** `npm run check:quick`, a shortcut that is not the definition of done | So the quick check can leave the slow tests out. The Phase 7 review diffed the move and confirmed nothing changed | `ef06ad7` |
| 2026-12-12 | `tools/check.sh` **also** format-checks `tools/fuzz` and compiles `tools/fuzz/LongFuzzTest.elm`; **adds** the weekly long fuzz run (`.github/workflows/long-fuzz.yml`) | So the weekly run's tests can't rot between runs. Owner's Phase 7 answer (weekly) | `d085180` |
| 2026-12-13 | **Narrows** CI: the level runner job runs only for pull requests into `main`, pushes to `main` and manual runs, not on every push. `npm run check` still runs on every push and pull request | Owner's choice, to save CI minutes (recorded late: the Phase 8 review found it missing here) | `d6d2465` |
| 2026-12-13 | **Loosens a test because the design changed (approved by the owner, 2026-12-13):** PickingTest's "the center of the screen picks the tile the camera is aimed at" became "picks a tile near the middle of the board (within a fifth of its length, or one tile)" | Phase 8's camera centres the picture rather than aiming at the board's middle, and in perspective that moves the aim south on a long board (two rows on a 5 x 21 board). Every other picking test still checks exact tiles, and the new framing tests check the picture is centred to 1% | `3919657` |
| 2026-12-13 | **Adds** the layout check (`tools/browser/layout.mjs`) to CI's level runner job | So the fold problem can't come back unnoticed. Phase 8 review | "Fixes from the Phase 8 review" |
| 2026-12-16 | `NoRenderingInGame` also forbids `Game.*` from importing `Hud` and `LevelSelect` | Phase 10 split them out of `Main`, so a game module could otherwise reach the HUD through them. Phase 10 seed review; owner approved 2026-12-16 | "Two new review rules" |
| 2026-12-16 | **Adds** the `NoCatchAllInGame` review rule, with its own tests: no case branch in `src/Game.elm` or `src/Game/*` may match anything (`_`, a plain name, a record pattern, or a tuple of those), unless it is the case's only branch. Tests are not covered (their modules are also named `Game.*`). The rule can't see types, so it also applies to cases on lists and numbers. Three branches were rewritten to name their cases, with no change in behaviour | The groundwork removed the catch-alls by hand; this keeps them out. Owner's choice, 2026-12-16 | "Two new review rules" |
| 2026-12-18 | **Removes a test the types made impossible:** LevelTest's "a unit limited twice" (and `UnitLimitedTwice` from the problem list and its description) | Phase 11 groundwork: unit limits became a record with a field per unit kind (the owner's choice, 2026-12-13), so a kind can no longer be limited twice. The other limit checks (a limit for a unit not offered, a limit below 1) and their fuzz oracle stay | "Groundwork: unit limits are a record" |
| 2026-12-19 | **Changes a fuzzer's input because the design changed (approved by the owner 2026-12-24):** GameFuzzTest's fuzzed level (Two Roads with every unit) has an 80 HP keep instead of the shipped 120. Every assertion and all three distribution floors are unchanged | The Phase 11 ram change (keep damage 40 → 10): random armies never took the 120 HP keep, so the endings test (at least 20% victories) failed. At 80, about 33% of random games end in victory and 59% in defeat, close to the old mix. 50 was tried first: defeats fell to about 20%, on the floor, and elm-test played games for 72 minutes to decide | "The ram is a gate breaker" |
| 2026-12-24 | `tools/check.sh` **also** runs `tools/browser/cdp.test.mjs` (three tests, about three seconds) | The layout check crashed part-way: `cdp.mjs` gave up before Chrome had a page, deleted a profile Chrome was still writing to, and about 1 Chrome in 60 hangs on starting, which is now started afresh. Each test fails with its bug put back. Only adds a check | "Browser scripts: wait for Chrome" |
| 2026-12-24 | **Adds** a check to `tools/browser/layout.mjs`: in windows of 1280 × 720 and up, Start assault is still in view with an army queued | Crossroads' queue pushed it off the bottom of the panel, which the check couldn't see, since it ordered nothing. It failed on Crossroads before the fix | "Start assault stays in view" |
| 2026-12-24 | The balance report runs one test per level instead of one for all; same armies, seeds and table | It used one core and took two minutes of `npm run check`. Old and new output compared equal, and the script now fails if a level is missing | "Balance report: a test per level" |
| 2026-12-20 | **Adds** four phone and tablet sizes to the layout check's defaults (`layout.mjs`: 390×844, 360×640, 844×390 and 768×1024, at 2×), so CI checks them on every level. At these sizes only, the HUD may scroll up and down inside its own area; the page still mustn't scroll, and every board check applies. The five desktop sizes are checked exactly as before | The owner asked for the game to work on phones ("Phones and touch" below). A phone's screen can't hold the whole HUD beside or below the board | "Phones: a layout for either way up" |
| 2026-12-20 | **Removes** the desktop-only note's check (`tools/browser/desktop-only.mjs` and its CI step) along with the note, **approved by the owner (2026-12-20)**, and **adds** `tools/browser/touch.mjs` in its place in CI: on a phone either way up and a touch tablet, nothing is fixed over the page, tapping a tower shows its description, and tapping roads orders units | The game works on phones now, so the note was wrong and covered the HUD. The new check failed with a fixed note put back on the page, and with taps no longer pointing at tiles (both checked) | "Phones: the desktop-only note goes" |
| 2026-12-26 | CI runs the same checks **split over several machines**, and `layout.mjs` doesn't draw the board while it clicks through the HUD. No check, test, level, window size or fuzz count changed. `tools/check.sh` **also** runs tests for the split and for the deploy guard, and the guard checks more | The owner asked for faster publishing without dropping or loosening a check | "Publishing faster" |
| 2026-12-26 | **Adds** two review rules from the installed elm-review-common: `NoMissingTypeExpose` (a public function can't mention a type its module keeps private) and `NoPrematureLetComputation` (a value is worked out in the branch that needs it) | The first catches types a caller can hold but not name; the second is also a small saving. Proposed in the idiomatic-Elm review; the owner answered "make the changes that improve the codebase" | "An idiomatic-Elm pass" |
| 2026-12-26 | **Adds** the project rule `NoUncheckedLevel`, with four tests: only `Game.Levels` may use `Level.builtIn` | The owner asked for the levels in a module of their own; before, the private constructor guaranteed this | "An idiomatic-Elm pass" |
| 2026-12-26 | `progress.mjs` plays with a fixed seed (2026, as test levels do) instead of the page's random one. It checks the same things | Two Roads' par army loses on about 1 seed in 55 (36 of 2,000), so the check failed by chance; it stopped a deploy on `main` | "Phase 9" |
| 2026-12-26 | `tools/check.sh` **also** runs the tests of `tools/deps/outdated.mjs` | New script, new tests | "Dependencies kept current" |
| 2026-12-26 | The invariant "a gate gained HP, or a broken gate stood again" **now allows a rebuilt gate**, only when its time has come, at full HP, on a level that rebuilds. Two invariants added: no gate is both standing and broken, and no unit is inside a standing gate | The rule of the game changed: Crossroads' gate is rebuilt | "Gates that are rebuilt" |
| 2026-12-27 | **Adds** `tests/Game/LongGamesTest.elm`: one short game of each kind the weekly long fuzz run plays, that each siege fills the field, and the two setup tests. The games moved from `tools/fuzz/LongFuzzTest.elm` to `tests/Support/LongGames.elm`. **Changes the sieges' setup, not what they check:** gates of 1,000,000,000 HP (was 100,000), a budget for 300 units of the average cost (was 600 of the cheapest), 10,000 ticks (was 9,000), and no tar off the roads kept. A test and its group no longer share a name | The weekly runs of 2026-12-20 and 2026-12-27 failed on these games' setup, not on a game rule. Phase 11 had added levels with tar and dearer units and lifted most ram limits (hundreds of rams broke the "unbreakable" gates), and the normal check only compiled the file. Each old fault, put back, now fails the normal check |

## Where the project departs from the seed

- **`elm-3d-camera` is 4.x, not 3.x.** The seed's install-order warning is
  out of date: `elm-3d-scene` 1.1.0 requires `elm-3d-camera` 4.x and
  `elm-geometry` 4.x. The packages were installed in the order the seed
  asked for, and the solver picked 4.x with no conflict. Acknowledged by the
  owner on 2026-12-10.
- **Elm 0.19.3 everywhere; no fallback to 0.19.1.** Every tool in Step 0
  accepted it.
- **The end of a game is one case, `Over Outcome`, not two.** The seed's
  example (`Planning | WaveInProgress | Victory | Defeat`) became
  `Planning | Assault | Over Outcome` (`Game.Status`), so the end state
  carries the frozen battle for display and "won" and "lost" share all
  their behavior. The internal `Game.Phase` has had four cases since
  Phase 6 added the break between waves.

## Toolchain

- **Vite + `vite-plugin-elm` as the dev server.** `elm-watch` 1.x only
  compiles and has no server (that's in the 2.0 beta). The JS side was
  one line, `Elm.Main.init`, in `main.js`; it has grown since (saved
  progress in Phase 9, then telemetry).
- **Every tool is a pinned local npm dev dependency** (exact versions in
  `package.json`), so nothing needs a global install and versions can't drift.
- **`elm.json` was regenerated with `elm init` during Step 0** to drop packages
  the hello-world didn't use (`NoUnused.Dependencies` flags them). Each
  package was then installed by the step that first needed it.

## Architecture

- **Phantom types are written `type X = X Never`**, not `type X = X`. The
  second form looks like a constructor that is never used, and
  `NoUnused.CustomTypeConstructors` flags it.
- **Picking uses DOM coordinates directly.** `Camera3d.ray` takes a screen
  rectangle; giving it one from `(0, height)` to `(width, 0)` makes y point
  down, like `offsetY`. elm-3d-scene sizes the canvas in CSS pixels and
  never scales by `devicePixelRatio`, so mouse and viewport use the same
  units. Hits behind the camera are rejected.
- **The canvas size lives in one place,** `Render.Camera.viewport`. CSS no
  longer sets it. *(Since Phase 8 it follows the window: `Render.Layout`.)*
- **Lanes are a start tile plus straight legs** (`(heading, count)`), and the
  keep is a rectangle. A diagonal lane can't be written. This replaced
  free-form waypoints after the Step 2 review found a bug with diagonals.
- **`Game` is opaque, with one test fixture.** Other modules read it
  through functions (`Game.status`, `Game.units`, ...) and change it only
  through the rules. Tests set up exact battlefields with
  `Game.assaultUnderWay`, which corrects out-of-range values instead of
  trusting them, and reach a won or lost game only by running a tick.
  The final review of the slice asked for this before the state grows
  (roadmap Phase 1).
- **`Game` stores its `Level`,** so tests can run the real rules on a
  modified level, such as one with no towers. `Main` reads lanes from
  `Game.level model.game`, and the renderer draws it.
- **Levels are opaque and checked when made.** `Level.fromDefinition`
  returns the level or a list of named problems. The checks that used to be
  tests on the one fixed level are now rules every level must pass. A fuzz
  test mutates the fixed level at random and requires `fromDefinition` to
  agree exactly with an independent statement of the rules, with at least
  15% of cases accepted and 15% rejected so it can't pass trivially. The old
  tests on the fixed level were kept. Tests change built-in levels only
  through `withBudget` and `keepTowers`, which can't make a level invalid;
  tests that need other shapes build a `Definition` and pass it to
  `fromDefinition`.
- **Each level sets its board size,** and the camera frames it. The camera
  keeps the hand-tuned 15 × 9 view, pulled back 10%, and scales its
  distance by whichever side of the board needs more room. Picking tests
  run on five shapes (15 × 9, 9 × 5, 25 × 15, 31 × 3, 5 × 21) and check
  that the whole board, up to the keep's height, is inside the canvas.
  Without the 10% pull-back, a keep or tower on a near corner of a 15 × 9
  board stuck out of the canvas (found by the Phase 1 review's suggested
  test). Checked by eye in the browser.
- **Board meshes live in the model,** built when a level starts (since
  Phase 2, by `LevelInPlay.start`), instead of being top-level constants. Top-level constants
  could only ever draw one fixed level. They're still built once per level,
  never in `view`.
- **Animation frames are subscribed to only when needed** (assault running,
  or the readout shown, and not paused). The decision is the pure, tested
  `Main.wantsAnimationFrames`.
- **The tab-hidden pause applies only during the assault.** While planning
  or after the end nothing moves, so pausing would just make the player click
  Resume for nothing.
- **The F key ignores Ctrl/Cmd/Alt and auto-repeat,** so the browser's Find
  (Cmd+F) still works.
- **The frame-time readout clamps samples to 0.01 ms – 60 s.** The fuzzer
  found finite values at both ends that overflowed to Infinity in the
  display.

## Phase 2: levels

- **The owner's answers to the Phase 2 design questions (2026-12-10).**
  Campaign progress is lost on reload, so no port is added. Levels have no
  score or stars; a level is won or not. Levels must be beaten in order:
  the first is open, and winning one unlocks the next.
- **Each level lists the units it offers.** The HUD shows a button only for
  those, `Game.deploy` refuses any other, and defeat is judged by the
  cheapest unit the level offers, not the cheapest in the game. Otherwise a
  rams-only level with 20 gold left would wait forever for a footman the
  player can't buy.
- **The campaign stores how many levels are won, not which.** Levels are
  won in order, so the won ones are always the first N. Storing N makes
  "a later level won while an earlier one is locked" impossible to
  represent, instead of something to test against.
- **A game and its board meshes travel together as `LevelInPlay`.** The
  Phase 1 review noted the model held the level twice (in the game and in
  the board meshes). `LevelInPlay` is opaque and builds both at once; its
  `mapGame` ignores any change that would put a game on another level.
- **What belongs to a level lives in its `Session`** (Phase 2 review,
  2.1). The clock, the selected unit and the hovered tile exist only while
  a level is played, and the next level's seed only on the list. The first
  version kept them all at the top of the model and reset them by hand,
  which is how Phase 1's "a pause survives Restart" bug happened. Now the
  screen union carries them, so leaving or entering a level can't forget a
  reset. The frame-time readout stays at the top as a preference that
  follows the player from level to level.
- **A stalled assault says so and stops redrawing** (review 7.1). When
  every unit is gone and money is left, the game still waits for more
  orders (it isn't a defeat), but `Game.isStalled` now names that state.
  The HUD tells the player to send more or restart, and no animation
  frames are asked for until something can move again. It waits for the
  last bolts to fade first, so the final shot isn't frozen on screen. A
  side effect: tower cooldowns don't tick down while stalled, so how long
  the player waits doesn't change the game. `Siege.playOut` also stops at
  a stall instead of running to its 20 000-tick limit; this changed no
  result in the balance report.
- **F does nothing on the list of levels** (review 7.2). The list has no
  readout, so toggling it there only kept animation frames running with
  nothing to show.
- **Victory is recorded after every message, not only after frames.**
  `update` checks for a won game once at the end. Recording a win twice
  changes nothing, so this needs no "just won" flag, and no future way of
  winning can forget to record it.
- **Leaving a level carries its random state forward.** The next level
  chosen starts from where the last game's rolls stopped, the same rule as
  Restart, so every game is still deterministic from seed 2026.
- **The four levels, and how each teaches its lesson.** All were sketched
  by hand, then tuned with the balance tool until the par and naive armies
  behaved:
  - *The Approach* offers only footmen and one road, so the only choice is
    how many to send. Ten win; half as many never do.
  - *Two Roads* is the original level, unchanged.
  - *The Long Way*: everything sent down the Long lane wins, anything on
    the Short lane (or split between the two) loses. A second tower on the
    Long lane keeps it from being free: 10 footmen there lose.
  - *Kill Zone* asks for something slightly different from the roadmap's
    wording ("sending rams to soak fire"). With today's numbers a ram does
    more keep damage per coin than a footman (40 for 30, against 10 for
    10) and is far tougher, so a ram-heavy army always beats a mixed one;
    no layout made "rams soak fire for footmen" the best play. The level
    teaches instead that footmen can't survive a gauntlet and rams can,
    and, as a second lesson, that 8 rams on one lane lose while 8 split
    across both lanes win, because splitting splits the towers' fire. Real
    "soaking" fits better once Phase 4 adds cheap decoys (the scout) or
    taunting (the shieldbearer).
- **"The Approach" offers only footmen.** The first level should have the
  fewest buttons. A naive army there can't spend the whole budget and
  still lose, since there is only one unit and one road. So its naive
  army is "half the budget", which never wins: those footmen die, and the
  game then waits for more orders, as it does on every level.

## Phase 3: siege mechanics

- **The owner's answers to the Phase 3 design questions (2026-12-10).** A
  unit that reaches the keep still hits once and vanishes, so the four
  existing levels keep their balance. Towers get HP and can be destroyed
  now, with nothing to damage them until Phase 4 (tested through a
  fixture). Both footmen and rams can break a gate, rams much harder.
- **A tower is `Standing { hp, cooldown } | Destroyed`,** not an `hp`
  number where 0 means destroyed. A destroyed tower then has no cooldown
  to count down and no HP to go negative, and "fires while destroyed"
  can't be written without matching on `Destroyed` on purpose.

- **A unit is `Walking | Attacking { gate, cooldown }`,** as the roadmap
  suggested, not a "stopped" flag. The cooldown only exists while
  attacking. Units don't remember which gate stopped them beyond its tile,
  so a fallen gate releases them on the next tick.
- **Every unit kind damages gates** (footman 2 per second, ram 30). If
  some kind did no damage, units of that kind would stand at a gate
  forever and the game would never end; a test requires at least 1.
- **Gates must stand at least two tiles from their lane's spawn.** Units
  stop half a tile before a gate's center. On the tile next to the spawn
  that is 0.5 m along the lane, inside the 0.75 m spawn spacing, so the
  next unit could never enter. Found while designing the stop rule; it's
  a level rule now, with its own test.
- **The Gatehouse is level 5,** the level that needs a ram: a lane barred
  by a 500 HP gate under two towers, beside an open lane past five
  towers. The first version had one tower at the gate, and the Phase 3
  review found that 20 footmen broke the gate every time and lost only at
  the keep, so the briefing ("Footmen alone won't break it") was untrue.
  A second tower at (6, 4) was added. Footmen now die before the gate
  falls, a par-army test checks the gate still stands after 20 footmen,
  and the par army became 6 rams and 2 footmen (2 rams and 14 footmen no
  longer win).
- **A gate is drawn shorter as it loses HP.** Only the drawing changes;
  the HUD also lists every standing gate's HP.

## Phase 4: new attackers

- **The owner's answers to the Phase 4 design questions (2026-12-10).**
  Four units, in the roadmap's order: scout, shieldbearer, sapper,
  catapult. The war priest waits for a later phase. The sapper damages
  towers only; at a gate it attacks like every other unit. The catapult
  can fire at both towers and gates. New units appear only on new
  levels, so the first five levels and their par armies stay as they
  are. Each new unit gets its own teaching level appended to the
  campaign, taking it to nine levels.
- **Scouts work sent *after* footmen, not first.** The roadmap guessed
  that scouts sent first would draw fire from what follows. In the
  simulation they don't: they outrun everything, reach the towers alone
  and die without shielding anyone. Sent after the footmen, they catch up
  inside the towers' range, are nearer the towers than the footmen, and
  take the arrows. Drawing Fire teaches that order. Its towers are bunched
  near the keep, so the scouts catch up just as the column arrives; with
  the towers mid-road no mix won.
- **Drawing Fire is level 6:** one road, four towers near the keep,
  footmen and scouts only, budget 150, keep 40. Its par army is 10
  footmen then 10 scouts (50 of 50 seeds). Tests also check that footmen
  alone, scouts alone, and the par army with the scouts first all lose,
  and that 10 scouts can't do the keep's 40 damage by themselves, so the
  par army's win means footmen got through.
- **The shieldbearer's taunt is a targeting rule:** a tower with a
  shieldbearer in range shoots the nearest shieldbearer; otherwise the
  nearest unit, as before (`Game.chooseTarget`). Kept as one small
  function, since Phase 5 makes targeting a per-tower rule.
- **Shield Wall (level 7) shows the taunt at a gate, and doesn't force
  it (the owner's choice, 2026-12-10).** One road barred by a 500 HP gate
  with four towers around it; footmen, rams and shieldbearers; budget
  240, keep 60. Every mix of rams with shieldbearers sent after them wins
  50 of 50 seeds, and with the taunt switched off in a trial build the
  same mixes won 0-1 of 20, so the taunt does the work. But 8 rams alone
  also win: rams are slightly more HP per coin than shieldbearers (4 to
  3.5), and no layout tried made shieldbearers necessary. Layouts tried
  first: a block of shieldbearers leading footmen wins on open road but
  wins just as well with the taunt off (it teaches toughness, not the
  taunt); shieldbearers spread through a column of footmen depend on the
  taunt, but only one exact ratio won; a gate without rams kills
  everything; a cheaper shieldbearer (cost 15) gave only narrow wins. The
  owner chose the gate level over those and over retuning the unit.
  Tests: the par army wins; the same units with the shieldbearers first
  lose; 24 footmen lose; and while a shieldbearer stands at the gate, no
  other unit loses HP. Removing the taunt fails the par army and that
  last test.
- **The sapper stops beside towers that share an edge with its lane.**
  It stops at the center of the first lane tile (in walking order) next
  to a standing tower, saps it until it falls, then walks on. Towers that
  touch the lane only at a corner don't count (simpler to see and to
  test), and neither does the spawn tile: a sapper standing there would
  block the lane, for the same reason gates must be two tiles from the
  spawn. A gate earlier on the lane stops a sapper first; at a gate it
  attacks like everyone else (the owner's answer).
  The last tile doesn't count either (found by the Phase 4 review): a
  sapper there has reached the keep, and used to hit the tower once and
  then walk into the keep in the same tick. No built-in level had such a
  tower; now a sapper simply walks past it into the keep.
- **Towers take damage only through `Game.damageTowers`,** which can only
  lower HP and never brings a destroyed tower back. The `setTowerHp`
  fixture stays test-only. A campaign fuzz test checks that towers never
  recover, and its distribution requires at least 10% of fuzzed games to
  destroy a tower so the check is really exercised.
- **Sapper numbers differ from the roadmap's guess:** 60 HP (not 40) and
  25 tower damage every half second (an archer tower falls in 2 s). With
  40 HP, the tower being sapped killed its sapper in about the time the
  sapper needed, so sappers only worked behind shieldbearers. Cost 25,
  speed 1.4 m/s and keep damage 5 are the roadmap's.
- **A damaged tower is drawn shorter,** like a gate, so a sapper's work can
  be seen: the archer tower's shaft goes from 1.1 m at full HP to 0.3 m.
- **Sappers' Road is level 8:** one road with six towers, every one beside
  it, alternating sides; footmen, scouts, shieldbearers and sappers;
  budget 200, keep 60. 3 to 5 sappers followed by footmen win 50 of 50.
  The same units with the footmen first, 8 sappers, shieldbearers leading
  footmen, the scout trick, and 20 footmen win none. A test checks the
  par army's sappers destroy at least 3 towers on every seed; with sappers
  that never stop, it and the par army fail.
- **The catapult fires while it walks, and also while stopped at a
  gate.** It hits the nearest standing tower or gate within 3.5 m (ties
  go to towers) for 25 every 1.5 s, using the same `damageTowers` and a
  new `damageGates` that units at a gate also use now. The roadmap's
  numbers (cost 45, 80 HP, 0.6 m/s, keep 20) are kept. Units carry a
  `reload` counter for it, always 0 for units without a ranged attack;
  a ranged attack is a `Maybe` on the unit's stats, set only for the
  catapult. Its shots reuse the tower bolt (and the bolt cap).
- **Out of Reach is level 9:** one road with three pairs of towers, each
  two tiles back from the road: inside an archer's reach of the road,
  out of a sapper's (a test checks no tower is beside the road).
  Footmen, scouts, shieldbearers, sappers and catapults; budget 250, keep
  60. 2 to 5 catapults sent first win 50 of 50, with or without footmen
  behind; the same units with the footmen first, sappers leading,
  shieldbearers leading, the scout trick, and 25 footmen win none. Rams
  aren't offered: they won here by toughness alone. A test checks the
  par army's catapults destroy at least 3 towers on every seed; without
  catapult fire, it and the par army fail. The level has no gate; a trial
  with one made every army stronger and taught nothing new.
- **Each unit has a one-line description,** shown in the HUD under the
  unit buttons for the selected unit. The roadmap noted the HUD had a
  cost but no description; new units need one to be learnable.

## Phase 5: new defenders

- **The owner's answers to the Phase 5 design questions (2026-12-10).**
  All four new defenders, in the roadmap's order: ballista, oil cauldron,
  tar pit, and the support tower, which the owner renamed from "signal
  tower" to **lookout tower**. New defenders appear only on new levels,
  one teaching level each, so levels 1-9 and their par armies stay as
  they are. The shieldbearer's taunt overrides the single-target towers
  (archer and ballista); the cauldron hits everyone on its tile anyway,
  so the taunt changes nothing there. Sappers and catapults keep picking
  towers by position only (no preference for lookout towers, and the
  catapult doesn't prefer targets ahead of it). The tar pit is a new
  kind of level feature on a lane tile, like a gate, and nothing can
  destroy it. Before the first defender, a refactor step with no change
  in behavior: unit abilities and tower targeting become data on each
  kind's stats, and `Game.towers` returns the level's towers while
  planning (both from the Phase 4 review).

- **Unit abilities are one custom type on each kind's stats** (the Phase
  4 review asked for one shape): `NoAbility | Taunt | Sap { towerDamage }
  | Shell Ranged`, at most one per kind. The game rules read it through
  `Unit.taunts`, `Unit.saps`, `Unit.towerDamage` and `Unit.ranged`, and no
  longer check a kind by name. The catapult-only `reload` became
  `abilityCooldown`, the cooldown of whatever ability a unit has, so the
  war priest's heal can use it later. Tower kinds get a `targeting` rule
  the same way (only `Nearest` so far). `Game.towers` now returns the
  level's towers while planning, and the renderer draws that list
  directly. No behavior changed.
- **The ballista takes half the target's maximum HP per bolt (the
  owner's choice, 2026-12-10), not the roadmap's 35-45.** Playtests with
  the balance tool showed the roadmap's numbers made the ballista
  anti-footman: every bolt killed a 30 HP footman, while a 120 HP ram
  took three. On a road with three ballistas, 6 rams won 20 of 20 seeds
  and 20 footmen none. Slower, heavier bolts (60-80 every 3 s) didn't fix
  it, and in about 15 layouts the "most HP" targeting never decided a
  win: the same armies won as often with ballistas shooting the nearest
  unit, so a decoy lesson ("lead with a ram to draw the bolts") couldn't
  be built. A trial where each bolt takes half the struck kind's maximum
  HP made it anti-ram by design: every unit falls to two bolts, so the
  costliest units lose the most. Tower damage is now a type,
  `Roll { min, max }` (the archer's 8-12) or `ShareOfMaxHp { percent }`
  (the ballista's 50, rounded up, so a 15 HP scout loses 8). The rest is
  the roadmap's: range 3.5 m, a bolt every 2 s, "most HP left" targeting
  (ties to the nearer unit, then the lower id), which the taunt overrides.
  100 HP, like the archer tower, as a placeholder.
- **Heavy Bolts is level 10:** one road, two pairs of ballistas two tiles
  back from it (out of a sapper's reach), every unit offered, budget 200,
  keep 80. 20 footmen, 16 footmen, 40 scouts, 2 rams then 14 footmen,
  and 2 catapults with 11 footmen win 50 of 50; 4 rams then 8 footmen,
  Two Roads' 6 rams and 2 footmen, 10 shieldbearers, 3 catapults with 6
  footmen and 8 sappers win none. With archer towers in the same four
  places the lesson flips: the ram armies win 50 of 50 and 20 footmen
  win 1 of 50, so the ballistas are what the level depends on (tests
  check both directions). With the roadmap's 35-45 roll instead of the
  half-HP rule, the par army fails. Layouts tried first: ballistas
  mixed with archers, ballistas near the keep, and two lanes (ballistas
  on one, archers on the other). The two-lane layout only re-taught
  Two Roads: the whole army down the archer lane won.
- **The oil cauldron keeps the roadmap's numbers** (range 1.5 m, a pour
  every 2.5 s, 15 to each unit hit) and its role held up in prototypes,
  unlike the ballista's. **A pour hits every living unit within 1.5 m,**
  not "every unit on the lane tile next to it": the roadmap gave both a
  range and a tile, and a radius avoids deciding which tile a unit on the
  line between two tiles is on. From a tower one tile off the road it
  covers about 2.2 m of road. The taunt changes nothing (the owner's
  choice). **A pour shows one bolt,** to the nearest unit hit, however
  many it hits, so area damage can't push other towers' bolts out of the
  32-bolt cap (the roadmap's "area damage is still capped by the
  shot/effect cap"). Fuzz tests check that a pour on 1 to 60 units adds
  exactly one bolt, and that with the cap already full it stays full,
  the oldest bolt making way (the first version of this test couldn't
  fail; the Phase 5 review caught it). A third targeting rule,
  `Everyone`, and `Game.chooseTargets`, which now returns a list, carry
  it. Its 15 is `Fixed` damage, which doesn't draw on the seed (at first
  a roll from 15 to 15, which did). 100 HP is again a placeholder.
- **On an open road, cauldrons are no deadlier to footmen than archer
  towers,** so a road-only level couldn't show what they add: swapping
  cauldrons for archers changed little. Their strength is crowds at a
  gate, where units stand on one spot.
- **Boiling Oil is level 11:** one road barred by a 300 HP gate, four
  cauldrons around it (each covers the spot where units stop), footmen,
  rams, scouts and shieldbearers, budget 240, keep 60. 6 rams, 6 rams then
  2 footmen, 5 rams then 5 footmen, 4 rams then 6 shieldbearers, and
  Shield Wall's 4 rams, 4 shieldbearers, 4 footmen win 50 of 50. With the
  whole budget spent, 4 rams then 12 footmen, 3 rams then 15 footmen,
  and 3 rams, 5 shieldbearers, 5 footmen win none, and so do 24 footmen,
  48 scouts and 12 shieldbearers. With archer towers in the same places,
  those three ram-light mixes win 20 of 20: the cauldrons are what
  punishes the crowd (tests check both directions, and with
  single-target cauldrons the level's tests fail). The lesson is "enough
  rams, a small crowd": shieldbearers don't stop oil, but 4 rams with 6
  shieldbearers still win on toughness. Sappers and catapults aren't offered: cauldrons are
  short-ranged and beside the road, and in prototypes 4 sappers with 3
  rams, or 2 catapults with 3 rams, won every game, which says nothing
  about the cauldron. One oddity: 8 footmen sent *before* 5 rams win here
  (50 of 50) but lose against archers.
- **A tar pit slows a unit by where it stands at the start of a tick:**
  on a tar tile, that tick's step is half the kind's usual step. So a unit
  entering the pit mid-tick finishes that tick at full speed, and one
  leaving it finishes at half: an error of at most one tick's walk, in
  exchange for a rule that is simple to state and test. The step is never
  zero or negative, so tar can't stop a unit or turn it back (fuzzed on a
  lane that is tar end to end, and the game-wide fuzzers' level now has a
  tar pit on each lane). Tar pits are a list of lane tiles on the level
  (`tarPits`), allowed on a spawn tile (they slow, never block), never
  under a gate, one per tile. Drawn as near-black lane tiles; on a spawn
  tile the spawn's red wins.
- **Tar Road is level 12:** one road with tar on five tiles, (5, 4) to
  (9, 4), between four archer towers that stand beside it; footmen,
  scouts, shieldbearers, sappers and catapults; budget 200, keep 45.
  Sappers stand still to work and catapults shell from beyond reach, so
  tar costs them nothing: 3 or 4 sappers then footmen, and 2 catapults
  with 11 footmen, win 50 of 50. Walkers lose: 10 shieldbearers, 2
  shieldbearers then 16 footmen, 10 footmen then 20 scouts, 20 footmen,
  and the par army with the footmen first win none. With the tar taken
  away, 10 shieldbearers win 50 and 2 shieldbearers then 16 footmen 47
  (17 of the test's 20 seeds), so the tar is what turns them back (tests
  check both directions; with tar that does nothing, three fail). It
  doesn't force its lesson: 4 shieldbearers then 12 footmen win 50 with
  the tar (the taunt soaks the arrows), and 3 then 14 win 13. Rams aren't
  offered: 6 rams and 2 footmen won with or without tar. Layouts tried
  first: two equal roads with tar on one (every army won, or the lesson
  was only "pick the other road", Two Roads again), and keep 40, 50 (45
  gave the cleanest zeros).
- **The lookout tower (the owner's name for the roadmap's signal
  tower) never shoots; other towers within 2 m of it, while it stands,
  wait 4/5 of their usual time between shots, rounded up** (archer 40 to
  32 ticks, ballista 120 to 96, cauldron 150 to 120). "25% faster" is read
  as 25% more shots, not a 25% shorter wait. The wait is set when a tower
  fires, so a lookout destroyed mid-wait shortens only the wait already
  under way. Lookouts don't stack: the biggest speed-up in reach applies.
  A tower kind's `role` is `Shoots { cooldownTicks, damage, targeting }`
  or `Spots { fasterPercent }`, so the lookout carries no shooting
  numbers. (At first it was a targeting rule that targeted nobody, with
  placeholder damage and cooldown; changed after the Phase 5 review.) Sappers
  and catapults attack it like any tower (they still choose by position,
  the owner's choice). 100 HP, a placeholder. Drawn as a slim wooden post
  on a small stone base with a yellow beacon on top, the tallest tower.
- **The Lookout is level 13:** one road; a lookout tower at (5, 5) is the
  first tower beside it, with three archer towers within its 2 m ((4, 6),
  (6, 6), (7, 5)) and one more near the keep (11, 3); footmen, scouts,
  shieldbearers, sappers and catapults; budget 200, keep 60. Sappers
  stop at the first tower beside the road, so sent first they tear the
  lookout down before anything else (a test checks the par army does on
  every seed). 3 or 4 sappers then footmen, and 2 catapults with 11
  footmen, win 50 of 50 (2 sappers 46). Without the lookout, 2
  shieldbearers then 16 footmen win 49 and 4 then 12 win 50; with it, 1
  and 3. 10 shieldbearers drop from 47 to 15, 1 catapult with 15 footmen
  from 36 to 0. With the speed-up switched off, the level's two flip
  tests fail. Rams aren't offered: 6 rams with footmen won every layout
  tried. Layouts tried first: the lookout in a row of archers beside the
  road (the flip was there, but sappers hit an archer first) and set
  back among four archers (out of a sapper's reach: Out of Reach again).
- **The cauldron is drawn as a low round stone wall with a black pot and
  glowing orange oil on top,** short and dark next to the tall archer
  tower and the red-bowed ballista.
- **The ballista is drawn as a squat stone platform with a wooden stock
  and a red bow,** lower than the archer tower and red instead of blue,
  so the two read apart at a glance. The platform shrinks with damage.

## Phase 5 review fixes

- **The independent review (`reviews/2026-12-11-phase5-defenders.md`)
  found no bugs in play and no weakened checks.** Its action items were
  all addressed (2026-12-11):
  1. STATE.md: `Game.towers` while planning, the tower shapes, the
     cauldron's damage and the seed, `tarPits` and `tileAt`, the tar mesh,
     and the stale `Game.chooseTarget` in two doc comments.
  2. ParArmyTest: a test that the four comparison levels (each defender
     swapped for archers, or the tar or lookout taken away) are what they
     say, not the fallback level. LookoutTest's own fallback check
     compared only tower counts, which the fallback level also matched;
     it now compares tiles and kinds.
  3. The campaign wait time: 4.5 minutes (235 s for thirteen levels) in
     `campaign.js` and `tools/README.md`.
  4. The cauldron's bolt fuzz test was replaced by two that fail when a
     pour adds a bolt per unit hit (checked by breaking it).
  5. Tower stats split into `Shoots` and `Spots` roles; a `Fixed` damage
     case for the cauldron; `Unit.saps` reads the `Sap` ability itself.
     Levels 1-13 play exactly as before (balance report unchanged).
  6. Units skip the tile lookup on levels without tar, and LookoutTest
     checks the reach at exactly 2 m (sped up) and at 2.24 m (not).
- **Not changed, on purpose:** the HUD still says nothing about tower
  kinds (the briefings do; noted in OPEN-QUESTIONS for the owner); a tar
  pit on a spawn tile is still drawn as spawn (no level does it; noted);
  The Lookout's flip tests keep their "at most 1 or 2 of 20" thresholds,
  which are the real counts.

## Ram spam and unit limits

- **The owner found that rams alone win every level that offers them
  (2026-12-11).** Measured: a whole budget of rams down the right lane won
  50 of 50 on Two Roads, The Long Way, Kill Zone, The Gatehouse, Shield
  Wall and Boiling Oil; only Heavy Bolts stopped it. Weakening the ram
  was tried first (keep damage 40 to 25, 20, 15, 12; HP 120 to 100 or 80;
  cost 30 to 35 or 45): each stopped ram spam but broke the levels built
  around rams, and on open roads no layout let a ram-and-footman mix beat
  both pure armies (archers shoot the nearest unit, and footmen outrun
  their rams into the arrows; 56 variants of Two Roads were searched).
- **The owner's answer: per-level unit limits, the ram unchanged.** A
  level may cap how many of any kind it offers the player may use in one
  game (`unitLimits`). Every unit bought counts, dead or alive, and
  restarting resets the count. The budget still pays for everything. The
  HUD shows "Ram (cost 30, 2 left)" and disables the deploy buttons at the
  cap. Defeat now means no unit left that is both affordable and under its
  limit; an empty field with a unit still buyable is a stall, as before.
- **Ram limits per level:** Two Roads 4, The Long Way 4, Kill Zone 5, The
  Gatehouse 4, Shield Wall 4, Boiling Oil 4; no other level needed one
  (Heavy Bolts' ballistas already beat rams, and the others don't offer
  them). Each is the highest cap at which rams alone, down any lane or
  split, win none of 20 seeds (`SpamTest`). New par armies where the old
  ones used more rams: Two Roads 4 rams and 8 footmen on North (the old
  par was 6 rams and 2 footmen); Kill Zone 5 rams and 9 footmen on South
  (was 8 rams split); The Gatehouse 4 rams and 8 footmen (was 6 and 2);
  Boiling Oil 4 rams, 4 shieldbearers, 4 footmen (was 5 rams and 5
  footmen). All win 50 of 50. Shield Wall and The Long Way keep theirs.
  **Two Roads' lesson shifts:** 4 rams with 8 footmen win down either
  lane, so it now teaches "pick one lane and commit" (the same army split
  across both loses, which a test checks) rather than "North is the right
  lane". Making one lane clearly better would mean moving its towers.

## Test runs of every level

- **A test-only way to open any level (the owner's request,
  2026-12-11):** on the dev server, `?level=<name>` starts that built-in
  level at once, locked or not. `main.js` passes the name as Elm's
  start-up flags (not a port), and only when Vite's `import.meta.env.DEV`
  is true; a production build passes `null` (checked: the built bundle
  has `flags:null` and no URL parsing). `main.js` grew from one line to
  three for this; the seed asked to keep it as close to one line as
  possible.
- **`tools/browser/levels.mjs` plays levels in parallel** through the
  real HUD and writes JSON results (outcome, keep HP, budget, refused
  orders, frame times, HUD text, screenshot). All thirteen par armies won
  in 68 s four at a time on the GPU (the campaign scenario took 238 s).
  A deliberately bad armies file was reported correctly: 6 rams on Two
  Roads showed 2 refused (the limit) and ended stalled; footmen alone on
  Kill Zone ended in defeat; rams ordered on The Approach showed as "unit
  not offered".
- **The par armies for the browser scripts live in one file,
  `tools/browser/par-armies.json`,** used by `levels.mjs` and
  `campaign.js`. `ParArmyTest` keeps its own copy in Elm (tests can't
  read files); `levels.mjs` checks the file against the game's level list
  before a full run.
- **The DevTools code is shared** (`tools/browser/cdp.mjs`) by `drive.mjs`
  and `levels.mjs`. `hover.mjs` still has its own copy.

## Phase 6: ideas menu

- **The owner's answers to the Phase 6 design questions (2026-12-11).**
  Four items from the menu, smallest first: pause and 2x speed, tower
  descriptions in the HUD, the war priest, then waves. 2x speed is one
  1x/2x toggle shown only during the assault. The war priest gets its
  own teaching level. Waves go on one new level with two waves; each
  level scripts the towers that arrive between waves (no defender AI),
  and existing levels keep their single assault. Between waves, units
  still alive keep fighting, unspent budget carries over and the level
  adds more, and unit limits count the whole game. The ram limits and
  the level runner (merged after Phase 5 without a review) are covered
  by the Phase 6 end-of-phase review instead of a review of their own.

- **Pause and 2x speed.** The clock carries a speed (normal or double) and,
  when paused, why (the tab was hidden, or the player pressed Pause), so
  the status line can say which. At 2x each frame's clamped delta counts
  double and the per-frame cap doubles to 10 ticks, so the simulation
  still runs in the same fixed ticks and plays out exactly as at 1x. Pause
  and the speed button are shown and obeyed only during the assault;
  the speed button stays while paused. Restart keeps the chosen speed (a
  player replaying a long level wants it to stick); choosing a level
  from the list starts at 1x. If the tab is hidden while the player has
  paused, the pause stays the player's.

- **The owner's answers on waves (2026-12-11).** Wave 1 ends when the
  field clears: nothing the player sent is on the field or waiting. So
  no units carry over (this replaces the earlier "survivors stay"); only
  unspent budget does. Then a break between waves: the level's scripted
  towers for the next wave appear, on empty sites only (wave 1's damage
  and rubble stay, so towers torn down in wave 1 stay down), the level
  adds budget, and the player plans and starts the next wave. The keep
  falling is victory at once, in any wave; defeat needs the last wave
  spent.

- **Reinforcements, level 15, teaches waves.** Prototyped with a scratch
  copy of the balance tool. One road; wave 1 has four archers beside it
  (budget 160, keep 120); before wave 2 three archers rise set back from
  the road, out of a sapper's reach, and 120 budget is added. Par army:
  4 sappers then 6 footmen in wave 1 (all 160; the sappers leave the
  four road towers rubble on every seed), then 3 shieldbearers then 6
  footmen in wave 2: 50 of 50. Everything in wave 1 wins none; footmen
  in wave 1 win none; holding everything back for wave 2 is a gamble
  (the best army tried wins 23 of 50, another 4). The new towers are
  what wave 2 must beat: 12 footmen in wave 2 win 23 of 50, and
  catapults none, though both win every time without the new towers.
  In a trial build that rebuilt rubble at the break, the par army lost.
- **A bug the balance report caught: an empty field before the last wave
  is not a stall.** Starting wave 1 with nothing ordered counted as
  stalled before the next tick could begin the break, so the real game
  stopped asking for frames and would have waited forever, and the
  prototype's "nothing in wave 1" armies stopped there too. `isStalled`
  is now true only in the last wave. A test written in the same step
  ("nothing in wave 1 wins none") had passed only because of the bug;
  it now states what really happens (see above).
- **Every bug found in Phase 6 has a test that fails with the bug put
  back** (the owner asked for this, 2026-12-11). Each was checked by
  reintroducing the bug:
  - *Starting wave 1 with nothing ordered froze the game:* with the
    `isStalled` fix removed, WaveTest "starting wave 1 with nothing
    ordered isn't a stall", WaveTest "Siege.playOutWaves with nothing in
    wave 1 still reaches wave 2" (the balance tool's symptom) and
    MainTest "starting wave 1 with nothing ordered still asks for
    frames" all fail.
  - *The hover line pushed the board down:* with the line rendered only
    while hovering, MainTest "the hover line keeps its place when nothing
    is hovered" fails, and `hover.mjs` (which now measures the canvas
    after each move) printed "the board moved" (349 to 374 px) and
    exited 1; with the fix it exits 0.
  - *The heal step slowed 188 priests to 26 fps:* `stress.sh` now has a
    priests mode and exits 1 over an 18 ms average. **Correction (from
    the Phase 6 review fixes):** the first priests runs were invalid.
    With The Gauntlet's 60 HP keep, the priests won before the frames
    were read, so part of the readout came from a finished game. The
    first readings (32.3 ms with the fix reverted, 16.7 ms with it) don't
    prove what they were said to. The priests mode now gives the keep
    1,000,000 HP, and `stress.sh` fails if the assault isn't running
    when it reads the frames. Re-measured on the GPU: with the fix
    reverted in a temporary commit, 45.5 ms at 1× and 47.2 ms at 2×
    (both fail, with the assault running); with the fix, 16.7 ms at 1×
    and 16.6 ms at 2×.
  - *The WaveTest rubble check damaged a tile with no tower:* fixed
    earlier; a trial build that rebuilt rubble now fails it.
  `stress.sh` gaining a pass/fail line and `hover.mjs` a moved-board
  check add checks; none was removed or loosened.
- **How waves are built.** A level's `waves` list the assaults after the
  first, each with a budget top-up and tower sites; the level rules
  treat every wave's towers as one set of sites, so a later tower can
  never land on an earlier one's tile (rubble included). The game gains
  a `wave` counter and a break phase (`RegroupPhase`), which reads as
  `Planning` to the HUD, so the start button and the "pause and speed
  only during the assault" rules carry over unchanged. At the break,
  every standing tower is ready to fire again (cooldown 0), like towers
  at the start of a game. The HUD shows "Wave 1 of 2", the button reads
  "Start wave 2", and the defenders list marks kinds that arrive later
  ("Ballista (from wave 2)"). `Support.Siege.playOutWaves` plays one
  army per wave for the par-army tests and the balance tool.

- **The owner's answers on the war priest (2026-12-11).** Each heal
  reaches every other living unit within its range, not the priest
  itself (towers can still focus it down; two priests heal each other).
  Two priests' heals stack. The priest keeps walking while it heals, on
  its ability cooldown, like the catapult shelling. The roadmap's
  numbers (cost 30, HP 50, 1.2 m/s, keep damage 5, reach 1 m) are a
  starting point: the heal amount and cooldown are picked by prototyping
  the teaching level, and any change to the roadmap numbers goes to the
  owner before the level is written.

- **The Gauntlet, level 14, teaches the war priest.** Prototyped with a
  scratch copy of the balance tool over five layouts of archers along
  one road. Units enter 0.75 m apart and the heal reaches 1 m, so a
  priest heals the unit just ahead and just behind: the lesson became
  "walk a priest right behind each shieldbearer". On the chosen layout
  (seven archers beside the road, alternating sides; budget 240; keep
  60; footmen, shieldbearers and priests offered) the par army, 1
  shieldbearer then 3 shieldbearer-priest pairs then 7 footmen, wins
  50 of 50. Without priests nothing wins: footmen, shieldbearers, any
  mix of the two, and the par column with each priest swapped for a
  shieldbearer all win none; the same units with the priests in a block
  behind the shieldbearers win 1 of 50. In a trial build with the heal
  set to 0, every army tried won none, so the heal is what the level
  depends on. The roadmap's numbers needed no change, so nothing went to
  the owner; the heal is 6 HP every 60 ticks. No unit limits: rams
  aren't offered, and no single kind wins alone.

- **Check change approved by the owner (2026-12-11): the campaign
  fuzzer's budget.** Adding the priest to the fuzzed units made
  GameTest's "in games played to the end" stall: its distribution needs
  at least 20% victories, and random armies (a seventh of their orders
  now priests) won 19% of 400 games, against 34% before. The owner chose
  to give that one fuzzer's level a budget of 230 instead of 200, keeping
  every assertion and all three floors (20% victory, 20% defeat, 10% a
  tower destroyed). Measured over 400 games at 230: 34% victory, 59%
  defeat, 64% a tower destroyed, the same mix as before the priest.

- **Tower descriptions (the owner chose "list and hover").** Each tower
  kind's stats carry a one-line `description`, and `Level` has one for
  gates and one for tar. The HUD lists the level's tower kinds (in
  `Tower.all` order), then a gate line and a tar line if the level has
  them. Hovering a tile shows a line about what is on it: a tower's
  name, HP and description, a lookout's count of towers it is speeding
  up, a gate's HP, or tar. The towers a hovered lookout speeds up come
  from `Game.spedUpBy`, which uses the same reach test as the cooldown
  rule, so the outline can't disagree with the game; destroyed towers
  and other lookouts aren't outlined. The lookout's description names
  its 2 m and 25%, and a test checks they match its stats. The
  "Gate: broken." hover text had no test at first; since the Phase 6
  review fixes, MainTest breaks a 2 HP gate with a ram and checks it.

## Phase 7: safety net

- **The owner's answers to the Phase 7 design questions (2026-12-12).**
  A GitHub Actions workflow may be added. It runs `npm run check` on
  every push and pull request, and a red run blocks merges to `main`
  through branch protection (which the owner turns on in GitHub's
  settings). The long fuzz run is weekly, plus a manual trigger. The
  player review runs at the end of every phase, beside the seed's
  review, with this prompt, approved word for word:

  > You are playing a browser game you have never seen. You may not read
  > the source code, the docs, the tests or the git history. You only get
  > what a player gets: the screen.
  >
  > The game is at http://localhost:5173 (the dev server is running).
  > Drive it with the scripts in tools/browser/ (read only
  > tools/README.md and those scripts, to learn how to click and take
  > screenshots).
  >
  > Start at the level select screen. Try to beat every level you can
  > reach, in order, by reading the briefing and the HUD. Retry a level
  > up to 3 times before moving on.
  >
  > Write docs/reviews/<today>-<phase>-player.md:
  > 1. Per level: won or lost, tries, and what you thought the level
  >    wanted you to learn.
  > 2. Confusing: what you couldn't work out from the screen.
  > 3. Obvious: what you understood right away.
  > 4. Dull: where nothing interesting happened or the choice didn't
  >    matter.
  > 5. Stuck: where you got stuck, and what you tried.
  > 6. Screenshots of each problem, saved next to the review and linked
  >    from it.
  >
  > Write for the game's designer. Do not change any code.

- **Every shipped level is fuzzed** (`tests/Game/AllLevelsFuzzTest.elm`).
  For each level in `Level.all`, random games: an army per wave from
  the level's own units and lanes (from half to a few more than the
  level's whole budget buys), the wave started and run 3000 ticks, then
  up to six random actions (which may try units the level doesn't
  offer). Every state is checked against: budget never negative and no
  money made; unit, tower, gate and keep HP within their ranges (a gate
  within the HP its level gave it); only the level's units, on its
  lanes, within its unit limits, the field cap and what the money
  buys; bolts within the cap; the wave in range. Every pair of states in
  a row is checked: progress never goes down, towers never recover,
  gates never gain HP or stand again, the keep never heals, the wave
  never goes back, and a finished game never changes at all (stronger
  than `GameTest`'s "stays over"). When nothing can happen until the
  player acts, the rest of a long tick runs as one checked jump, which
  keeps the test affordable.

  A second test per level checks the generator reaches combat, with
  floors far under the measured rates (in the test's doc comment),
  because elm-test only accepts a floor once it is all but certain and
  otherwise plays thousands of games. It has its own run count (50),
  which elm-test's `--fuzz` doesn't change; the invariant tests use the
  default (100), so the weekly long run raises theirs.

  Broken on purpose: gates left on the board at 0 HP failed it on the
  three levels with gates (and `GateTest`); a finished game whose bolts
  kept ageing failed it on 14 levels, and no other test caught that.
  It adds about 18 s to elm-test (72 s to 90 s).

- **CI** (`.github/workflows/check.yml`). Two jobs on every push and pull
  request: `npm run check`, and the level runner playing every level's
  par army at 2x in headless Chrome (software rendering), which must win
  them all. The first run (2026-12-12) passed: the check took 19 minutes
  and the level runner 12, so about 31 billed minutes a push on a
  private repo. GitHub's Ubuntu runners need Chrome's `--no-sandbox`;
  CI passes it through `tools/ci/chrome.sh` so the browser scripts stay
  as they are. The 200-unit stress check isn't run in CI: it measures
  frame rate, and CI has no GPU and shared machines.
- **Branch protection: the repo is public** (owner's choice, 2026-12-13).
  GitHub refused branch protection on the private repo without GitHub
  Pro, so the owner made it public; history was scanned first (no
  secrets in any of the 112 commits). `main` now requires both CI jobs
  ("npm run check" and "every level won (levels.mjs)") to pass on an
  up-to-date branch, for admins too, with no force pushes or deletion.
- **The level runner runs only for merges into main** (owner's choice,
  2026-12-13, to save CI minutes): pull requests into `main`, pushes to
  `main` and manual runs. `npm run check` still runs on every push.
- **The full check keeps the balance report at 50 seeds** (owner's
  choice, 2026-12-13), though it is most of the check's 5 minutes.
- **The weekly long fuzz run** (`.github/workflows/long-fuzz.yml`,
  `tools/fuzz/run.sh`). Every test with `--fuzz 2000` and the longer
  games in `tools/fuzz/LongFuzzTest.elm`: rich games (a budget for 240
  units, 9000 ticks a wave) on every level, and sieges on the levels
  with gates (only the gated roads, no towers, gates that can't break)
  that must fill the field to its 200-unit cap in at least 30% of games.
  Random games on the shipped levels never put more than about 56 units
  on the field (units enter a lane 0.75 m apart, and big armies win in
  about 1000 ticks), so without the sieges the cap would never be
  explored. Broken on purpose (the cap raised by 50 when units spawn),
  the sieges failed on all three gate levels and `AllLevelsFuzzTest` did
  not. Run locally: 717 tests passed in 12 minutes. `tools/check.sh`
  checks the module compiles. The invariant
  rules moved from `AllLevelsFuzzTest` into `tests/Support/Invariants.elm`
  unchanged, so both use the same ones.
- **The test loop, measured** (2026-12-12): `npm run check` about 5
  minutes, of which `tools/check.sh` (almost all the balance report) 195
  s and elm-test 96 s; of elm-test, the old `GameTest` fuzz groups 85 s,
  `AllLevelsFuzzTest` 22 s, `ParArmyTest` 11 s, everything else under 3
  s each. The fuzz groups moved unchanged to `tests/GameFuzzTest.elm`,
  and `npm run check:quick` (about 5 s) runs everything else plus
  compile, review and format. The full check is still done.
- **Playtest log:** `docs/PLAYTESTS.md`, one entry per human playtest.
- **Skipping a wave is allowed** (recorded at the Phase 7 review, which
  asked for it in writing; the rule dates from Phase 6). A wave ends the
  tick its field is clear, so starting wave 1 with nothing ordered goes
  straight to the break and banks wave 2's budget. That is on purpose:
  holding everything back is a gamble the player may take. `WaveTest`
  ("the field clearing in wave 1 with money left is a break, not a
  stall") and `ParArmyTest` ("holding everything back for wave 2 is a
  gamble") guard it.

- **Kill Zone retune (owner's choice after the player review,
  2026-12-13).** The player lost Kill Zone 4 times with the right idea
  (5 rams, then 9 footmen) on the North road, where that army won only
  8 of 20 seeds against 20 of 20 on South: the north row of towers stood
  one tile further from the keep than the south row. The north row moved
  to (8, 6), (10, 6), (12, 6), level with the south row; the par army now
  wins 50 of 50 on either road. Level rows let 24 footmen split across
  both roads win 12 of 50, so footmen are limited to 20 (22 still won
  none). Budget and keep HP are unchanged. The briefing gained "in
  front" ("Send something that can take a beating, in front."), since
  the player's other tries sent footmen first or mixed in. Tests:
  ParArmyTest's naive army became "20 footmen (the level's limit) split"
  (24 can no longer be bought), and its whole-budget helper now buys
  each kind up to the level's limit before the next cheapest (on every
  other level it buys the same units as before). New: a Kill Zone group
  (par army wins on North too; footmen first loses on either road; rams
  and footmen on different roads lose; the footman limit).

## Phase 8: see the battle

- **The owner's answers to the Phase 8 design questions (2026-12-13).**
  The HUD goes in a side panel beside the board, not over it. Range rings
  show for every tower while planning and only for the hovered tower
  during the battle. The smallest window the game supports is 1280 × 720.
  Health bars show over hurt units, towers and gates (only once
  something has taken damage).
- **The panel is on the left, 360 px wide, set by the game.** Left puts
  the deploy buttons next to the spawn edge. The width lives in
  `Render.Layout.panelWidth` and is written into the panel's style, so
  the canvas's size and the panel can't disagree. The game's title moved
  into the top of the panel; the list of levels keeps its old layout and
  may scroll.
- **The camera is fitted, not tuned by eye.** It keeps the 55° tilt and
  40° field of view, and is aimed and pulled back step by step so the
  board, its rim of ground and the tops of the keep, towers (every
  wave's) and gates span 94% of the canvas's width or height and sit at
  its middle. A camera that ignores the window's shape can't fill
  windows of different shapes. One test changed because of it: "the
  center of the screen picks the tile the camera is aimed at" became
  "picks a tile near the middle of the board (within a fifth of its
  length, or one tile)", because centring the picture moves the aim
  south on a long board.
- **High DPI through supersampling, capped at 2×.** elm-3d-scene's
  supersampling draws a bigger buffer while keeping the canvas's CSS
  size, which is exactly "draw at the device's resolution, keep the mouse
  in CSS pixels". The scale is the device pixel ratio kept between 1 and
  2: a 3× screen would draw nine times the pixels for little gain. At 1×
  the scene still multisamples, as `Scene3d.sunny` did. The ratio is read
  once at the start (no port); see OPEN-QUESTIONS.
- **Range rings: "planning" includes the break between waves**, since
  the player orders the next wave then. After the end it is the
  battle's rule (hover only). A ring is one shared flat mesh scaled to
  the range, so a longer range has a slightly wider line (4% of the
  radius); a ring may run past the board's edge, which is where the
  tower's reach really ends.
- **Health bars read by length and brightness.** A light fill on a dark
  strip, not green on red, so colour-blind players read them. They sit
  over a tower's full height, so a bar doesn't sink as the tower shrinks.
- **Units stopped fading to grey when hurt.** The bar shows that now,
  and fading would undo the colour check (a hurt footman faded towards
  the ram's dark brown).
- **Unit colours are checked by a test**, not by eye: `Render.UnitsTest`
  simulates protanopia, deuteranopia and tritanopia (Machado 2009) and
  wants every two kinds at least 15 apart in CIELAB, and every kind 15
  from the lane and tar. The threshold is a judgement call: 15 is
  plainly different side by side; the shapes carry the rest.
- **A unit faces the way it walks**, worked out from its lane around its
  position, so the ram's log and the shield point ahead on lanes that
  turn north or south.
- **Restart selects the level's first unit again** (owner's choice
  after the Phase 8 player review, which restarted and sent 15 scouts
  thinking footmen were selected). Before, Restart kept the selection.
  The speed is still kept: that's a preference, not a per-game choice.
- **The layout check reads pixels.** `tools/browser/layout.mjs` decodes
  a screenshot of the canvas in the page and measures the box around
  everything that isn't the background, so it checks the board as drawn,
  not the camera's own sums. It hides the dev server's Elm debugger
  badge first, which sits over the board's corner.

## Phase 9: ship it

- **The owner's answers to the Phase 9 design questions (2026-12-13).**
  Saved progress goes in `localStorage` through a port: **the owner
  approved one port under hard rule 5** (the game sends the progress
  out to be saved; saved progress comes in once, through the flags at
  start). The game is hosted on GitHub Pages at
  `https://andrew-schutt.github.io/forlorn-hope/`, deployed from CI. It
  is desktop only for now and says so on touch and small screens; touch
  support comes later (OPEN-QUESTIONS). The hosted build hides the
  frame-time readout button; the F key still turns the readout on.

- **Saved progress is the won levels' names**, stored as
  `{"version":1,"won":[...]}` under `forlorn-hope.progress`. Names, not a
  count, so adding or reordering levels later doesn't shift what a save
  means; the version lets a later format be refused rather than misread.
  A name the campaign can't count yet (a won level after an unwon one, as
  when a level is inserted mid-campaign) is kept and saved again, not
  dropped, and counts once the levels before it are won (the Phase 9
  review found the first version dropped them on the next save).
  An unreadable or missing save means nothing won. Saving happens whenever
  the won names change, so it needs no "save" button. `update` returns an
  `Effect` value (turned into the port's `Cmd` at the edge) because a
  `Cmd` can't be inspected in tests.
- **"Reset progress" asks first** ("Yes, forget my progress" / "Keep my
  progress"): unlike Restart or Back to levels, it destroys something that
  took hours. It shows only once something is won.
- **The saved-progress browser check runs in CI** (`progress.mjs`, for pull
  requests into `main`, beside the level runner and layout check): the
  port and `main.js` can't be seen by elm-test. A new check, not a change
  to an existing one.
- **Hosting: GitHub Pages, deployed by the `check` workflow.** A `deploy`
  job `needs` both the check and the browser-checks job and runs only for
  pushes to `main`, so only a change that passed everything goes live;
  `tools/ci/deploy-guard.mjs` (part of `tools/check.sh`) fails if the job
  loses either condition. The build passes `--base /forlorn-hope/` (the
  site's path); local builds keep `/`. `localStorage` is per origin, and
  `andrew-schutt.github.io` is shared by all the owner's Pages sites, so
  the key is `forlorn-hope.progress`, not a bare `progress`.
- **Player-facing level text lives in `Game.Level`**: names, briefings,
  the gate and tar descriptions, and now the chapter titles. It isn't
  rendering, so the split allows it, and keeping the chapters beside
  `Level.all` lets a test check they agree.
- **On `main`, a newer push doesn't cancel the running CI**
  (`cancel-in-progress` is false there): every run on `main` ends in a
  deploy, and cancelling one could leave the site on an old version if the
  newer run failed. Other branches still cancel.
- **The deploy job loads the build it publishes**: `vite preview` at
  `/forlorn-hope/`, then `progress.mjs` against it, before uploading. The
  other browser checks run on the dev server, which never uses that path.
- **Page polish.** The hosted game hides the frame-time button through a
  `devControls` flag that `main.js` sets only on the dev server; missing or
  wrong, it is off, so the safe default is the hosted one. The favicon is
  a hand-drawn SVG keep. The link-preview image (`public/social-preview.png`)
  is a 1280 × 720 screenshot of Two Roads mid-assault, taken in headless
  Chrome with the dev-only badge and button hidden; retake it when the
  game's look changes. "How to play" is five lines folded under a
  `<details>` on the list, so the list still fits the window.
- **"Desktop only" is a note, not a wall.** (Removed on 2026-12-20, when
  the game was made to work on phones; see "Phones and touch".) On touch screens (`pointer:
  coarse` or `hover: none`) and in windows smaller than 1280 × 720, a note
  at the bottom says the game is made for a desktop with a mouse and that
  hovering won't work; it has a Close button and the game still runs, since
  tapping to deploy does work. It is plain HTML and CSS in `index.html`,
  outside the Elm app.
- **No WebGL means no game, and a message saying so**, checked once at
  start in `main.js`. The Elm app isn't started at all then: every level
  needs the 3D board, and the list alone would only lead to blank boards.
- **Test fixtures can't fall back** (Phase 9 groundwork). Every fixture
  level used to be built with `Level.fromDefinition ... |>
  Result.withDefault someShippedLevel`, so a rejected definition quietly
  became another level (Phase 8 found gate tests passing with no gate).
  Fixtures are now `Level.Definition`s, and tests reach the level through
  `tests/Support/Levels.elm`: `build` (runs the test on the level, or
  fails it naming the problems), `accept` (the level or the rejection,
  for helpers that compute data; their tests expect `Ok`), and `describe`
  (for tests made from a level, such as fuzzers: a rejected definition
  turns the group into one failing test). Each file's "every fixture
  level here was accepted (none fell back ...)" test became "every
  fixture level here is accepted", which builds each fixture by name. The
  one exception is `Support.Levels`' small campaign (`first`, `second`,
  `third`): plain values used about 170 times, so they keep a fallback,
  and `Support.LevelsTest` checks each kept its own name.

## Phase 10: decisions in the assault

- **The owner's answers to the Phase 10 design questions (2026-12-15).**
  - **One commander ability: rally** (units in an area walk faster for a
    few seconds). Smoke and volley are not built; they stay on the
    Phase 6 menu.
  - **Rally is paid from the budget**, like a unit, with a short cooldown
    so it can't be used twice at once. Each use is a trade against the
    army.
  - **On existing levels from some point in the campaign, and a teaching
    level only if rally needs one.** Every par army is re-checked, and the
    naive armies must still lose with rally used.
  - **The responding defender waits for Phase 11** (campaign depth), which
    reworks the wave levels anyway.
  - **Reinforcements: wording first.** Its briefing says what wave 2
    brings as part of the briefing rewrite; its balance is looked at again
    only if the next player review still loses it.
  - **The queue becomes visible, with an undo**: the side panel shows the
    ordered units in order, and a unit not yet sent can be taken back out
    (Phase 8 and 9 player reviews).
  - **The Elm groundwork also splits `Main`**: the HUD and the level list
    move into their own modules (`Hud`, `LevelSelect`) with no change in
    behaviour, leaving `Main` as wiring (Phase 9 review 7.10).
  - Already chosen in Phase 8: one line of guidance saying units can be
    sent once the assault is under way.

## Phase 11: campaign depth

- **The owner's answers to the Phase 11 design questions (2026-12-18).**
  - **The ram becomes a gate breaker.** It keeps its toughness and gate
    damage, and its keep damage drops from 40 to about 10, so it is
    necessary at a gate and poor at the keep, and an army needs a mix.
    Ram limits are dropped where they are no longer needed (`SpamTest`
    decides). Chosen over a costlier, slower ram and leaving it as it is.
    The owner's playtest (2026-12-16) called the ram "overpowered but
    necessary".
  - **Four new levels at the end** (16–19), after Reinforcements: harder
    levels that mix most units and defenders, on new layouts, each with
    several winning armies. Chosen over six, and over moving existing
    straight-road levels onto new layouts.
  - **Each level's best result is recorded** (money left, units alive),
    saved with progress and shown on the level select screen. No stars:
    Phase 12's renown pays out from these records.
  - **The responding defender is built, and used on one or two of the
    new levels** that have waves and several lanes: the next wave's new
    towers go beside the lane the player used most. Reinforcements stays
    as it is.
  - **No branching roads:** for Phase 12 the owner chose several entry
    points over branching roads, so the new layouts use ways in from
    other edges, bends and crossings instead.
- **Groundwork: both remaining items, as planned (owner, 2026-12-19).**
  Before the last two groundwork items, the owner was told that tower and
  gate ids add little over tiles (the level already makes every tower's
  and gate's tile unique) and can't promise a gate still exists (a broken
  gate leaves the battle, so for the rest of that tick its attackers hold
  the id of a gate that is gone; they walk on the next tick). The owner
  chose to do both the ids and the HP type anyway. The ids are in: towers
  and gates live in maps by id, units and catapult shots hold ids, and
  new fuzz checks say no two towers or gates share an id, a tower keeps
  its id, and no unit saps a tower the game doesn't have.

- **The ram is a gate breaker (2026-12-19).** Its keep damage went from
  40 to 10; HP, speed, cost and gate damage are unchanged. Per coin it
  still does the most gate damage of any unit, and at the keep it does
  less than half a footman's damage per coin (`UnitTest`, "the ram is a
  gate breaker"). Six levels relied on rams hitting the keep and were
  re-tuned, each keeping its lesson (`ParArmyTest` checks the lesson,
  not only the par army):
  - **Two Roads** now really teaches reading the defence: the archer at
    (11, 6) moved to (12, 2), so two towers watch only the North road
    and four the South. 24 footmen win on North, lose on South or split.
    The budget went from 200 to 240. Chosen by the owner over keeping
    the roads even ("Uneven roads"). The ram limit stays (dropped
    2026-12-25, below).
  - **Kill Zone**: keep 120 → 90, budget 240 → 330, footman limit
    20 → 18. 5 rams then 18 footmen win on either road; footmen first,
    a split, or one ram fewer lose.
  - **The Gatehouse** keep 120 → 60, **Shield Wall** 60 → 40, **Heavy
    Bolts** 80 → 70, **Boiling Oil** 60 → 30: the same armies win and
    lose as before.
  - **The rally test moved from a Kill Zone copy to Boiling Oil as it
    ships**: with the new numbers the Kill Zone copy no longer needed a
    rally. On Boiling Oil, 4 rams then 3 shieldbearers win 0 of 20
    without a rally and at least 15 with one.
  - **Ram limits stay where they were for now.** `SpamTest` still passes
    with them; whether any can go is left for the level work later in
    the phase (2026-12-25: five went, below).

- **New layouts (2026-12-24).** A lane may now start on any edge of the
  board, not only the west one, and two lanes may cross, but only at
  right angles with both walking straight through. Sharing a stretch, or
  meeting where one turns, starts or ends, is still rejected: that would
  be a merging road, which the owner left out. Two choices here:
  - **A click on a crossing sends nobody**, because it could mean either
    road; every other tile of both roads works as before. Guessing would
    sometimes spend money on the wrong road.
  - **No gate on a crossing**, since it would bar two roads at once.

- **Level 16, Crossroads (2026-12-24),** the first of the four exam
  levels. The West road is short, with a 300 HP gate beside a cauldron;
  the North road goes round over tar, under two archers and a lookout; a
  ballista watches where they cross. All seven units are offered, budget
  280, keep 100. Tuned with the army search until each road had its own
  winning armies, no single kind won, and nothing won much below the
  budget. **Catapults are limited to 2** (as rams are to 4), because 6
  catapults alone won down either road.
- **The side panel packs tighter in short windows (2026-12-24).** With
  seven units and six kinds of defence, Crossroads' panel needed 864 px
  of a 720 px window. In windows up to 800 px high, without a touch
  screen, its text is 12 px (was 13), its buttons are slimmer and the
  defenders list uses the panel's full width. Nothing is hidden, and
  taller windows look as before. Chosen over offering fewer units, since
  the other exam levels will need the room too.
  **Start assault, Pause and Restart stay pinned at the panel's bottom**
  when the panel has to scroll: with an army queued, Start assault was
  pushed out of sight on Crossroads, at 1440 × 900 too.

- **The responding defender: "the reserve" (2026-12-25).** The owner's
  rule: a later wave's new towers go beside the lane the player used most.
  Built as towers held in reserve, with one tile per lane; the other new
  towers of a wave stay fixed. Reinforcements is unchanged. Choices made
  while building it:
  - **"Used most" counts units, not money, over the whole game so far.**
    Units still count once dead; an order taken back doesn't. A tie goes
    to the lane listed first.
  - **An addition to the owner's rule, approved by the owner (2026-12-25):
    with fewer than 10 units sent in all, the reserve goes up beside every
    road.** Without it, one scout
    down one road and everything else down the other in wave 2 won
    whatever the towers were, because a held-back crowd beats a split
    defence. A real feint still works. Limits and placing the reserve at
    the start of wave 2 were tried or worked through first; each only
    moved the loophole.
  - **The game says where it is heading.** The panel shows "Reserve heads
    for: West" (or "every road") as orders are given, and the break says
    where it went, so the player can plan a feint instead of guessing.
- **Level 17, The Reserve (2026-12-25),** is the first level to use it.
  The keep is in the middle with a road from each side, so towers beside
  one road do little for the other. Footmen (18), scouts (10) and priests
  (3) are limited, each because one army past that limit won whatever the
  defender did; a test shows all three. Rams and catapults have no limit
  here: none of the armies tried without one needed it.
- **The panel again (2026-12-25).** The Reserve's seven units, six
  defenders and wave lines needed 960 px of a 900 px window. In windows up
  to 900 px high, without a touch screen, the defenders list now goes under
  its label and uses the full width (before, only up to 800 px), and the
  tar line is shorter ("Halves units' speed. Nothing can destroy it.").
  Other levels get the same list and tar line.
- **Level 18, The Watch (2026-12-25).** One assault. The keep is on the
  north side; a road comes from the south over tar, and one from the east
  through a gate. A lookout stands beside each road, where sappers can
  reach it. Each road has its own answers, and a test shows that a plain
  army that mostly fails gets through once the lookouts are gone.
- **Level 19, The Last Keep (2026-12-25),** ends the campaign: three roads
  from three edges, every kind of defence, two waves and a reserve that can
  answer only one road. Two choices made while building it:
  - **Two waves, not three.** In a three-wave version, the towers piled up
    by wave 3 stopped nearly everything, so the last wave decided nothing
    unless the player had hoarded for it.
  - **One road twice is hard, not impossible:** the search found one
    winning army each for South twice and East twice.
  Both levels limit **catapults to 2**, because 4 of them won too easily;
  a test shows it for each. Rams have no limit on either.
- **Ram limits go where they are no longer needed (2026-12-25),** as the
  owner decided on 2026-12-18 ("`SpamTest` decides"). With every ram limit
  removed, rams alone won only Kill Zone and Boiling Oil, so those two keep
  theirs (5 and 4) and Two Roads, The Long Way, The Gatehouse, Shield Wall
  and Crossroads have none now. Their lesson tests pass unchanged, and the
  army search found no cheap or one-kind win on them. `SpamTest` now also
  checks that exactly those two levels limit rams, and that they need to.
  HUD tests still play Two Roads as it ships; the limit's own HUD tests
  already used a level made for them.
- **Best results (2026-12-25).** A won level's card shows, for example,
  "Best: 40 budget left, 12 survived". Choices made while building it:
  - **"Survived" means no tower killed it.** A unit that strikes the keep
    leaves the field, so counting only units still on the road would show
    about 0 after most wins. Units that struck the keep count, in every
    wave; units still waiting to enter don't, since they risked nothing.
  - **The two numbers are separate records** and may come from different
    wins. One record for a whole win would need a rule for weighing money
    against lives, which is Phase 12's renown to decide.
  - **The save format is still version 1**, with an added part. Older saves
    keep their wins (and show no best until the level is won again), and an
    older copy of the game can still read the wins in a new save.
- **You must win to advance (owner, 2026-12-26).** The player review
  suggested opening the next level after a few losses at The Gauntlet; the
  owner said no.
- **Out of Reach is harder (owner, 2026-12-26):** its keep goes from 60 to
  110 HP; nothing else changes. The owner asked for it because catapults
  alone won with 70 of the 250 budget left. The budget buys 5 catapults at
  most, and each takes 20 from the keep, so they can no longer win alone.
  The winning army is now 3 catapults, a shieldbearer, then 9 footmen (50
  of 50; it was 3 catapults then 11 footmen). Timing matters now too. Wins
  of 20, with the footmen sent this long after the catapults:

  | Army | together | 4 s | 8 s | 12 s | 30 s |
  | --- | --- | --- | --- | --- | --- |
  | 3 catapults, then 11 footmen | 7 | 16 | 20 | 20 | 20 |
  | 4 catapults, then 7 footmen | 1 | 1 | 20 | 20 | 20 |
  | 2 catapults, then 16 footmen | 6 | 20 | 12 | 2 | 4 |
  | 1 catapult, then 20 footmen | 0 | 0 | 0 | 0 | 0 |

  At 120 HP the winning army won only 13 of 20. Two more towers were tried
  instead: every army tried lost.
- **You point at what you see (2026-12-26).** Pointing at or tapping a
  tower's top used to mean the ground tile behind it. Now it means the
  tower, whose box is as tall as it is drawn (`Picking.pointedAt`,
  `Structures.solids`). So a click on a tower's top never sends a unit up a
  road the tower hides; the rest of the road still does. While Rally is
  aimed the ground counts, as before, so a tower can't take the aim. Rubble
  is flat enough to count as ground.
- **Tighter panels and a wider list, for fonts wider than a Mac's
  (2026-12-26).** GitHub's Linux runners found the list of levels up to 37
  px too tall for 1280 x 720 and The Reserve's panel 15 px too tall at 1440
  x 900, though both fit on a Mac. In windows up to 900 px high the panel's
  "Forlorn Hope" now sits beside the level's name and its rows are closer;
  the list may be 1240 px wide (was 1100) so results don't wrap, and is
  packed closer in windows up to 800 px high. Everything now fits in
  Verdana too, which is wider than the runners' font (`FONT=Verdana`,
  `tools/README.md`).
- **A random seed per visit (2026-12-25)** comes in through the flags, and
  each game in the visit carries on from it. Tests, and the dev server's
  `?level=` pages that the level runner uses, keep the fixed seed 2026.
- **Shorter defender descriptions (2026-12-25).** The Last Keep lists seven
  kinds of defence, and its panel was 52 px too tall for a 720 px window.
  The archer, cauldron and gate lines now fit one line each ("Quick, light
  shots at the nearest unit.", "Scalds every unit close to it at once.",
  "Stops units until it falls. Rams break it fastest."), on every level.

## Gates that are rebuilt (2026-12-26)

**Built as a trial on branch `rebuilt-gates`; the owner decided to keep it.**
The Phase 11 player review won five levels with one plan: breakers first,
wait, then footmen. The owner: waiting is the strategy, but what could it
cost? On Crossroads the gate is now rebuilt at full HP 15 s after it falls.

- **It can't close on a unit in its gateway.** It waits until the way is
  clear, so a steady stream of units holds it open.
- **The clock keeps running with the field empty** while a gate is being
  rebuilt; otherwise the game would stop and waiting would stay free. Once
  the gate stands, the assault stalls as before. During the break between
  waves nothing is rebuilt.
- **What it does,** wins of 10, with 4 rams and 4 shieldbearers down West,
  then 8 footmen sent this long after the gate falls:

  | Gate | sent together | 0 s | 3 s | 6 s | 10 s | 20 s |
  | --- | --- | --- | --- | --- | --- | --- |
  | stays broken | 10 | 6 | 10 | 10 | 10 | 10 |
  | rebuilt after 20 s | 10 | 6 | 10 | 10 | 10 | 0 |
  | **rebuilt after 15 s** | 10 | 6 | 10 | 10 | 0 | 0 |
  | rebuilt after 9 s | 10 | 6 | 9 | 0 | 0 | 0 |

- **What it doesn't do:** 4 rams, a long wait, then 16 footmen still win 9
  of 10. Those rams die before the gate falls, and damage to a standing
  gate is never repaired. On Boiling Oil, Shield Wall and The Gatehouse a
  rebuilt gate changed nothing for the same plan, so it isn't used there.

## Phase 12: the attacker's campaign

Planned on 2026-12-16 after the owner's playthrough of the whole
campaign (`PLAYTESTS.md`): spam won the early levels, the ram is
overpowered but necessary, new units felt optional, and the skill was
the sending order; Kill Zone was fun because it stretched their unit
mix. They want performance to carry from level to level, like
upgrading towers in a tower defense game, and control over where
troops enter. Their answers:

- **A won level pays renown**, a reward for how well it was won, not
  leftover cash or surviving units. Renown is never lost, and replaying
  a level pays only the improvement on its best. Chosen over carrying
  cash (a poor win could leave the player short later), veterans
  (hardest to balance), and renown plus veterans.
- **Armory upgrades are a choice of one of two** at each step, so
  armies end up with different builds. Chosen over simple tiers
  (every army the same) and upgrades that only unlock abilities.
- **Deployment control: several entry points and Hold and Charge.**
  Where soldiers enter, and which type enters where, should matter.
  Branching roads and reordering the queue were not chosen.
- **A new phase after Phase 11**, which stays as planned. Juice moves
  from Phase 12 to Phase 13. Older entries here, and the reviews,
  still call it Phase 12.

The roadmap's Phase 12 has the plan. Its design questions were put to
the owner when the phase started, on 2026-12-26. Their answers:

- **Three goals a level, 1 renown each:** win it, finish with enough
  budget left, and bring enough units through alive. The targets are set
  per level and shown before playing. Chosen over a running score and
  over paying for wins alone.
- **Free swaps between levels.** Renown spent in the armory comes back in
  full, so no build is a trap. Chosen over final choices.
- **Later levels may expect some upgrades**, tuned for the renown plain
  wins alone would have paid by then, with any sensible build. Chosen
  over keeping every level winnable with none.
- **Two upgrade steps per unit kind**, each a choice of one of two, and
  new kinds come free with their level.
- **Two parts, each with its own reviews and pull request.** Part one:
  renown, the armory, a job for every unit. Part two: entry points, Hold
  and Charge, and the campaign retuned.
- **Part two: the choice of entry starts at Two Roads** (level 2), and
  Hold and Charge are per entry; mustered units can't change entry.
- **Towers slowly upgrade over the levels** (the owner's idea, the same
  day), for variation and challenge, and with different difficulties in
  mind "eventually". Planned as a rank on each tower a level places. The
  rise from level to level is part of part two's retune, so the levels
  are balanced once, against both sides' upgrades. Difficulty settings
  are not planned yet; ranks are meant to leave room for them.

### Phase 12, the new towers (2026-12-27)

The owner asked for more towers (cannon, electric, mortar, long-range
sniper) that need sappers and a mixture of specialised troops to bring
down, combinations "where the sum of the parts is greater then the
individual pieces", and levels that several strategies can solve but that
have a core one. They agreed to all four of these:

- **You choose which tower sappers attack.** Today they stop at the first
  one beside their road, so a cheap archer tower shields the important one.
- **Sappers are the best answer on most of the new levels and required on
  only one or two.** Requiring them everywhere would leave one strategy.
- **Four short new levels, one a tower, then the later levels reworked**
  around the combinations.
- **An early win no longer counts the next wave's unspent money** towards
  the "budget left" goal, which it made almost free. (Reverses part one's
  choice below.)

The order was agreed too: ways in with Hold and Charge, then the towers,
then ranks and the retune, each with its own reviews and pull request. The
owner's "splash damage effects where attackers slow down" was taken to mean
that splash towers belong where attackers slow down, not that splash slows
them; they were told so and agreed.

### Phase 12, part two: Hold and Charge (2026-12-27)

- **An entry is a road's first tile.** Levels already have one road for each
  way in, with the defence uneven between them (Two Roads onwards), so
  choosing where to enter needed no new kind of level. What was missing was
  control of when each group goes in. New ways in come with the levels of
  parts three and four.
- **Hold and Charge are on every level,** the one-road levels too: gaps
  between groups matter there as well. The owner's "the choice of entry
  starts at Two Roads" still holds, since The Approach has one road.
- **Charge sends the group and the road goes on holding.** With a plain
  on/off switch, the next group would trickle in behind the first unless
  the player pressed Hold again at the right moment. Pressing Hold again
  opens the road.
- **A wave can't end while units are held.** Held units neither carry over
  nor vanish: the wave waits for a Charge, a take-back or, since part four, the
  end of the time for holding.
- **Fifteen held units are drawn** at an entry, on the rim of ground outside
  the board; the button counts them all. A banner beside each road is green
  while it is open and red while it holds.
- **Telemetry** gains `entry.held`, `entry.opened` and `entry.charged` (with
  how many units); the privacy page says so.

### Phase 12, part one: what was built and chosen (2026-12-26)

- **Prices: 3 renown for a first step, 5 for a second.** Everything costs
  56 of the 57 a perfect campaign pays; plain wins alone pay 19. Upgrades
  never change what a unit costs, so a budget buys the same army trained
  or not.
- **"Budget left" counts all the money not risked:** the budget, orders
  still waiting to enter, and the budgets of waves never needed. Otherwise
  winning early, or with units queued, would score lower than spending it.
  Best results count it the same way.
- **Renown is worked out from wins and goals reached, not stored.** Saves
  from before this phase earn it from the best results they hold.
- **Every goal can be reached with what plain wins alone have paid by
  then** (1 renown a level), at most two kinds trained: `GoalTest` has an
  army for each goal that manages it on at least 18 of 20 seeds. Nine
  levels need no training for either goal. A level's two goals usually
  need different armies.
- **Only unit kinds already met can be trained,** those offered on won and
  open levels, so the armory doesn't give away what is coming.
- **Rams alone still never win, however they are trained** (`SpamTest` now
  tries all seven trainings on every level that offers rams). To get there:
  - the ram's upgrades were made smaller while testing: Covered roof +20
    HP (first +40), Greased wheels +0.2 speed (first +0.3), and Long ropes
    (gate blows 0.25 s sooner) in place of 5 more keep damage;
  - **Shield Wall**: keep 40 → 60, budget 240 → 260. The par army is 4
    rams, 4 shieldbearers, then 6 footmen (was 4).
  - **Boiling Oil**: keep 30 → 45, budget 240 → 280. The par army is 4
    rams, 5 shieldbearers, 6 footmen (was 4 and 4). Keeping money for 4
    rallies now means 4 rams and 5 shieldbearers, who win 0 of 20 without
    rallying and at least 15 with it.
- **Not done in part one: single-kind armies other than rams.** The roadmap
  asks that no army of one kind wins any level at any training. Many still
  do (OPEN-QUESTIONS, "One-kind armies that win"). Fixing that means new
  budgets and defences on most levels, which part two changes anyway for
  entry points and tower ranks, so it is part of that retune.
- **Telemetry** gains `armory.opened`, `upgrade.chosen` and
  `upgrade.given_up`; the privacy page says so.
- **Check changes, all additions:** the fuzz invariants play half their
  games with a randomly trained army and check that every unit's numbers
  match its training; `SpamTest` tries trained rams; `GoalTest` is new;
  `progress.mjs` checks the armory in the real page. `progress.mjs`'s
  expected save after a reset has the two new parts, both empty.

**After the code review** (`docs/reviews/2026-12-26-phase12-part1-armory.md`):

- **A trained kind always stays in the armory,** even if a level added later
  locks the levels it came from, so its renown is never stuck.
- **Upgrades show the number before and after** ("30 → 45"), and the HUD
  names the selected unit's training: nine upgrades change a number the
  unit's description doesn't show. To make room, the planning hint and the
  goals line got shorter, and the hint is 12 px in windows up to 800 px high.
- **"Budget:" shows the savings after a victory,** the figure the victory
  text and the goal use.
- **`level.won` also reports `budget_left` and `survivors`,** to show whether
  the goals are well set. The privacy page says so.
- **Checks made stronger:** `NoRenderingInGame` also forbids `ArmoryScreen`,
  `Session`, `BoardView` and `Telemetry` in `Game.*`; `layout.mjs` plays
  with a fully trained army.
- **Left as they are, on purpose:**
  - *An upgrade's type doesn't say which kinds can use it* (2.1). A type per
    kind would mean seven near-copies of the same code; `ArmoryTest` checks
    that every upgrade changes its own unit by exactly what it says.
  - *`Game` and `Battle` each hold the upgrades, and a unit holds its
    ability's numbers twice* (2.2, 2.3). Each copy is set in one place and
    never changed, and the fuzz invariants compare units with the game's
    training. Part two changes `Battle` for tower ranks: look again then.
  - *The armory view uses two `Maybe`s for a kind's steps* (2.4). Local to
    drawing; the campaign checks every choice again.
  - *A level's budget goal can be more than it ever pays* (2.5). `GoalTest`
    proves every built-in goal reachable, and there are no other levels.

**After the player review** (`docs/reviews/2026-12-26-phase12-part1-armory-player.md`):

- **A victory says what the level has paid and what there is to spend.** It
  gives the level's total, not what this win added, so nothing new is stored.
- **The goals line uses the level list's diamonds,** ◆ earned and ◇ not,
  since ticks looked like progress in the current run.
- **"Give up both"** on a first step when the second is taken too.
- **Hovering a tower gives its damage;** the sapper's and catapult's
  descriptions, and Reinforcements' briefing, no longer mislead.
- **Balance is left to part two's retune,** which changes every late level
  anyway. OPEN-QUESTIONS has the measurements ("What the player review found
  for the retune").
- **Speed checked with units carrying their own numbers:** `stress.sh` on an
  Apple M4 averages 16.7 ms a frame with 200 units in all three modes.

After part two's two reviews (2026-12-27):

- **A held unit belongs to its road's entry in the code,** so "held at an open
  road" can't be written. The queue therefore lists held units road by road,
  no longer in the order they were ordered across roads.
- **The button says "Holding" while a road holds,** and its tooltip and How to
  play say that Charge leaves it holding and that pressing it lets everyone
  in. Charge no longer claims to send units in "together": they walk in one
  behind the other, like any others.
- **Held units are drawn at 60% size,** in two ranks of seven, so they stand
  apart and off the road. The count on the Charge button is exact.
- **Not changed:** stopping a charge halfway still takes two presses (pause
  first to be sure nobody slips in). On The Last Keep in a 1280 x 720
  window, a long queue still makes the panel scroll, with the controls kept in
  view. The two fallbacks in `Game.Armory` and one in `Render.Entries` that the
  review names stay: the types would have to change a lot to be rid of them.
- **The quick check is slower than the "about 5 s" the docs give** (61 s in
  the review, on a busy machine), mostly the new long games. Leaving them out
  of it changes a check command, so that is the owner's to decide.
- **The weekly sieges' changed setup** (see "The weekly fuzz run", part one)
  was the builder's fix for a run that had stopped working, not something the
  owner was asked about.

### Phase 12, part three: four towers that work together (2026-12-27)

- **A mortar's shell is aimed at where a unit stands, not at the unit,** and
  lands 0.75 s later. Everything else hits at once. That is what makes it
  good over tar and gates and poor against scouts, with no special rule.
- **A spark jumps 0.7 m, and units march 0.75 m apart.** So a column in good
  order loses one unit's worth to a storm spire, and a crowd loses five. At a
  bend a column is closer together than that, so a spark can jump once there.
- **The taunt works on all four,** as on the archer and ballista: a
  shieldbearer turns the cannon's line, the mortar's aim, the spark's start
  and the sniper's eye. Only the cauldron ignores it.
- **Marking a tower** is a click on it, or a button in the panel, which
  needs no aim and works from the keyboard. The mark is one tower for the
  whole army, not one per sapper: orders stay per road, as with Hold.
- **Sappers already at work leave** when a tower further on is marked. The
  other way round, a click would seem to do nothing.
- **Four levels after Reinforcements:** Down the Barrel (cannon), Falling
  Fire (mortar), The Storm (spire) and The Marksman (sniper), so the campaign
  has 23. "The hard road" is split in two chapters, "Engines of war" and "The
  last lines". Old saves keep their wins: progress counts levels won in order,
  and later wins return once the new levels are won.
- **Sappers are needed on one of the four** (The Storm: every army found
  that wins has some) and are the best answer on two; Falling Fire has none.
- **The Marksman is where marking decides the level.** A sniper alone isn't
  worth destroying, so it guards a cannon, out of a sapper's reach, with empty
  lookouts on the way to waste the sappers' time. Three sapper armies win 20
  of 20 with the cannon marked and none without.
- **Range rings stop at the edge of the ground.** The mortar's and sniper's
  ran off the canvas. Drawing the board smaller to fit them would have cost
  those levels some size; nothing can stand out there. So a level's rings are
  built once with its board, no longer one shared ring scaled to size.
- **Who the sappers attack is a button beside Rally,** labelled with the
  tower. With a row of its own, The Last Keep's panel no longer fitted with
  every road holding. Buttons in short windows are 2 px less tall.
- **The mortar does 20 damage, not the 30 first planned.** At 30 a shell
  killed footmen outright and almost nothing won; at 20 it needs an archer to
  finish the job, which is the point of towers that work together.

After part three's two reviews (2026-12-27):

- **Switching the mark lands no free blows.** A sapper sent to a tower across
  the road struck at once, so switching to and fro brought both down three
  times as fast. It now keeps the wait it had.
- **On a touch screen a tap only describes a tower.** Tapping is the only way
  to look there, and looking gave orders. The panel's button gives them.
- **The button names towers in the order an army meets them,** with a number
  only where a level has several of a kind, and a tower keeps its number when
  another falls. The button now comes before Rally, whose description it
  seemed to have.
- **A tower no sapper can reach says so** when pointed at, and the sniper's
  text says that a shieldbearer draws its shot.
- **A cannon shot leaves a trail of fire** along its line, and is shown for a
  third of a second, not the eighth that other shots get: nobody saw it.
- **The rule that a wave's units come from its queue checks two things again.**
  Part two swapped the count (no more units than were queued) for a check of
  road and kind and called that stronger; it wasn't in every case. Both are
  checked now.
- **"No single kind wins" is about untrained armies** in part three, and the
  test's name says so. With one first upgrade, footmen, scouts or shieldbearers
  alone win The Marksman and shieldbearers alone Down the Barrel. Part four's
  retune is where that is put right.
- **Range ring meshes are kept inside a function,** not a list. On the dev
  server Elm's debugger walks the whole model after every message, triangles
  included, and `stress.sh ... last-keep` had fallen from 60 to 11 frames a
  second. The published build has no debugger and stayed at 60. No unit test
  can see this; the stress check is what catches it.
- **Not changed:** a spire's shot takes up to five of the 32 places for shots
  (only the picture suffers in a very crowded fight), and a `Burst` is still a
  shot whose two ends are the same point; the roadmap gives shots a type of
  their own in Phase 13.

### Phase 12, part four: tower ranks and the retune (2026-12-28)

- **A rank is 40 more HP and 20% faster fire,** up to rank III (180 HP, 40%
  faster). It reads as a number in the panel ("Archer tower II") and as gold
  studs on the tower. A lookout's 25% is added to the rank's share, not
  multiplied by it, and a lookout's own rank only makes it tougher.
- **Ranks rise slowly.** Levels 1 to 11 have only rank I, so their numbers
  and lessons are unchanged. The first rank II towers stand on Tar Road
  (12). The four levels that teach a new tower go back to rank I, all but The
  Storm. Rank III is only in the two reserves (The Reserve, The Last Keep).
- **From Tar Road on, no army of a single kind wins, however it is trained.**
  `SpamTest` tries every kind with every full training, on every road, and
  every pair of roads where there are two waves. Before the retune, most
  of these twelve levels fell to one. Levels 1 to 11 still do in places
  (OPEN-QUESTIONS lists them): there it is the armory paying off on levels
  the player has already learnt.
- **More unit limits, each with its reason in a test.** Ranks alone
  couldn't stop a crowd of one trained kind without also stopping untrained
  mixed armies. Each limit from Tar Road on has an army in
  `SpamTest.forbidden` that wins without it and never with it, and a limit
  with no such army fails the test. Three limits the retune first added were
  taken out again because nothing needed them.
- **The last four levels are rebuilt around towers that work together,** a
  different pair on each road: a mortar over the queue at Crossroads' gate, a
  spire over its tar; a spire over The Watch's tar and a cannon at its gate; a
  cannon, spire and cauldron as The Reserve's answer; one of the new towers on
  each of The Last Keep's roads. Without the key tower, armies that never win
  on a road win nearly always (`CombinationTest`).
- **Untrained armies still win every level.** Each level's par army is
  untrained. Crossroads' North road is the exception by road: only
  trained armies were found to win there, while the West road wins untrained.
- **The later waves bring more money** (300 on The Reserve, 340 on The Last
  Keep, 200 before) because their second waves meet more and better towers.
- **Maces and Powder kegs add 3 keep damage a hit, not 5.** With 5, trained
  footmen or sappers took keeps by numbers alone wherever they were offered.
- **Money for a wave never played isn't "budget left"** (agreed with the
  owner, 2026-12-27). Winning in wave 1 saves what was left of wave 1's money.
  It is still a win, and still pays its renown.
- **Goals from Tar Road on were chosen again,** each reached by an army in
  `GoalTest` with training that plain wins would have paid for by then. Best
  results already saved stay, even where the old rules made them easier.
- **Crowded levels name their towers instead of describing them.** With seven
  kinds of tower, The Last Keep's panel ran 126 px past a 1280 x 720 window
  (the layout check caught it). Where the defenders list would pass seven
  lines, the towers are named on a line for each wave, and pointing at one
  says what it does. That is levels 20 to 23, where every kind has been met.
- **Crossroads' "waiting costs" is now shown with the mortar gone.** The
  mortar beats the slow gate-breakers that lesson was about whenever the
  footmen follow, so with it the test would show nothing about the gate.

After part four's player review (2026-12-28), which won all 23 levels:

- **A tower's description stays in view.** With a full queue on The Last Keep
  it ran off the panel's bottom at every desktop size, not only the one the
  player tried. It now shares the assault buttons' footer, which stays in view.
  **`layout.mjs` checks it** (an added check): it sweeps the pointer over the
  board in the two smaller desktop windows, and failed before the fix.
- **What a rank does is said in numbers** ("Gold studs: rank II, 40% more HP,
  20% faster fire"), and Tar Road's briefing introduces the studs.
- **Not changed, for the owner to choose** (OPEN-QUESTIONS, "What part four's
  player review asks"): waiting being free, ranks not changing plans, and The
  Last Keep being easier than The Reserve.

After part four's independent review (2026-12-28):

- **The Last Keep allows 38 footmen.** Footmen alone won it on 20 of 20 seeds:
  10 South to draw the reserve, then 42 East with the money saved. `SpamTest`
  missed it because it always spent all of wave 1's money in wave 1. It now also
  tries half of it, and 10 units. No other level had such a hole.
- **Its reserve is shown to matter again.** The retune had dropped half of a
  test: that armies which lose by using a road twice win there when there is no
  reserve. The reviewer found that most of its armies would have lost anyway.
  Five others now show both halves, the level's par army is a new one that does
  too, and saving everything for wave 2 with nobody in wave 1 is tried again.
- **Each unit limit's test asks for more.** The retune replaced four tests, which
  wanted about 18 wins of 20 without the limit, by one that accepted a single win.
  It now wants 18, lifts only the limit in question, and says where that
  can't be had: footmen without their limit win 6 of 20 on Tar Road, 11 on The
  Lookout and, with 6 scouts, 10 on Down the Barrel. Those three limits hold to
  the rule that no kind wins alone; they don't stop a sure thing. **The owner
  hasn't approved this looser number for the three,** nor the replacement of the
  four tests; both are in the report for them.
- **`layout.mjs` looks for the studs** (an added check): gold on the board
  exactly where the panel explains it. Nothing noticed when they weren't drawn.
- **The sapper text no longer tells phones to click:** it names the button first.
- **`SpamTest` has a CI machine of its own** (the part "spam").
- **Not changed:** `(Tower.stats kind).maxHp` keeps its name, since only
  `Tower.maxHp` reads it outside the tests. Keeping a sapper's wait when it walks
  on would change nothing, as no two stopping places are within a tick's walk.
  Tower numbers shifting at wave 2 is in OPEN-QUESTIONS.

After the owner's answers (2026-12-28), which replace what the list above says
about The Last Keep's limit and par army, and about the three footman limits:

- **Holding has a time limit in each wave:** 30 seconds of the assault on levels
  with one road, 45 where several groups have to be timed. Waiting costs nothing,
  as the owner asked. The time runs only while someone is held, is shown on the
  Hold button, and planning uses none of it. When it is up every road opens,
  everyone held walks in, and no road can hold until the next wave. Playing "clear
  the road, then charge" with trained armies showed that waiting past about 15
  seconds never helps, so the limit ends idling and takes no good plan away.
- **A road's buttons may wrap onto a second line.** The countdown made the
  Hold button wider, and with every road holding the panel was 1 to 10 px too
  wide on the CI machine, though not on a Mac, whose font is narrower.
  `layout.mjs` now also measures that panel with slightly wider letters (an
  added check), so it shows on any computer.
- **The Last Keep is harder for a trained army.** Its mortar, cannon and sniper
  are rank III and its keep has 170 HP, not 160. Of 180 feints by well-trained
  armies, 47 always win, down from 67 (The Reserve: 17 of 60). Untrained armies
  still can. The spire stays at rank II: at III hardly any plan won on the South
  road. **Its footman limit is gone again:** 52 footmen no longer win.
- **The three footman limits are tested over 200 games** (the owner: "go ahead").
  Footmen alone win 46, 81 and 42 of 200 without them; the test wants 30, and none
  with them. Down the Barrel's limit went from 17 to 16, as 17 still won 2 of 200.
- **Faster tests, none dropped.** The simulation does the same work in under half
  the time: a road keeps its bends and their lengths, tower numbers are constants,
  and a tick no longer rebuilds what nothing changed. 384 armies on all 23 levels
  end exactly as before. The biggest single tests are split by unit kind or by
  level, so that every core has work. On ten cores `check:quick` went from
  1 min 52 s to 43 s, and the full check, its parts side by side, from 5 or 6
  minutes to a little over 2. The owner asked for the quick check's list of
  files to stay as it is.

## Telemetry for Rastro (2026-12-18)

- **The owner approved a second port under hard rule 5 (2026-12-16).**
  The owner is building Rastro, an observability tool for JavaScript
  frontends, and chose this game as its first target, to find out how
  players behave: where they click and what they do. Two layers were
  chosen: the page's clicks, which Rastro records with no game code
  (including where on the board, scaled 0 to 1), and the game's own
  events, which only the game can name. The second needs the
  `telemetry` port (`src/Telemetry.elm`): the game sends, nothing comes
  back.

- **Which messages become events is a pure function, tested like
  `Effect`:** `Main.telemetry msg before after`. Player decisions are
  sent (choosing, leaving and restarting a level, selecting and ordering
  units, taking orders back, starting the assault, pause, resume, speed,
  aiming and using a command, and resetting progress). Frames, pointing
  at tiles, resizing, the tab and the frame-time readout are not: they
  are not decisions, and frames come sixty a second. A level is won or
  lost by the frame that ends it, so the outcome is found by comparing
  the game's status before and after a message. An action that changed
  nothing (a locked level, pausing while planning) sends nothing; orders
  and commands are sent either way, with `accepted` saying whether they
  were paid for. Every event on a level carries the level's name.

- **Dev server only, and only when asked.** `main.js` connects the port
  to Rastro when `VITE_RASTRO_DIR` names a rastro checkout; otherwise
  nothing listens and Elm drops what is sent. Rastro's packages are not
  published yet, so the game has no npm dependency on them, and CI, the
  level runner and the hosted game are unchanged. A production build was
  checked to contain no Rastro code, with and without the variable.
  Turning it on for real players waits for a hosted collector and a
  privacy note (Rastro's `docs/ROADMAP.md`, phase 6).
  **Changed 2026-12-26:** see the next point.

- **The hosted game records by default (2026-12-26).** The owner's
  choice, over a private link that recorded only them. Rastro's roadmap
  asks for a plain statement and an opt-out before players are recorded,
  so the list of levels links to `public/privacy.html`, which has both.
  The link shares the "Choose a level" row, so the list is no taller on a
  desktop. The choice is kept in localStorage; a browser that refuses
  storage couldn't keep it, so it isn't recorded. Only andrew-schutt.com
  records, so CI, previews and forks don't. The collector's address and
  its key are public in this repo, as they must be in every visitor's
  browser: the key only keeps stray traffic out, and a password protects
  the sessions. Rastro isn't published, so a bundled copy sits in
  `vendor/`. `tools/browser/recording.mjs` checks all this on a built
  game. It is run by hand, not in CI.

- **A visit survives a reload, and nothing recognises a returning player
  (2026-12-27).** Rastro can now carry a visit across reloads. The owner
  chose its `session` setting: a random number kept for the tab, dropped
  when the tab closes. The other choices were storing nothing, where a
  reload mid-level looks like one player leaving and another arriving, and
  a lasting number that recognises a player who comes back, which asks more
  of players than the questions so far need. `public/privacy.html` changed
  in the same commit, because it promised a new number on every page load.
- **Opting out now also works for the page behind (2026-12-27).** Pressing
  Back after turning recording off could bring the game back as it was,
  still recording. It now loads afresh, and turning recording off also
  forgets the tab's number. `tools/browser/recording.mjs` checks both.
- **Opting out reaches every open tab (2026-12-28).** A second tab with the game
  open went on recording while the privacy page said recording was off. It now
  stops at once and its level goes on. What it recorded in the few seconds
  before is still sent. Turning recording back on doesn't restart it there; the
  next page load does. `tools/browser/recording.mjs` checks this too.

## Phones and touch (2026-12-20)

The owner paused Phase 11 to make the game work on phones. It goes on
its own branch from `main`, so it can ship before Phase 11 ends. Their
answers:

- **A phone held upright puts the board on top** and the HUD below it,
  scrolling on its own so the board stays in view. Any window taller
  than it is wide does this (`Render.Layout.arrangement`). Chosen over
  asking the player to turn the phone sideways.
- **A phone held sideways keeps the side panel**, narrowed to 260 px
  below 1100 px wide so the board keeps most of the width; the HUD
  scrolls inside the panel.
- **Tapping a tower shows its description and range ring**, as
  hovering does with a mouse, until the next tap. Tapping a road still
  sends the selected unit. Chosen over a list of towers in the HUD. A
  click on a tile with nothing to do now points at it rather than
  doing nothing, so with a mouse a click does what moving there does.
- **On touch screens buttons are at least 40 px tall**, the page has no
  double-tap zoom (pinch zoom still works), and the page's height
  follows the phone's visible area (`dvh`), so the address bar doesn't
  hide the bottom. The level list goes to three columns below 900 px
  and two below 560 px.
- **The desktop-only note is gone** (owner, 2026-12-20), and its check
  with it; `touch.mjs` checks the game by touch in CI instead.

## Elm idioms, gradually (2026-12-13)

- **Each phase from 9 to 12 starts with an "Elm groundwork" step**
  (ROADMAP, "Bringing in Elm idioms"), so the code moves towards
  idiomatic Elm and stronger types in the parts each phase touches
  anyway, rather than in one rewrite.
- **Maps keyed by a custom type are records with a field per case**, not
  a package (`assoc-list`) or string keys: Elm's `Dict` can't take a
  custom type as a key, and a record makes the compiler ask for every
  case when one is added. First use: unit limits, in Phase 11.

## Simulation numbers

- **Seed 2026.** Fixed, so the same play gives the same game. Restart
  continues from the old game's seed, so replays differ but stay
  deterministic.
- **Spawn spacing 0.75 m, not 0.8 m.** At 1.6 m/s, 0.8 m is exactly 30 ticks,
  which put tests one floating-point rounding away from flaking.
- **Towers 8–12 damage every 40 ticks, keep HP 120.** The first numbers (6–10
  every 45) let every strategy win. These were tuned with what is now
  `tools/balance/run.sh`; see OPEN-QUESTIONS for what wins.

## Testing

- **Par-army tests guard balance.** `tests/Game/ParArmyTest.elm` plays
  whole games: on every level, a par army must win at least 18 of 20
  seeds and a naive army must win none (on Two Roads: 6 rams and 2 footmen
  on the North lane, and 20 footmen split across both lanes). A test also
  checks that every built-in level has an entry. Stronger towers (16–20 damage) make the first fail. The
  balance report and these tests play games with the same helper,
  `tests/Support/Siege.elm`. When balance changes on purpose, update the
  expectations and say why in the commit.

- **End-game coverage is enforced, not hoped for.** The campaign fuzzer
  plays whole games and uses `Test.expectDistribution` to require at least
  20% victories and 20% defeats. Random action sequences almost never ended
  a game (0 victories in 1000 runs), so the end-game invariants were
  silently untested before.
- **Key tests were mutation-checked.** The code was broken on purpose (no
  shot cap, seed ignored, farthest target, walking backwards, no budget
  condition for defeat, typo in `offsetX`, pause check dropped) and each
  break failed a test. That caught one picking test that passed for the
  wrong reason.
- **Board clicks aren't tested through elm-program-test.** A click that
  misses a lane produces no message, because the decoder fails on purpose,
  and elm-program-test treats a failing decoder as an error. The picking
  tests and `Level.laneAt` tests cover it in two halves, as the seed
  suggests.
- **The `Browser.Events` wiring is checked by playing,** because
  elm-program-test can only simulate port subscriptions.

## Verified outside the test suite

These come from running the real game, with the scripts in `tools/`.

- **Picking:** the hover highlight sits under the cursor at all four
  board corners and the center (`tools/browser/hover.mjs`).
- **Performance:** 200 units on the field held 60 fps (16.7 ms average, 18 ms
  worst) on an Apple M4 GPU in headless Chrome, and 47 fps with software
  rendering (`tools/browser/stress.sh`). The GPU figure was rechecked on
  2026-12-10 with the same result, and again after Phase 3 added gate and
  rubble meshes: 16.7 ms average, 19 ms worst. After Phase 4 added the scout:
  16.6 ms average, 18 ms worst. (The scout is the same shared block mesh
  as the other units, only smaller and yellow, so it adds no new kind of
  draw call; the stress scenario still orders footmen.) After the
  shieldbearer (also the shared block, taller and blue): 16.7 ms average,
  18 ms worst. After the sapper (green block) and the shrinking tower:
  16.7 ms average, 19 ms worst. Because the stress check orders footmen
  on a board without towers, a one-off run also put sappers on Two Roads
  with its six towers (spacing 0.05 m, 200 ordered, 160 on the field
  after 4 s, every walking sapper looking for its next tower each tick):
  16.7 ms average, 19 ms worst. After the catapult (slate block): 16.7 ms
  average, 19 ms worst; and the same one-off run with catapults (96 on
  the field after 4 s, each choosing a target every tick): 16.7 ms
  average, 19 ms worst. (The stress level has no
  gates; each gate is three more blocks, so even a few would not matter.)
  After the ballista (Phase 5): 16.7 ms average, 19 ms worst. The stress
  level has no towers, and a ballista is three shared blocks like an
  archer tower, with the same per-tick targeting work (one sort of the
  units in range), so no one-off run with ballistas was made. After the
  cauldron: 16.7 ms average, 19 ms worst. Its extra work is one pass
  over the field per unit a pour hits, once every 150 ticks: at the
  stress check's spacing a pour could hit about 44 units, about 9 000
  record updates every 2.5 s, so no one-off run was made. After the tar
  pit: 16.7 ms average, 19 ms worst. Every walking unit now works out
  which tile it stands on each tick (`Level.tileAt`, now `Lane.tileAt`, rebuilt the lane's
  tile list until Phase 11), even on a level without tar, so this run does include that
  work for 200 units; the tar mesh is one more draw call for the board. After the
  lookout tower: 16.7 ms average, 19 ms worst. Its extra work runs only
  when a tower fires (one pass over the towers to find a standing
  lookout in reach), and its mesh is three shared blocks like every
  tower, so no one-off run was made. After the war priest (Phase 6): the
  usual run (footmen and rams, no priests) 16.7 ms average, 19 ms worst.
  A one-off run with 188 priests on The Gauntlet's road (one archer
  left, budget 7000) first measured 39 ms average, 86 ms worst (26
  fps): the heal step looked up every unit's position again for every
  priest. With positions worked out once per tick it measured 16.7 ms
  average, 19 ms worst. (That run let the priests win before the frames
  were read; see the correction under "Every bug found in Phase 6". The
  valid re-measurement is below.) The priest is a box like every unit,
  so no new draw path. **At 2× speed (Phase 6 review fixes)**, with
  `stress.sh` now checking that the assault is still running: 200 units
  16.7 ms at 1× and 2×; 177 priests (keep made unbreakable) 16.7 ms at
  1× and 16.6 ms at 2×; worst frames 18–19 ms. The review's tick hot
  spots (tower targeting rebuilding lane paths, list appends) haven't
  failed a measurement, so they were left as they are; they're noted
  in OPEN-QUESTIONS.
- **A full game can be won through the UI** (`tools/browser/scenarios/victory.js`).
  Since Phase 2 the scenario plays the campaign from the start: it wins
  The Approach, follows "Next level", and wins Two Roads.
- **The whole campaign can be won through the UI**
  (`tools/browser/scenarios/campaign.js`): each level's par army, clicked
  in through the HUD, won all six levels in 112 s on the GPU (2026-12-10,
  after Drawing Fire was added), all seven in 135 s after Shield Wall,
  all eight in 149 s after Sappers' Road, all nine in 171 s after
  Out of Reach, all ten in 185 s after Heavy Bolts, and all eleven in
  205 s after Boiling Oil, all twelve in 222 s after Tar Road, and all
  thirteen in 235 s after The Lookout, and again in 238 s after the ram
  limits (with the new par armies; the HUD reads "Ram (cost 30, 0 left)"
  once the cap is used up). In Phase 6, all fifteen in 278 s, with
  Reinforcements' second wave ordered and started at the break.
- **Phase 8 was checked in the real game** (2026-12-13, GPU, Apple M4):
  `layout.mjs` passed all 75 layouts (15 levels at 1280×720, 1440×900
  and 1920×1080 at 1×, and 1280×720 and 1440×900 at 2×); `levels.mjs
  --speed 2` won all fifteen; `stress.sh` averaged 16.7 ms with 200
  footmen and with 177 priests, each at 1× and at 1440×900@2, and with
  every one of 200 units showing a bar (a throwaway change) at 2×. By
  eye: range rings on The Lookout and Heavy Bolts while planning;
  health bars over hurt rams and footmen on Two Roads; the new unit
  shapes on The Gauntlet, Out of Reach, Drawing Fire and Two Roads.
- **Reinforcements was checked in the real game** (2026-12-11, GPU): the
  break showed "Wave 1 is over and new towers stand", "Wave 2 of 2",
  budget 120, keep 60, four rubble sites on the road, the three new
  towers standing back from it, and a "Start wave 2" button.
  `levels.mjs` played both waves and won.
- **The Gauntlet was checked in the real game** (2026-12-11, GPU): the
  par army clicked in through the HUD showed blue shieldbearers
  alternating with cream priests, footmen behind, under the archers.
  `levels.mjs --speed 2` won all fourteen levels in 41 s.
- **Tower descriptions were checked in the real game** (2026-12-11,
  GPU): on The Lookout, the Defenders list shows the archer and lookout
  lines; hovering the lookout showed "Lookout tower (100/100 HP):
  speeding up 3 towers, outlined in white." with white frames around
  the three archers within 2 m and none around the one by the keep. The
  first try put the hover line in only while hovering, which moved the
  board down a line under the cursor; the line now always keeps its
  space. `levels.mjs --speed 2` then won all thirteen levels in 37 s.
- **Pause and 2x speed were checked in the real game** (2026-12-11, GPU):
  on The Approach, "Speed up (2×)" then "Pause" mid-assault showed
  "Paused.", Resume and "Slow down (1×)", with the footmen frozen on the
  road. `levels.mjs --speed 2` clicked the 2x button on all thirteen
  levels and won all thirteen in 37 s (68 s at 1x), with the same
  outcomes as at 1x.
- **Phase 5 step 0 was checked by eye:** The Approach while planning and
  Two Roads mid-assault draw their towers as before, now from
  `Game.towers`.
- **Heavy Bolts was checked by eye** at the end of the campaign run: the
  four ballistas (squat platforms, red bows) stand apart from the road
  and read clearly as a different kind from the archer towers.
- **Boiling Oil was checked by eye** at the end of the campaign run: the
  four cauldrons (low walls, black pots, orange oil) sit in a square
  around where the gate stood.
- **Tar Road was checked by eye** at the end of the campaign run: five
  black tiles across the middle of the road, all four towers rubble from
  the par army's sappers.
- **The Lookout was checked by eye** at the start of its assault: the
  slim post with its yellow beacon among three blue-capped archer
  towers, green sappers leading the column.
- **Drawing Fire was checked by eye** mid-assault: the yellow scouts close
  on the red footmen as the column reaches the towers.
- **Shield Wall was checked by eye** mid-assault: rams and a blue
  shieldbearer at the gate, footmen coming up, the gate losing HP. The
  tower in front of the gate hides much of what happens there (see
  OPEN-QUESTIONS).
- **Sappers' Road was checked by eye** mid-assault: two towers already
  rubble, the third drawn shorter with a green sapper beside it, the
  footmen queued behind.
- **Out of Reach was checked by eye** mid-assault: the first pair of towers
  already rubble from catapult fire, footmen passing the slow catapults.
  With five unit buttons the HUD's unit row wraps, putting "Send to" on a
  second line.
- **Phase 2 and 3 screens were checked by eye** in headless Chrome: the
  list of levels, each new level's board, the "units are spent" message,
  rubble (with towers destroyed by a temporary edit), and The Gatehouse
  won by its par army with its gate drawn shorter as it took damage.

### Phase 10: the briefing rewrite

- **A briefing never names a unit.** The roadmap asked for briefings that
  describe the threat, not the answer; the simplest rule a test can hold
  is that no briefing names a kind of unit (`tests/Game/BriefingTest.elm`).
  The units' own descriptions keep their hints. The Approach used to say
  "Pick footmen, send them down the road"; the planning status line
  already says how to order, and now also says "You can keep sending
  units once it's under way." (the Phase 8 request).
- **Lanes are named as their buttons are.** A briefing may call a road
  north, south, east or west only if a lane has that name, and The
  Gatehouse's names Open and Gated.
- **Reinforcements says what wave 2 brings:** three more archers back
  from the road and 120 more budget. Its balance is unchanged.
- No test quoted a briefing's text (the HUD tests read `Level.briefing`),
  so no test's expectation changed. The par armies all still win in the
  browser (15 of 15).

### Phase 10: rally

- **Rally's numbers:** cost 15, a 5 s cooldown; every unit within 1.5 m
  of the chosen tile's centre, on any lane, walks 50% faster for 3 s
  (tar still halves the step). The owner chose rally, paid from the
  budget with a short cooldown; the numbers are first guesses, kept
  because the checks below hold. Each wave starts with rally ready.
- **A moment, not a place.** Rally hurries the units in reach when it is
  used; units that walk in afterwards aren't hurried. It is aimed at a
  tile (picking already gives tiles), not an exact point.
- **Aiming:** a "Rally (cost 15)" button, then a click anywhere on the
  board. The button reads "Cancel rally" while aiming, and an aim that
  can no longer be used (no money, the wave over) lapses, so the board
  goes back to sending units. While aiming, a light blue ring shows its
  reach on the hovered tile; hurried units get a light blue ring at
  their feet. Light blue keeps both apart from the cream and yellow
  tower rings.
- **Offered from Drawing Fire (level 6, the first of "Your new troops")
  to the end, 10 of 15 levels; no teaching level.** The first chapter
  stays as it was, so the basics come first; Drawing Fire is about units
  catching up, which is what rally does. The button's line says what it
  does, and "Use it once the assault is under way." while planning.
- **Naive armies still lose with rally used.** A test player
  (`Support.Siege.RallyTheCrowd`) rallies whenever it can, on the tile
  under the unit with the most others in reach. Every level's naive army,
  with units dropped from its end to keep money for 3 rallies and for 6,
  wins on none of 20 seeds (a new par-army test per level that offers
  rally). With rally made 300% faster for 10 s, one of these tests failed
  (a naive army of 20 footmen won), so the test can fail.
- **Rally is a real choice, measured with the same player** on copies of
  every level offering rally, par armies with units dropped to keep money
  for rallies (wins of 20, without rallying then with):
  Kill Zone (4 rallies) 0 then 19, Drawing Fire (2) 0 then 17, Boiling
  Oil (4) 0 then 20; but Heavy Bolts (4) 20 then 0, The Gauntlet (2) 8
  then 0 and The Lookout (2) 16 then 4, where hurrying the crowd runs it
  into the ballistas or leaves the priests behind. The Kill Zone case is
  kept as a test, so the rallying player can't silently stop rallying.
- The par armies don't rally and are unchanged; the browser runner still
  wins 15 of 15, and the layout check passes at every size.
- **Made stronger after the player review** (owner's request,
  2026-12-16). The reviewer found rally never helped: its 1.5 m reach
  caught 1 to 4 units. Now **2.5 m for 4 s** (almost three times the
  area, a second longer); cost 15, the 5 s cooldown and +50% are
  unchanged. Measured as above (par armies keeping money for 2 or 4
  rallies; wins of 20 without rallying, then with), the new numbers
  against the old:

  | Level | 2 rallies, old | 2 rallies, new | 4 rallies, old | 4 rallies, new |
  | --- | --- | --- | --- | --- |
  | Drawing Fire | 0 → 17 | 0 → 0 | 0 → 0 | 0 → 0 |
  | Shield Wall | 3 → 0 | 3 → 1 | 0 → 0 | 0 → 0 |
  | Sappers' Road | 0 → 0 | 0 → 11 | 0 → 0 | 0 → 0 |
  | Out of Reach | 9 → 11 | 9 → 7 | 0 → 0 | 0 → 0 |
  | Heavy Bolts | 20 → 20 | 20 → 20 | 20 → 0 | 20 → 20 |
  | Boiling Oil | 20 → 20 | 20 → 20 | 0 → 20 | 0 → 20 |
  | Tar Road | 20 → 20 | 20 → 20 | 0 → 0 | 0 → 0 |
  | The Lookout | 16 → 4 | 16 → 8 | 0 → 0 | 0 → 0 |
  | The Gauntlet | 8 → 0 | 8 → 0 | 0 → 0 | 0 → 0 |
  | Reinforcements | 0 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |

  The greedy test player is crude (it rallies the biggest crowd whenever
  it can), so these say where rally can matter, not how well a person
  does with it. Three stronger versions were tried and dropped: +75%
  (cost 10 or 15) let Drawing Fire's naive army of 15 footmen win by
  rallying, which the owner ruled out; +60% passed that but broke the
  Kill Zone test that rally can turn a fight (the greedy player lost
  more by hurrying the rams ahead). At the new numbers every par army
  still wins without rallying, every naive army still loses with 3 or 6
  rallies, and the Kill Zone copy still goes from 0 wins to at least 15
  by rallying.

### Phase 10: the queue and taking orders back

- **The queue shows as runs, in order:** "2 × Ram → North", then
  "1 × Footman → North". The lane is left out on a one-lane level ("7 ×
  Footman"). A list of single orders would not fit the side panel at
  1280 x 720 for the longer armies; The Gauntlet's par army (eight runs)
  fits exactly, with the dev-only frame-time button shown.
- **The undo is "take back one":** each run has a "−" button (read out as
  "Take back one Ram from North") that takes back the run's last order
  and refunds it; it no longer counts against the level's limit. It works
  while planning, between waves, and during the assault for orders still
  waiting to enter. Units on the field can't be taken back.
- **A take-back names the order and its place** (`Game.takeBack place
  order`) and does nothing if they no longer match, because during the
  assault the queue moves as units enter: a click on a stale panel can't
  take back the wrong unit.
- "N ordered" stays, since `tools/browser/webdriver.mjs` reads it.


### Phase 10: after the player review

The player review (`docs/reviews/2026-12-15-phase10-decisions-in-the-assault-player.md`)
reported three things as bugs. One was, and is fixed; two are not bugs:

- **Fixed: rally needs a unit on the field.** The reviewer paid 15 to
  rally an empty field. With nothing on the field and nothing waiting
  the assault stalls, so the game clock stops and the button stuck at
  "ready in 5 s". `Game.canCommand` is now false until at least one unit
  is on the field (units waiting to enter don't count), and the line
  under the button says "Use it once your units are on the field."
  A rally aimed where no unit stands still costs 15: the ring shows the
  reach before the click.
- **Not changed: Restart keeps 2x speed.** That was chosen in Phase 6
  ("Pause and 2x speed"): a player replaying a long level wants it to
  stick.
- **Not changed: "catapults also hit the keep".** A catapult's shell only
  ever hits towers and gates (`siegeTarget`). The keep damage the
  reviewer saw is the 20 every catapult deals when it reaches the keep,
  as every unit does on arrival.
- **The blue counter box** in the bottom-right corner is Elm's debugger,
  which vite-plugin-elm shows only on the dev server; the built game
  (`vite build`, as deployed) doesn't have it.

### Phase 10: after the seed review

The independent review (`docs/reviews/2026-12-15-phase10-decisions-in-the-assault.md`)
found no weakened checks. What was done about each finding:

- **Fixed: a lapsed aim came back by itself** (after a refund, or in the
  next wave). `Main.dropLapsedAim` puts it down after every message.
- **Fixed: game time during a stall depended on the frame-time
  readout.** A stalled assault's ticks now change nothing but the
  outcome (`Game.step`), however many frames arrive. This is also the
  root of the player review's frozen "ready in 5 s": the countdown now
  waits during a stall whether the readout is shown or not, and resumes
  when units are sent.
- **Fixed: STATE.md still described `abilityCooldown`.**
- **Fixed: a level could offer a command twice** (two Rally buttons).
  `Level.fromDefinition` now rejects it (`CommandListedTwice`).
- **Fixed: the queue showed take-back buttons after the game ended**,
  which did nothing. The queue goes once the game is over.
- **Fixed: the fuzzers never named the wrong order in a take-back.** Both
  fuzzers (`GameFuzzTest`, and every level's through
  `Support.Invariants`) now also take back any order named at any place.
  Broken on purpose (the order check removed), GameFuzzTest's "money is
  never made" failed.
- **Recorded: rally can be aimed and used while paused.** On purpose: a
  player may stop the battle to pick where to rally, as the player
  review did. Game time doesn't move until they resume.
- **Done after the owner approved it (2026-12-16):** `Hud` and
  `LevelSelect` added to the `NoRenderingInGame` rule's list.
- **Not changed:** the click decoder deciding a board click from the
  session at the last render (`Main.boardClick`, tested on its own). A
  single `BoardClicked tile` message decided in `update` would be
  easier to test end to end; it is a refactor for a later groundwork
  step, with no player-visible bug today.
- **Not changed:** a unit's ability isn't tied to its kind by the type,
  and the cooldown list could in principle hold a command twice. Only
  `abilityStateOf` builds abilities, and `Game.command` adds a cooldown
  only when `canCommand` finds none, so neither can happen through the
  game's API; making them impossible in the types is groundwork for a
  later phase.
- **Open: the 200-unit stress check with rally.** Each hurried unit adds
  one draw call (its mark). The stress check hasn't been rerun with
  every unit hurried. **Done 2026-12-25** (`stress.sh ... last-keep`): 200
  rams, all rallied, among The Last Keep's 23 towers averaged 16.7 ms (60
  fps) on an Apple M4, at 1× and 2× speed and in a 1920×1080@2 window.
- **Agreed: "naive armies still lose with rally"** is checked with one
  greedy rallying player, so it is a floor, not a proof; the player
  review is the other check.

### Phase 10: Kill Zone stays hard

The player review lost Kill Zone four times, and it locked the rest of
the campaign. The owner (2026-12-16) beat it on their last playthrough
and wants it to stay difficult, so it is unchanged.

## An idiomatic-Elm pass (2026-12-26)

The owner asked for a review of the whole codebase as Elm's creator might do
it. What a reader of the older entries should know:

- **The first new modules:** `Game.Lane` came out of `Game.Level`,
  `Game.Battle` out of `Game`, and `Aim` out of `Hud`. Older entries, the
  roadmap and the reviews name things where they were then: `Level.laneTiles`
  is `Lane.tiles`, `Game.unitPosition` is `Battle.unitPosition`,
  `Level.level` is `Level.twoRoads`.
- **The built-in levels are in `Game.Levels`,** apart from what a level is
  (`Game.Level`), at the owner's request. One module, not one per level: a
  level is about 35 lines of data and shares no code with the others, so 19
  files would mostly repeat the same imports. Older entries' `Level.twoRoads`
  or `Level.all` is now `Levels.twoRoads` or `Levels.all`. The tests'
  `Support.Levels` became `Support.Fixtures`, to keep the two apart.
- **`Level.builtIn` makes a level without checking it,** so that a level
  written in the code has no `Result` to unwrap. Only `Game.Levels` may use
  it: the new `NoUncheckedLevel` rule reports it anywhere else, tests
  included, and the test that puts every built-in level through
  `fromDefinition` stays.
- **`Game.Battle` exposes its record,** unlike `Game`, so that `Game` can
  build test battlefields. Nothing outside `Game` is given a whole `Battle`.
- **Each screen is a module with its own state, messages and `update`:**
  `LevelSelect` for the list, `Session` (with `BoardView` and `Hud` to draw
  it) for a level. `Main` holds what they share and wraps their messages in
  `OnList` and `OnLevel`. With one flat `Msg`, `Main` needed 22 branches
  saying "not on this screen"; now five. Names in older entries, such as
  `Main.boardClick`, `Main.rangeRings` and `Main.LevelList`, moved with the
  code.
- **`Html.Lazy` is left out on purpose.** Its documentation says to benchmark
  first: building the whole side panel takes about 0.01 ms. Fitting the
  camera (about 0.2 ms a frame) isn't cached either: a stored camera would be
  a second copy of something the window and level already decide.
- **Unit shapes are constants** (`Render.Units.lookOf`), because measuring
  showed health bars recomputing them for every hurt unit in every frame:
  200 hurt units went from 1.3 ms to 0.3 ms a frame to describe.

## Dependencies kept current (2026-12-26)

The owner asked for the check for outdated dependencies to be automated.

- **Dependabot opens the pull requests** for npm packages and GitHub Actions:
  it is GitHub's own, and CI already tests every pull request. Nothing merges
  by itself.
- **Elm packages get a report, not a pull request.** Dependabot's Elm support
  runs the 0.19.0 compiler, which refuses an `elm.json` for 0.19.3. The report
  covers direct packages only: `elm install` picks the indirect ones.
- **The bundled Rastro is reported when its own code changes** (`elm`,
  `browser` and `core` in that repo), not on every commit there.
- **A week's wait after a release,** so a bad one can be withdrawn first.
  Security fixes don't wait, but they are a separate repository setting, off
  as of this entry.


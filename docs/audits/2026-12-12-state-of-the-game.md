# Audit: where Forlorn Hope stands, 2026-12-12

An audit of the game at `main` `eafc1d7` (Phase 6's first round merged).
It covers testing, review practice, mechanics, level depth, the level
select screen, balance, graphics, performance, and what an online game
needs that this one doesn't have yet.

**This is not one of the seed's independent reviews.** It was written by
the same kind of agent that wrote the code (with no memory of writing
it) and asks a wider question: is this a good game yet, and is the
project set up to become one? The seed's review prompt deliberately
checks only engineering. Much of this audit is about what that prompt
can't see.

## How this was checked

Everything below was run on 2026-12-12 on the owner's machine (Apple M4):

| Check | Result |
| --- | --- |
| `npm run check` (compile, elm-test, elm-review, elm-format, review-rule tests, vite build, tools) | **Passed.** 668 tests + 8 review-rule tests. Took 4 min 42 s; elm-test alone 72 s |
| `GL=--use-angle=metal node tools/browser/levels.mjs --speed 2 --shots …` | **15 of 15 levels won** with their par armies through the real HUD; every level 16.7 ms average frame time |
| `tools/browser/stress.sh` on **software rendering** (SwiftShader, no GPU) | **Passed:** 200 units, 16.7 ms average, 19 ms worst |
| A throwaway fuzz test: random orders on **all 15 shipped levels** (150 runs each), checking budget, unit/tower/gate/keep HP ranges, the bolt and unit caps, progress never decreasing, towers never recovering, the keep never healing, and a finished game never changing outcome | **Passed on all 15.** A probe confirmed it reaches real combat (towers damaged or the keep taken) on 9 of them, including across Reinforcements' wave break. Not committed |
| Screenshots of the level select screen, a mid-assault frame, and the end of every level | Looked at by eye; findings under Graphics and HUD |

Also read: all of `src/`, the shape of every test file, `docs/`
(ROADMAP, OPEN-QUESTIONS, the latest review), the tools, the page shell
and stylesheet.

## Summary

**The engineering is in unusually good shape; the game is still a
tutorial.**

The simulation is pure, deterministic, well modelled and heavily tested
(33 fuzz tests on real invariants, a par-army test for every level,
hand-broken code to prove key tests fail). Nine independent reviews have
been done and acted on. Performance has a huge margin.

What a player meets is thinner. Fifteen levels each teach one mechanic,
and each level's briefing states the answer. Ten of the fifteen are the
same straight road. Each assault lasts 10–25 seconds. Progress is lost on
reload. The units are coloured boxes with no health bars, tower ranges
are invisible, and on a normal laptop screen the board starts halfway
down the page. None of this is a defect in what was asked for; it is
where the roadmap has spent its effort so far.

The five things that would most improve the game, in order:

1. **Make the board the screen.** Window-sized canvas, HUD beside or over
   the board, high-DPI rendering, and tower range rings on hover.
2. **Save progress** (needs your sign-off on a port, or the URL option
   below).
3. **Give the player something to do during the assault** (commander
   abilities), and stop giving the answer away in briefings.
4. **Levels that combine mechanics on new layouts**, with an optional
   second goal (stars or a budget target) for replay.
5. **Put `npm run check` in CI and deploy the build somewhere** so it is
   an online game and the checks don't depend on one machine.

## 1. Test coverage and edge cases

### What's strong

- **668 tests, 33 of them fuzz tests**, on the invariants the seed asked
  for and more: budget and HP never negative, HP never above max (the
  priest), progress never decreasing (also on gated and tar levels), the
  bolt cap (also for cauldron pours), "money is never made",
  determinism across waves, the clock with NaN and infinite deltas, the
  level constructor accepting *exactly* the definitions that follow its
  rules, and campaign unlock order.
- **Every level has a par army that must win and naive armies that must
  lose**, and levels that exist to teach a mechanic test that the mechanic
  happens (for example, The Gatehouse's gate holds against 20 footmen).
- **Every built-in level is checked against the level rules**
  (`LevelTest`), so a hand-written level can't skip validation.
- **Discipline:** bugs get a regression test shown to fail with the bug
  put back; key tests are broken on purpose; commit messages name every
  changed test. This has caught real problems (CLAUDE.md lists them).

### Gaps

1. **The game-wide fuzzers run on one level only** (`fuzzLevel` in
   `tests/GameTest.elm`: Two Roads with every unit and two tar pits).
   Ballistas, cauldrons and lookouts never meet random play in the same
   game, and the per-kind fuzzers test each alone. The audit's
   throwaway fuzz test closed this for one run: **all 15 shipped levels
   held every invariant under random play.** *Recommend:* commit it,
   with a distribution check that it reaches combat (the probe above
   showed how). This adds a check, so it weakens nothing.
2. **The fuzzers play short, small games** (up to 40 actions, mostly a few
   hundred ticks, 100 runs). Fine for rules; thin for anything that only
   happens late, such as many units at a gate or a field near the
   200-unit cap. A slow nightly run with more runs and longer games
   (`elm-test --fuzz 2000`) would cost nothing in the normal loop.
3. **Rendering and HUD layout are untested by design** (the seed says so),
   and checked by eye. That's how "the board falls below the fold" and
   "the top of the canvas is empty" (see Graphics) got through nine
   reviews. `levels.mjs` already takes screenshots; a check of a few
   layout facts in the browser (the board's top edge is above 600 px; the
   whole board is on screen) would catch layout regressions cheaply.
4. **The browser checks only run by hand.** `tools/check.sh` can only
   syntax-check them because they need Chrome and a dev server. In CI
   (below) they could run for real.
5. **The test loop is getting slow:** 72 s for elm-test, almost 5 minutes
   for the whole check. The par-army tests (877 lines, many seeds per
   army) are likely most of it. Worth measuring before it erodes the
   TDD loop. A faster local subset, with the full check kept as the
   definition of done, wouldn't weaken anything.

### Edge cases looked at

These behave sensibly; listed so they are known decisions, not
accidents:

- Orders can be placed **while paused** (deploy is allowed during the
  assault and pause doesn't block it). Probably a feature ("pause and
  plan"), but not written down anywhere.
- Victory wins over "the field is clear" on the same tick, and a wave
  break needs both the field and the waiting queue empty: correct.
- An off-lane click produces no message at all (a failing decoder), and
  that is tested outside elm-program-test.
- Known and recorded (OPEN-QUESTIONS): a tar pit on a spawn tile is
  invisible; two gates on one level would be unlabelled in the HUD; a gate
  out of every tower's range would make a long, dull wait.

## 2. Review practice

### What's strong

- Fresh-context reviewers with the seed's prompt word for word, a review
  file nobody edits, every finding addressed, and a ledger of check
  changes the owner approved. Reviews have caught real problems every
  phase (incomplete check ledger, missing wave fuzzing, stale STATE.md).

### Gaps

1. **The review prompt only looks at engineering.** Its seven items are
   STATE.md, modelling, weakened checks, the split, the game loop, draw
   count, and "anything else". No review has ever asked whether a level is
   fun, whether the screen is readable, or whether a new player can tell
   what's happening. The seed's prompt must stay verbatim, so *recommend*
   a **second, separate "player review"** at each phase end, with a
   prompt you approve: play every level from the level select screen
   using only what's on screen (no source, no par armies), then report
   what was confusing, what was obvious, and what was dull.
2. **Every reviewer is the same kind of model as the author,** so they
   share blind spots. The play-through screenshots above found three
   visual problems no code review flagged. The most valuable missing
   review is **a human who has never seen the game**, playing it cold
   while you watch. A short written playtest log per phase (who, which
   levels, where they got stuck) would turn "judged by playing" into
   evidence the roadmap can use.
3. **There is no CI and no pull request step.** Work merges to `main`
   on one machine. The check passing there is real but unrecorded, and
   nothing stops a push that skipped it. *Recommend:* a GitHub Actions
   workflow that runs `npm run check` (and, with Chrome installed,
   `levels.mjs`) on every push and pull request. This *adds* a check;
   since it touches how checks run, it's your call.
4. Two owner requests (unit limits, the level runner) were merged before
   being reviewed. The Phase 6 review covered them afterwards. It worked
   out; worth a rule either way.

## 3. Game mechanics

**What exists:** 7 attackers (footman, ram, scout, shieldbearer, sapper,
catapult, war priest), 4 defenders (archer, ballista, oil cauldron,
lookout), plus gates, tar pits, waves, unit limits, pause and 2× speed.
Each piece has a clear rule and a test.

**Observations:**

1. **The assault is watch-only.** Once it starts, the player's only
   choice is to buy more units. With assaults lasting 10–25 seconds,
   nearly all decisions are made before the first unit moves, and the
   game plays as a puzzle with a short replay at the end. Commander
   abilities (smoke, rally, volley; already on the roadmap) are the
   cheapest way to add decisions during the assault.
2. **The defender doesn't respond.** Towers follow fixed rules and waves
   are scripted. "The computer holds the towers" isn't an opponent yet.
   Even a simple rule, like the next wave's towers going on the lane the
   player used most, would make waves feel adversarial.
3. **Units don't interact with each other** (no collision or blocking;
   they bunch on one spot at a gate). That's simple and fine, but it's
   also why formation matters only through spawn order, so the order you
   click is the main skill.
4. **A unit that reaches the keep hits once and vanishes**, so keep
   damage per cost is the whole win condition. That's what makes the ram
   so strong (see Balance).

## 4. Level depth

| | |
| --- | --- |
| Levels | 15, strict order, no skipping |
| Board | 11×7 for level 1, 15×9 for the rest |
| Lanes | Levels 2–5 have two lanes. **Levels 6–15 all use the same single straight road** (13 tiles east, row 4) |
| Spawn and keep | Always the west edge to a keep on the east edge |
| Units offered | 1 to 6 of the 7 |
| Assault length with par army | about 9–26 s at normal speed |

1. **Every level is a lesson with one answer, and the briefing gives it
   away** ("Send catapults first", "Send sappers first to tear them
   down"). Combined with a par army that wins 50 of 50 seeds and naive
   armies that win 0, a level is either solved or not. There is very
   little middle ground to play in.
2. **Layout variety stopped after level 5.** Since then, variety comes
   only from tower placement along one road. Branching lanes, spawns on
   other edges, and keeps that aren't on the east edge are all open in
   OPEN-QUESTIONS.
3. **There are only two combination levels** (The Gauntlet, and
   Reinforcements, the only one with waves). There's no "exam" level that
   offers everything and expects the player to read the defence and pick
   a counter.
4. **No reason to replay** a won level: no score, stars, or budget target.
   The par-army records already know the budget left (`levels.mjs`
   reports it), so a "won with N to spare" star would be cheap.
5. **The fixed first seed** (2026) means everyone's first attempt at a
   level rolls the same. That's harmless now and good for testing, but
   worth a random seed per game before levels are shared.

*Recommend:* a "Phase 7: campaign depth" that (a) rewrites briefings to
describe the threat, not the answer (leaving hints to the unit
descriptions), (b) adds 4–6 levels on new layouts that mix mechanics,
with par armies that win clearly but not uniquely, and (c) adds one
optional goal per level.

## 5. The level select screen

It's a vertical list of 15 buttons, each with its briefing, and locked
ones greyed out with "Locked: win the level before it first". It works
and it's accessible (real buttons, disabled state).

1. **Progress is lost on reload.** For an online game this is the
   biggest player-facing problem: closing the tab means replaying from
   level 1. Options:
   - **`localStorage` through a port** is the standard answer. It needs
     your sign-off under hard rule 5. It's about 10 lines of JS, and Rastro
     will need ports anyway.
   - **No port:** read saved progress at startup through flags (as
     `?level=` already does), and write it to the URL with
     `Browser.application`'s `Navigation.replaceUrl`, so a bookmark keeps
     progress. Less robust (it's the URL, not storage), but no port.
2. **There is no title or landing moment.** The page opens straight onto
   a long list headed "Choose a level", with "Forlorn Hope" as plain text.
   A short line saying what the game is ("You command the siege: get
   through the towers to the keep") and the list as a compact grid or
   map, grouped by what each level teaches, would fit on one screen
   instead of scrolling past 15 briefings.
3. **Locked levels show their briefings,** which give away answers to
   levels the player hasn't reached.
4. No reset progress, no level counter ("4 of 15 won"). Small.

## 6. Unit balancing

Value per point spent, from `src/Game/Unit.elm`:

| Unit | Cost | HP per cost | Keep damage per cost | Gate damage per second per cost |
| --- | --- | --- | --- | --- |
| Footman | 10 | 3.0 | 1.0 | 0.20 |
| **Ram** | 30 | **4.0** | **1.33** | **1.00** |
| Scout | 5 | 3.0 | 0.6 | 0.20 |
| Shieldbearer | 20 | 3.5 | 0.5 | 0.15 |
| Sapper | 25 | 2.4 | 0.2 | 0.08 (plus 50 tower damage per second) |
| Catapult | 45 | 1.8 | 0.44 | 0.11 (plus 25 every 1.5 s at range) |
| War priest | 30 | 1.7 | 0.17 | 0.03 (plus healing) |

1. **The ram is the best unit in every plain column at once**: the most
   HP, keep damage and gate damage for the money. That's why ram spam won
   every level that offered it, and why six levels now cap rams. The cap
   works, but it's a patch on the level, not a fix to the unit. The only
   real counter is the ballista (half max HP per bolt), which appears on
   one level. Worth trying: rams that deal less keep damage (they're for
   gates), or ballistas on more levels.
2. **The specialists are balanced by level design, not by numbers.**
   Sappers, catapults and priests are poor value except where the level
   makes their ability decisive, which is exactly how the teaching levels
   are built. On a mixed level the footman and ram will tend to win.
   That's fine for a tutorial campaign and needs checking for any
   "exam" level.
3. **The balance tooling is good** (`tools/balance/run.sh`, 50 seeds,
   132 armies), but it tests armies someone thought of. A small search,
   such as random armies within budget per level reporting the best
   finds, would show cheese strategies before players do. Ram spam would
   have shown up this way.
4. Tower numbers (100 HP for every kind, ballista and cauldron
   placeholders) are still the Phase 3 placeholders, and OPEN-QUESTIONS
   says so.

## 7. Graphics

What you see (from the screenshots): a green tile board with sand-coloured
lanes and a red spawn tile, grey cylinder towers with blue roofs, a
cauldron with orange oil, a grey and purple block keep, and units as
small coloured boxes. Units fade darker as they lose HP. Bolts are small
yellow spheres. The style matches the seed's "simple low-poly
primitives". It's clean, but very placeholder.

1. **The board doesn't fit the screen.** The canvas is a fixed 960×600
   CSS pixels under a HUD about 300 px tall. In a window about 710 px
   tall (every screenshot here), the board starts about 340 px down and
   its bottom rows are cut off. Recorded in OPEN-QUESTIONS; it's the
   first thing a player notices.
2. **The top quarter of the canvas is empty background:** the camera aims
   at the board's middle from a 55° elevation, so the board sits in the
   lower part of the frame. Re-aiming or cropping would make the board
   about a third bigger for free.
3. **Units are hard to read.** They're small boxes that differ mostly by
   colour (red footman, brown ram, yellow scout, blue shieldbearer, green
   sapper, grey catapult, white priest), which fails for colour-blind
   players and is hard even without that at this size. There are no
   health bars (only darkening), no death (units vanish), and no
   distinct shapes.
4. **Tower ranges are never shown.** In a tower defence game, range is the
   most important fact on the board. A ring on hover (or always, during
   planning) would do more for play than any other visual.
5. **Effects say little:** ballista bolts, catapult shells and cauldron
   pours are all drawn as the same arrow sphere. Healing has no effect at
   all. Each needs only one distinct effect, all within the existing cap.
6. **No high-DPI rendering,** so it's blurry on Retina screens, including
   your Mac. A flag from `main.js` with `devicePixelRatio` (no port)
   would fix it. Performance has room (below).
7. No shadows, no animation, no sound (sound needs a port and your
   sign-off).

*Recommend, in this order:* fit the board to the window, range rings,
health bars, distinct shapes per unit, high-DPI, then effects
("juice"). Each is small and visual only. Re-run `stress.sh` after each,
as the roadmap requires.

## 8. Performance

Better than the budget needs:

- The 200-unit check holds 60 fps on the M4 GPU, and **also on software
  rendering** (measured today: 16.7 ms average, 19 ms worst). The
  software renderer still ran on the M4's CPU, so it is not a true
  low-end machine; but the margin is big.
- Normal play reaches about 20 units; every level ran at 16.7 ms.
- Static geometry is merged, meshes are built once per level, bolts are
  capped at 32, the field at 200 units.
- Known hot spots (OPEN-QUESTIONS, Phase 6 review 7.4): lane paths
  recomputed per unit per tower per tick, and some list building that
  grows with the square of the units. Neither has failed a measurement.
- The production bundle is 234 KB, 50 KB gzipped, so it loads fast.

**What hasn't been measured:** a real low-end laptop, a phone or tablet,
Firefox and Safari, or a high-DPI canvas (that costs fill rate). Measure
on real hardware before calling the budget met for "an ordinary laptop".

## 9. Things an online game needs

| Area | State | Note |
| --- | --- | --- |
| **Hosting** | None. `dist/` is built and ignored by git | A static build; GitHub Pages or any static host works. Not on the roadmap |
| **CI** | None | See Review practice, gap 3 |
| **Saved progress** | Lost on reload | See Level select, item 1 |
| **Phones and tablets** | Not supported | Fixed 960 px canvas on a 960 px layout; hover does nothing on touch; tapping a lane works since it's a click. Fine to declare "desktop only", but say so on the page |
| **No WebGL** | Untested | If WebGL is off or fails, the canvas is probably blank with no message. A short HTML fallback message would help |
| **Accessibility** | Partly good | Real buttons and `aria-pressed`, and everything can be done from the keyboard through the deploy buttons. But units differ by colour, there are no visible focus styles beyond the browser's, and status changes aren't announced (an `aria-live` region on the status line costs one attribute) |
| **Page polish** | Minimal | No favicon, no description or social-preview tags, no "how to play" |
| **Analytics** | Not built (by design) | Rastro comes later. The HUD and `Msg` names are ready for it; replays (roadmap) would give it a clean event stream |
| **Security** | Low risk | No backend, no accounts, no user input beyond clicks. The dev-only `?level=` is off in production builds. A future level editor that reads levels from a URL already has `Level.fromDefinition` to validate them; it needs a size limit too (OPEN-QUESTIONS notes there's no maximum board size) |
| **Browser support** | Chrome only, tested | The scripts drive Chrome. Firefox and Safari not tried |

## Recommendations, in priority order

Each says whether it needs your decision under the hard rules.

1. **Fit the board to the screen and show tower ranges.** Window-sized
   canvas, HUD in a side panel or overlaid, camera re-aimed, high-DPI,
   range rings on hover. *(No rule issue; picking tests change with the
   camera.)*
2. **Save progress.** `localStorage` via a port *(needs your sign-off,
   rule 5)*, or the URL approach *(no port)*.
3. **Commit the all-levels fuzz test**, and set up **CI running
   `npm run check`** *(CI touches how checks run, so your call)*.
4. **Add a "player review" and a human playtest log** to each phase's
   end, alongside the verbatim seed review *(a new prompt for you to
   approve)*.
5. **Rewrite briefings** to describe threats rather than answers, and
   stop showing locked levels' briefings.
6. **Commander abilities** (roadmap Phase 6 menu), so the assault has
   decisions in it.
7. **Campaign depth:** new layouts, mixed-mechanic levels, an optional
   goal per level, and a look at the ram's numbers (balance item 1),
   backed by an army-search tool.
8. **Unit readability:** health bars, distinct shapes, a death effect,
   distinct shots and a heal effect.
9. **Host it:** a static deploy from CI, a favicon and page description,
   a no-WebGL message, and "desktop only" stated or touch supported.
10. **Measure on real low-end hardware** and in Firefox and Safari before
    claiming the performance budget is met.

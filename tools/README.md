# Tools

Scripts used to check things the test suite can't: balance, what the game
looks like, and speed.

`npm run check` includes `tools/check.sh`, which runs the balance report for
real (so it must compile against the current game) and syntax-checks the
browser scripts, and `tools/ci/deploy-guard.mjs` checks that the GitHub
Pages deploy in `.github/workflows/check.yml` still waits for every check
and runs only for pushes to `main`. The browser scripts need Chrome and a running dev server,
so the check can't run them. If you change HUD button labels, update the
scenarios and run them by hand.

Run everything from the repo root.

## Balance report

```sh
tools/balance/run.sh
```

Plays fixed armies on each level listed in `BalanceReport.elm` (all
twenty-three levels, 181 armies; a level with waves is listed in `waveLevels`,
one army per wave) with the numbers currently in `src/`. For each army it
prints the result with seed 2026 (the game's seed) and how many of seeds
1–50 it wins. "waiting" means every unit bought is gone but budget is left,
so the real game would wait for more orders. Takes about a minute (a test
per level, spread over the cores). To check a new level, add it to the
`levels` list with the armies worth trying.

It plays games with `tests/Support/Siege.elm`, the same helper the
par-army tests (`tests/Game/ParArmyTest.elm`) use.

To try other numbers, edit the constants in `src/Game/Battle.elm`,
`src/Game/Unit.elm` or `src/Game/Levels.elm`, run the report, then put them
back (or commit them, if that's the point).

How it works: elm-test only prints computed text when a test fails, so the
report is a single test that always "fails" with the table as its message.
The script copies `BalanceReport.elm` into `tests/` for one run and removes it
afterwards.

## Army search

```sh
tools/balance/search.sh                    # every level, 80 armies each
tools/balance/search.sh "Kill Zone" 200    # one level, 200 armies
tools/balance/search.sh "" 80 "former latter"   # every kind trained so
```

Plays random armies on each level (Phase 11) and prints, per level: how
many different armies it tried and how many won at least 4 of seeds 1–5,
the cheapest such winner, the best five played again on seeds 1–20, and
any army of a single kind that won. It also prints the most budget left and
the most survivors some army reaches, for setting a level's goals. It finds cheap or one-sided wins
(like ram spam) before a player does, and par armies for a changed level.
Each army keeps to the level's budget and unit limits: one to three of
the kinds the level offers, bought in groups, all on one lane or each
group on a lane of its own; a level with waves gets one army per wave.
Armies are drawn from a fixed seed, so a run repeats. No commands are
used. About half a minute for every level on 10 cores. `tools/check.sh` compiles it but
doesn't run it; run it by hand after changing a level or a unit.

## Long fuzz run

```sh
tools/fuzz/run.sh [runs]
```

Runs every test with `--fuzz 2000` (or the runs given) instead of the
default 100, plus the long games (`tests/Support/LongGames.elm`): every
shipped level with a budget for 240 units and 9000 ticks a wave, and a
siege on each level with gates (no towers, gates that can't break, only
the gated roads) that fills the field to its 200-unit cap. Both check the
same invariants as `tests/Game/AllLevelsFuzzTest.elm`
(`tests/Support/Invariants.elm`). CI runs it weekly
(`.github/workflows/long-fuzz.yml`, Sundays 04:00 UTC) and by hand from
the Actions tab. Like the balance report, the script copies its test into
`tests/` for one run and removes it afterwards; `tools/check.sh` checks
it still compiles. The normal check plays one of each of these games too
(`tests/Game/LongGamesTest.elm`, about 15 s, the first 300 ticks of a wave
checked) and that each siege fills the field, so a new level or a changed
unit can't break the weekly run unnoticed.

Fuzz tests that set their own run count (the ones with distribution
checks, and LongFuzzTest's) ignore `--fuzz`; elm-test gives them no
way to scale.

## Continuous integration

`.github/workflows/check.yml` runs `npm run check` on every push and pull
request. For pull requests into `main`, pushes to `main` and manual runs
it also runs the browser checks: every level played with its par army
(`levels.mjs --speed 2`), the layout check (`layout.mjs`), and
`progress.mjs`, `no-webgl.mjs`, `touch.mjs` and `focus.mjs`.

Both are split over several machines working at once (since 2026-12-26):

- `npm run check` in six parts: the four slow test files, `check:tools`,
  and the rest. `tools/ci/check-part.mjs` works the parts out from
  `package.json` and the test files, so a new check or test file is always
  in one of them. It is for CI; use `npm run check` locally.
- `levels.mjs` and `layout.mjs` with `--shard K/N`: the Kth of N equal
  shares of the game's own level list, so a new level is always in one.
  To use more machines, lengthen the `shard` list in `check.yml`.

A final job for each, "npm run check" and "every level won (levels.mjs)",
fails unless every part succeeded; a part that failed, was cancelled or
was skipped turns it red. Branch protection on `main` requires those two
names, and the deploy waits for both. `tools/ci/deploy-guard.mjs` (part of
`npm run check`) fails if a part, its command, a shard or one of those
conditions is removed. Results and screenshots are uploaded per machine.
On GitHub's Ubuntu runners Chrome
needs `--no-sandbox`, so CI sets `CHROME=tools/ci/chrome.sh`. The
200-unit stress check (`stress.sh`) isn't run in CI: it measures frame
rate, which CI's software renderer on shared machines can't say
anything about.

## Browser scripts

These drive headless Chrome over the DevTools protocol. They need
`npm run dev` running, Google Chrome, and Node 22 or later (for the built-in
`WebSocket`).

Rendering defaults to software (SwiftShader). Set
`GL=--use-angle=metal` to use the GPU on macOS. `CHROME=/path/to/chrome`
overrides the Chrome binary, and `URL` overrides the page.

### Play a scenario

```sh
node tools/browser/drive.mjs tools/browser/scenarios/victory.js 50000 victory.png
```

Loads the page, runs the scenario, waits the given number of milliseconds,
then prints the HUD text and the renderer, and saves a screenshot. Scenarios
should start things and return quickly; a long wait inside the page stalls
the protocol.

The page opens on the list of levels. Scenarios choose a level and wait
one animation frame for the HUD to appear. On the list of levels, the
printed "hud" is the whole page's text.

- `scenarios/victory.js`: plays the campaign from the start. It wins The
  Approach with 10 footmen, follows "Next level: Two Roads", and plays its
  known winning army (`par-armies.json`). Wait about
  75 s; the HUD then shows Two Roads won and offers "Next level: The Long
  Way".
- `scenarios/campaign.js`: plays the whole campaign from the start, each
  level with its par army, following "Next level" after each victory.
  Wait about 5.5 minutes, 330000 ms (278 s on the GPU for fifteen levels). The printed `log:` line should end in
  "campaign won"; it says "stuck on <level>" if a level was lost. It
  plays the armies in `par-armies.json` (see below).
- `scenarios/stress.js`: orders 200 units. Use it through `stress.sh`.
- `scenarios/stress-priests.js`: orders 200 war priests. Use it through
  `stress.sh ... priests`.
- `scenarios/stress-last-keep.js`: orders 200 rams on The Last Keep and
  rallies them all. Use it through `stress.sh ... last-keep`.

### Play every level at once: `levels.mjs`

```sh
GL=--use-angle=metal node tools/browser/levels.mjs --out results.json --shots shots
```

Plays levels in parallel, each in its own headless Chrome, through the
real game and its HUD, and writes the results as JSON for analysis. Each
page is opened at `?level=<name>`, which the dev server starts at once,
locked or not (`main.js`; a production build ignores it). Winning a
locked level opened this way shows a "Next level" button that does
nothing: the campaign doesn't record a win on a level it hasn't opened,
so the next one stays locked. That's expected, not a bug. The army is
clicked in through the HUD's buttons, the frame-time readout is turned on,
and the assault runs until the HUD says victory, defeat or stalled, or a
timeout. All twenty-three levels take about a minute four at a time with `--speed 2` (the campaign
scenario takes about four minutes).

Options: `--levels "Two Roads,Tar Road"` (default: every level),
`--armies FILE` (default `par-armies.json`), `--jobs N` (levels at once,
default 4), `--timeout S` (seconds of play per level, default 150),
`--out FILE` (default `levels-results.json`), `--shots DIR` (a screenshot
per level), `--speed 2` (click "Speed up (2×)" once the assault starts;
default 1). The simulation runs the same fixed ticks at either speed, so
2× changes only how long a level takes, not its outcome. `PORT` sets the
first DevTools port (default 9400).

Before playing every level, it reads the game's level list and stops if a
level has no army in the file, or the file names a level the game doesn't
have. It prints a table and exits 0 only if every level played was won.

Each level's JSON record has: `level`, `orders`, `outcome` (`victory`,
`defeat`, `stalled`, `timeout` or `error`), `keepHp`, `budgetBefore`,
`budgetSpent`, `budgetLeft`, `secondsPlayed` (wall-clock; the simulation
is deterministic, so a slower machine changes only this), `frameTime`
(`averageMs`, `worstMs` over the last 60 frames), `refusedOrders` (orders
the game refused: a unit the level doesn't offer, a lane it doesn't have,
or a deploy that didn't change the budget because the unit was too dear
or at its limit), `hud` (the HUD's lines at the end), `renderer`, and
`screenshot` if `--shots` was given, and `speedUp` (whether the 2× button
was found and clicked) if `--speed 2` was given.

### Par armies: `par-armies.json`

Each level's par army, in campaign order: `[{ "name": "<level>",
"orders": [["<Unit>", "<Lane>", count], ...] }]`, plus `"waves": [[...],
...]` with the orders for each later wave on a level that has waves
(`levels.mjs` and `campaign.js` click them in at each break and press
"Start wave N"; `levels.mjs` records `wavesPlayed`). Used by `levels.mjs` and
`scenarios/campaign.js` (`drive.mjs` sets `window.parArmies` from it). They
are the armies `tests/Game/ParArmyTest.elm` says should win; when a level
is added or a par army changes, change both.

Every browser script also takes `FONT=Verdana`, which draws the page in that
font, and `FRAME_DELAY=1500`, which holds each animation frame back that many
ms. They stand in for GitHub's Linux runners, whose font is wider than a
Mac's and whose graphics are slow. Both found failures here that only CI had
shown (2026-12-26). Run `layout.mjs` and `progress.mjs` with `FONT=Verdana`
after changing the HUD's or the list's text or CSS.

### Does saved progress work? `progress.mjs`

```sh
node tools/browser/progress.mjs
```

Checks saved progress in the real page (Phase 9): `main.js`, the
`saveProgress` port and `localStorage` together, which elm-test can't
see. In one fresh Chrome profile it reloads the page with nothing stored,
with something unreadable stored, and with The Approach stored as won;
wins Two Roads through the HUD and checks both names and its best result
are stored and still shown after a reload; resets progress and checks
nothing is stored as won; loads a save from before the armory, trains a unit
and checks the training is stored and survives a reload; then checks that the
armory with every unit, and with 1 to all levels won, each
showing a result, the list, fit a 1280 x 720 window (`SHOT=file.png` saves
a picture). Prints a line per step and exits 1 if any failed. CI runs it for
pull requests into `main`. It passed on the dev server and on a
production build (`vite preview`) when it was written.

### Without WebGL: `no-webgl.mjs`

```sh
node tools/browser/no-webgl.mjs
```

Starts Chrome once with WebGL turned off (`--disable-3d-apis`) and checks
the page shows the plain "couldn't start WebGL" message from
`index.html` and doesn't start the game; then once as usual and checks the
game starts with the message hidden (Phase 9). CI runs it for pull
requests into `main`.

### Touch: `touch.mjs`

```sh
node tools/browser/touch.mjs
```

Checks the game works by touch (since 2026-12-20; it replaced the Phase
9 check of the desktop-only note, which was removed): on a phone held
upright (390 × 844), held sideways (844 × 390) and a 1366 × 1024 touch
tablet, Two Roads starts with nothing fixed over the page, tapping across
the board finds a tower and shows its description, and the taps on roads
order units. CI runs it for pull requests into `main`. Chrome is told the
machine has a touch screen and no mouse (`--blink-settings`), so the
result doesn't depend on the machine running it.

### Keyboard focus: `focus.mjs`

```sh
node tools/browser/focus.mjs
```

Presses Tab on the list of levels and in a level, and checks focus lands
on a button drawn with a visible outline (at least 2 px; Phase 9). CI runs
it for pull requests into `main`.

### Other browsers: `webdriver.mjs`

```sh
safaridriver -p 4444 &      # once: sudo safaridriver --enable
node tools/browser/webdriver.mjs --browser safari [--shots DIR]
```

Plays the game in a browser other than Chrome through WebDriver (Phase 9,
item 8): Safari with `safaridriver`, or Firefox with `geckodriver -p 4444`
and `--browser firefox`. It opens a real, visible window. With The
Approach saved as won, it checks the list, picks Two Roads, orders its
par army (checking all 12 orders landed), records the frame-time readout
mid-assault, and checks the win and that both wins are saved. Whether the
board is drawn is judged from the screenshots: WebGL clears its buffer,
so script can't read the canvas back. Not in CI (it needs a desktop
browser and its driver).

### Is the whole board on screen? `layout.mjs`

```sh
GL=--use-angle=metal node tools/browser/layout.mjs [--levels "A,B"] [--sizes "1280x720@1,1280x720@2"] [--shots DIR]
```

Opens every level (or those given) in headless Chrome at each window
size and pixel density (default 1280×720, 1440×900 and 1920×1080 at 1×,
and 1280×720 and 1440×900 at 2×; 1280×720 is the smallest desktop
window the game supports; and, since 2026-12-20, phones and a tablet at
2×: 390×844 and 360×640 upright, 844×390 sideways, 768×1024) and checks
that the page doesn't scroll, the HUD fits its panel (below 1280×720 it
may scroll up and down inside its own area, but not sideways), the canvas lies inside the window and draws at the device's
resolution, and the board drawn on it isn't cut off at any edge, fills at
least 90% of its width or height, and sits within 3% of its middle. The
last two read the pixels of a screenshot. The army has both steps of every
upgrade (since 2026-12-26), so each unit's description is as long as it
gets. At 1280×720 and 1440×900 it also queues an army and sweeps the pointer
over the board (since 2026-12-28): each description must be in view, and so
must Start assault. Prints a line per level and
size and exits 1 if any check failed. Run it after changing the HUD, the
CSS or the camera.

It was written first in Phase 8 and failed on the layout before it: the
page scrolled at 1280×720 and 1440×900, the canvas ran below the window,
it drew at 1× on a 2× screen, and at 1920×1080 the board filled 87% of
the width and 62% of the height, 5% below the middle.

### Check picking by eye

```sh
node tools/browser/hover.mjs hover 320,400 5,5 635,795
```

Moves the mouse to each point (CSS pixels from the canvas's top-left corner)
and saves `hover-0.png`, `hover-1.png`, and so on. The yellow highlight should
sit under each point. It prints what the HUD's hover line says at each
point, and exits 1 if the board moved between points (a hover line that
appears only while hovering once pushed the board down). To check that,
hover a tower then empty ground:
`URL="http://localhost:5173/?level=The%20Lookout" node tools/browser/hover.mjs h 390,250 200,100`.

### 200-unit performance check

```sh
GL=--use-angle=metal tools/browser/stress.sh stress.png
```

Temporarily starts the app on a campaign of just Two Roads with a budget
of 5000 and no towers, and sets the spawn spacing to 0.05 m, so 200 units
can be on the field. Then it runs the stress
scenario and prints the frame-time readout. It exits 1 if the frames
average more than 18 ms (60 fps is 16.7 ms), so use the GPU. It restores
`src/` with `git checkout` afterwards, even on failure, so it refuses to
run while `src/` has uncommitted changes.

Since Phase 8 the canvas draws at the screen's pixel ratio, so also run
it on a high-DPI window: `WINDOW=1440x900@2` (any `WxH@ratio`; passed to
`drive.mjs`). On an Apple M4 in Phase 8 both footmen at 1440×900@2 and
priests at 1920×1080@2 averaged 16.7 ms.

With `last-keep` as the second argument it measures the most the game draws
(Phase 11): The Last Keep with all 23 towers it can ever have standing, and
200 rams, every one rallied.

```sh
GL=--use-angle=metal tools/browser/stress.sh stress.png priests
```

The priest mode plays 200 war priests on The Gauntlet (budget 7000, one
archer left so some are hurt, and a keep of 1,000,000 HP so the game
can't end mid-measurement) with `scenarios/stress-priests.js`. It guards
the heal step, which once took frames to 39 ms here.

`SPEED=2` presses "Speed up (2×)" once the assault starts, and waits half
as long so the field is the same as at 1×. In every mode the check fails
if the assault isn't still running when the frames are read (a finished
game measures no simulation).

## Recording on the hosted game

`tools/browser/recording.mjs` checks, on a built game, that Rastro records on
the hosted game, stops when the player opts out, and records nothing on any
other host. Its first lines say how to run it. Run it by hand after changing
`main.js`, `recording.js`, `public/privacy.html` or `vendor/rastro-elm.js`.

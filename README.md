# Forlorn Hope

A browser-based, low-poly 3D **reverse tower defense** game. You command the
siege force; the computer holds the towers. Get enough units through to the keep.

Written in Elm, rendered with `ianmackenzie/elm-3d-scene` (pure Elm on WebGL).

**Play it:** https://andrew-schutt.github.io/forlorn-hope/ (desktop
and phone browsers; your progress is saved in the browser). It is deployed from CI after every
change to `main` that passes all the checks. (That address now
forwards to andrew-schutt.com, where play is recorded unless you turn it off;
see "Recording the hosted game" below.)

## Requirements

- Node.js (tested with v24) and npm. Everything else — the Elm compiler,
  `elm-format`, `elm-test`, `elm-review`, Vite — is installed locally by npm
  at exact pinned versions, so no global installs are needed.

## Commands

| What | Command |
| --- | --- |
| Install | `npm install` |
| Dev server (http://localhost:5173) | `npm run dev` |
| Production build (into `dist/`) | `npm run build` |
| All done-checks | `npm run check` |
| Quick local check while working (not done; about 2 minutes) | `npm run check:quick` |
| Compile (optimized, rejects `Debug.*`) | `npm run check:make` |
| Tests | `npm run check:test` (or `npx elm-test`) |
| Lint | `npm run check:review` (or `npx elm-review`) |
| Format check | `npm run check:format` (fix with `npx elm-format --yes src tests review/src review/tests`) |
| Tests for the custom review rule | `npm run check:review-rules` |
| Production build check | `npm run check:build` |
| Tools check (balance report runs; browser scripts parse) | `npm run check:tools` |
| Play every level in parallel, results as JSON (needs `npm run dev`) | `node tools/browser/levels.mjs` (see `tools/README.md`) |

**New here?** Start with [`CONTRIBUTING.md`](CONTRIBUTING.md): where things
live, how a change goes, and how to add a unit, tower or level.

The definition of done is that `npm run check` passes. At its core are four
checks from the original brief: compile with
`--optimize`, `elm-test`, `elm-review` with the pinned rule set, and
`elm-format --validate`. It also runs, with the
owner's approval after the Step 0 review, the tests for the custom review rule
and a `vite build`, so a broken dev-server setup can't pass as done. Since
2026-12-10, also with the owner's approval, it runs `tools/check.sh` so the
scripts in `tools/` can't silently break.

`npm run check` takes about 5 minutes (measured 2026-12-12): about 195 s
in `tools/check.sh`, almost all of it the balance report, and about 95 s
in elm-test, most of it `tests/GameFuzzTest.elm`. While working,
`npm run check:quick` compiles, runs every test file except the three slow
ones (listed in `tools/quick-tests.sh`), and runs elm-review and
elm-format, in about 2 minutes. It is a shortcut, not the definition of
done; CI runs the full check on every push, split over several machines
(`.github/workflows/check.yml`; `tools/README.md` says how).

## Compiler version: Elm 0.19.3

The project uses **Elm 0.19.3** (npm package `elm@0.19.3-0`). In Step 0 every
tool was checked against an `elm.json` with `"elm-version": "0.19.3"`: the
compiler (`--optimize`), `elm-format` 0.8.8, `elm-test` 0.19.3-0,
`elm-review` 2.13.5, `avh4/elm-program-test`, and the Vite dev server. None
rejected it, so there was no need to fall back to 0.19.1.

Packages are cached under `~/.elm/0.19.3/packages/`.

### Note on `elm-3d-scene` and `elm-3d-camera`

The project brief warned that `elm-3d-scene` needed a 3.x `elm-3d-camera`.
That is out of date: `elm-3d-scene` **1.1.0** declares
`ianmackenzie/elm-3d-camera 4.0.1 <= v < 5.0.0` and `elm-geometry 4.x`. The
packages were still installed in the recommended order (scene first), and the
solver resolved them without conflict.

## Dev server: Vite + `vite-plugin-elm`

`elm-watch` was the first choice (no bundler), but version 1.x only compiles —
it does not serve pages; a built-in server only exists in the 2.0 beta. Vite
with `vite-plugin-elm` gives compile-on-save and a dev server in one tool, and
the JavaScript side stays small: `main.js` starts the app, keeps the saved
progress in `localStorage`, and passes on what the game reports about play.

## Seeing how the game is played (Rastro)

On the dev server the game can report how it is played to
[Rastro](https://github.com/andrew-schutt/rastro): every click on the page,
including where on the board, and the player's actions (levels started,
won, lost and left, units ordered, commands used). It is off unless asked
for.

1. In a rastro checkout: `pnpm install && pnpm build`, then start its
   collector (`node apps/collector/dist/server.js`, port 4318) and, to look
   at sessions, its dashboard (`pnpm --filter dashboard dev`, app
   `forlorn-hope`).
2. Here: `VITE_RASTRO_DIR=/absolute/path/to/rastro npm run dev`.
   `VITE_RASTRO_ENDPOINT` changes where events go (default
   `http://localhost:4318/v1/logs`).

The browser console says when Rastro is recording, and names the session.

### Recording the hosted game

The hosted game (andrew-schutt.com) records how it is played and sends it to
the owner's collector (its address is in `recording.js`). The list of levels
links to `public/privacy.html`, which says what is recorded and has a button
to turn it off in that browser. Change that page whenever what is recorded
changes. No other copy of the game records: not a preview, a fork or CI.

Rastro isn't on npm yet, so `vendor/rastro-elm.js` is a bundled copy, never
edited by hand. To renew it, build a rastro checkout, then run from there:

```sh
pnpm --filter dashboard exec esbuild "$PWD/packages/elm/dist/index.js" --bundle \
  --format=esm --minify --target=es2020 --legal-comments=none \
  --outfile=/absolute/path/to/forlorn-hope/vendor/rastro-elm.js
```

and put the first line of the old file back, with the new commit. Then run
`tools/browser/recording.mjs` (its first lines say how).

## Keeping dependencies current

Every Monday, on GitHub:

- **Dependabot** opens pull requests for outdated npm packages and GitHub
  Actions (`.github/dependabot.yml`), once a version is a week old. Merge one
  when its checks are green; after one for the deploy actions, check that the
  deploy on `main` works.
- **The "outdated" workflow** checks the Elm packages and the bundled Rastro,
  which Dependabot can't, and keeps one issue open while any is behind.

To check now: `npm outdated`, and `node tools/deps/outdated.mjs`.

## Layout

- `src/Game.elm`, `src/Game/*` — the pure, deterministic simulation:
  `Game` (planning, waves, money, orders and who wins), `Game.Battle` (the
  units, towers, gates and keep on the field, and what a tick does to them),
  `Game.Clock` (fixed timestep), `Game.Level` (what a level is, and the
  rules it must keep), `Game.Levels` (the built-in levels), `Game.Lane` (a
  road: its tiles, path and geometry),
  `Game.Campaign` (which levels are won, open or locked, and the renown
  they paid), `Game.Armory` (the upgrades renown buys), `Game.Board`
  (tiles), `Game.Unit` and `Game.Tower` (unit and tower stats),
  `Game.Command` (the commander's abilities: rally), `Game.Hp` (HP and its
  maximum), `Game.Ticks` (tick counts),
  `Game.World` (the world coordinate
  type). The `NoRenderingInGame` review rule keeps these modules free of
  rendering, browser and HTML imports.
- `src/Render/*` — turns game state into 3D entities (`Board`, `Structures`,
  `Units`, `Shots`, range and rally `Rings`, health `Bars`), lays out the page
  (`Layout`: the HUD panel and the canvas), fits the camera to the canvas
  (`Camera`), and maps the mouse to tiles (`Picking`).
- `src/LevelInPlay.elm` — the game being played together with the board
  meshes built for its level, so the two always match.
- `src/FrameReadout.elm` — the HUD's frame-time readout.
- `src/UnitChoice.elm` — which of the level's units the deploy buttons
  send; always one the level offers.
- `src/Aim.elm` — whether the next board click uses a command.
- `src/Hud.elm` — the side panel while a level is played: status line,
  unit and deploy buttons, defenders, assault controls, hover text.
- `src/LevelSelect.elm` — the list of levels, by chapter, and resetting
  progress, with its own state and messages.
- `src/ArmoryScreen.elm` — the armory, where renown trains the army.
- `src/UnitText.elm` — a unit's description and numbers, as the HUD and the
  armory show them.
- `src/SavedProgress.elm` — writing the campaign's progress for the browser
  to keep, and reading it back.
- `src/Telemetry.elm` — what the game reports about play, and the port it
  leaves by.
- `src/Session.elm` — a level being played: its state, what the player can
  do, and what each of those does.
- `src/BoardView.elm` — the 3D board, and which tile the mouse is on.
- `src/Flags.elm` — what `main.js` passes at the start.
- `src/Main.elm` — which screen the player is on, what the screens share, and
  the page: ports, subscriptions.
- `tests/` — `elm-test` unit and fuzz tests, plus `elm-program-test` tests
  that drive `Main` through its HUD and mouse events. `tests/Support/` holds
  helpers shared by tests and the balance report (`Siege` plays whole
  games; `Fixtures` turns fixture level definitions into levels, failing
  the test if one is rejected, and makes small test campaigns).
- `review/` — the pinned `elm-review` configuration, plus the project rules
  and their tests.
- `docs/ROADMAP.md` — the phased plan for what to build next.
- `docs/STATE.md` — plain-English guide to the state and messages.
- `docs/OPEN-QUESTIONS.md` — design decisions deferred or filled with a
  placeholder.
- `docs/DECISIONS.md` — why things are the way they are, and every check
  change the owner approved.
- `docs/SEED.md` — the original project brief, verbatim.
- `docs/reviews/` — the independent reviews.
- `tools/` — balance report and headless-Chrome scripts (picking, a full
  game, the 200-unit performance check); see `tools/README.md`.

## How to play

Pick a unit (each level offers some of: footman, ram, scout, shieldbearer,
sapper, catapult, war priest; the HUD says what the selected one does; some levels
limit how many of a unit you may use, shown as "2 left" on its button),
then send it
to a lane with the "Deploy to …" buttons or by clicking a lane tile. When ready, press "Start assault". You
can keep deploying during the assault. You win when the keep's HP reaches 0,
and the list of levels then shows your best result (budget left, units
alive). A level pays up to 3 renown: for winning, for enough budget left and
for enough units alive (the panel shows how much). Spend it in the armory,
between levels, on upgrades for your units; you can swap them freely. You lose when you have nothing left on the field and can't send another
unit: each one is too dear or at the level's limit. During the assault, "Pause" stops the game and "Speed up (2×)" runs
it twice as fast. Press F (or the button) for the frame-time readout. The
HUD lists the level's defenders, and hovering a tower, gate or tar tile
describes it; hovering a lookout outlines the towers it speeds up. Some
levels come in waves: when a wave's field clears, the defender adds
towers, you get more budget, and you start the next wave. On The Reserve
and The Last Keep, some of those towers go up beside the road you used
most (or beside every road, if you sent fewer than 10 units); the HUD
shows which as you give orders.

The defenders: archer towers (tall, blue cap) shoot the nearest unit;
ballistas (squat, red bow) reach further, shoot the unit with the most HP
left, and every bolt takes half of a unit's maximum HP; oil cauldrons
(low, black pot, orange oil) reach only a short way but pour on every
unit near them at once. A shieldbearer in range must be shot first by
archers and ballistas; oil doesn't care. Black road tiles are tar: every
unit crosses them at half speed. Lookout towers (slim post, yellow
beacon) never shoot, but the towers near them fire 25% faster until the
lookout falls. Later levels add four more: a cannon's ball goes through
everyone in a line; a mortar's slow shell bursts on whoever stands still or
bunches up, but can't hit close by; a storm spire's lightning jumps between
units close together; and a sniper reaches far (6 m) and picks
out sappers, priests and catapults first, unless a shieldbearer draws its
shot. Gold studs at a tower's foot show its rank: more HP and faster fire.

Sappers attack the first tower beside their road. To send them for another,
click that tower or press the "Sappers" button.

## Rules of the road

- Never hand-edit `elm.json` or `review/elm.json`; use `elm install`
  (or `npx elm-test install` for test dependencies).
- The `elm-review` rule set in `review/src/ReviewConfig.elm` is frozen. Rules
  are not removed, narrowed, or suppressed without the owner's approval.
- One project rule, `NoRenderingInGame` (`review/src/`), was added after the
  Step 0 review with the owner's approval. It rejects any import of
  `Scene3d`, `WebGL`, `Browser`, `Html`, `Svg`, `VirtualDom`, `Math`
  (linear-algebra), `Render` or `Main` (or their submodules) from `Game` /
  `Game.*`, so the pure simulation can't accidentally depend on rendering.
  The `Svg`, `VirtualDom` and `Math` prefixes were added after the final
  review, also with the owner's approval.
  `LevelInPlay`, `FrameReadout`, `Hud` and `LevelSelect` (the app's own
  modules) were added later, each with the owner's approval.
- A second project rule, `NoCatchAllInGame` (Phase 10, with the owner's
  approval), rejects case branches in the game's source (`Game` /
  `Game.*` under `src/`) that match anything (`_`, a plain name, or a
  tuple of those), so a new case of a custom type is a compile error
  wherever it isn't handled.
- A third, `NoUncheckedLevel`, keeps `Level.builtIn`, which makes a level
  without checking it, to `Game.Levels`.

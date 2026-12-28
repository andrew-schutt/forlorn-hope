# Making a change

For someone new to this code, or new to Elm. `README.md` has the commands;
`docs/STATE.md` explains the state and messages with TypeScript comparisons.

## Where things live

Read in this order:

1. `src/Game/Unit.elm` and `src/Game/Tower.elm`: the kinds and their numbers.
2. `src/Game/Lane.elm`, `src/Game/Level.elm` and `src/Game/Levels.elm`:
   roads, what a level is and the rules it must keep, and the levels
   themselves (pure data).
3. `src/Game/Battle.elm`: start at `tick`, which lists what happens in a
   tick, in order. Each step is a function further down the file.
4. `src/Game.elm`: planning, waves, money, orders, and who wins.
5. `src/Session.elm`: a level being played, and what each thing the player
   does changes. `src/Hud.elm` and `src/BoardView.elm` draw it.
6. `src/Main.elm`: the two screens (`LevelSelect` and `Session`), what they
   share, and the page around them.

`Game` and `Game.*` never import drawing or browser code (a review rule
checks it). `src/Render/*` draws and has no game rules.

## How a change goes

1. Write the test, and watch it fail. Rules are tested in `tests/Game/`,
   mostly by setting up one situation with `Game.assaultUnderWay` and running
   a few ticks. HUD flows are in `tests/MainProgramTest.elm`.
2. Make it pass. `npm run check:quick` takes about 45 seconds.
3. If `Model`, `Msg` or the game's state changed, update `docs/STATE.md` in
   the same commit.
4. `npm run check` must pass before the work is done. It takes about 5
   minutes.

Two conventions do a lot of the work here:

- **The compiler finds the places to change.** Every `case` on one of the
  game's types names all its cases, so a new case is a compile error wherever
  it isn't handled. Don't add a catch-all `_ ->` for one: in `Game.*` a review
  rule rejects it.
- **Types that could hold nonsense are opaque.** A `Level`, `Lane`, `Game`,
  `Hp` or `Campaign` can only be made by its own module, which keeps its rules.
  If you want to build one by hand elsewhere, add a function to that module.

Never loosen a test, a fuzzer or a review rule to get a change through. That
needs the owner's approval, recorded in `docs/DECISIONS.md`.

## Adding a unit

Add the case to `UnitKind` in `Game.Unit` and follow the compiler. It stops in
these places, one file at a time:

- `Game.Unit`: `after` (its place in the list) and `stats` (its numbers);
- `Game.Level`: `UnitLimits` needs a field for it, read in `limitIn`;
- `Render.Units`: `colorOf` and `lookOf` (its shape).

The tests then insist on what the compiler can't: a colour that can be told
from every other unit's, also by colour-blind players, and an outline of its
own. If it does something new, add a case to `Ability`; the compiler then
leads to `Game.Battle`. A kind put before the footman or an existing first
case also needs `all` changed (a test fails if you forget).

The compiler also asks for its two armory steps (`Game.Armory`) and its name
in a save (`SavedProgress.kindKey`).

No player sees it until a level lists it in `units`.

## Adding a tower

The same, starting from `TowerKind` in `Game.Tower`: `after` and `stats`
there, then `halfWidthOf`, `towerTop` and `tower` in `Render.Structures`.

## Adding a command

The same, starting from `Command` in `Game.Command`: `after` and `stats`. A
new kind of effect is a case of `Effect`, applied in `Game.Battle`.

## Adding a button

Something the player does on a level is a case of `Session.Msg`, handled in
`Session.update`. The compiler then asks what `Session.telemetry` should
report. Give `Hud.Messages` a field for it and fill that in `Main.viewHud`.
Only a message that leaves the level, or is about the whole app, belongs in
`Main.Msg`.

## Before making something faster

Measure first, and keep the change only if the numbers move. The board is
redrawn every frame; `tools/browser/stress.sh` puts 200 units on it.
Build meshes once (`LevelInPlay`), never in a view.

## Adding a level

1. Write it in `Game.Levels` like the others, and add it to `all` and to a
   chapter in `chapters`. A test fails if a level breaks a level rule or
   the two lists disagree.
2. Find an army that wins it with `tools/balance/run.sh` (add the level to
   `tools/balance/BalanceReport.elm`).
3. Put that army in **both** `tests/Game/ParArmyTest.elm` and
   `tools/browser/par-armies.json`. Nothing checks that they agree.
4. If the level exists to teach something, test that too, not only that the
   army wins.
5. Set its `goals` with `tools/balance/search.sh "<level>"`, and write an
   army for each in `tests/Game/GoalTest.elm`.
6. Play it: `npm run dev`, then `node tools/browser/levels.mjs`.

**Don't rename a level that has been published** without converting old
saves: saves know levels by name, so the old name's win would keep paying
renown and the renamed level would pay again.

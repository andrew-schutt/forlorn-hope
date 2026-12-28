# Game state, in plain English

This file explains the `Model` (the app's state) and `Msg` (the events that
change it) in `src/Main.elm`, the state and messages of its three screens in
`src/LevelSelect.elm` (the list of levels), `src/ArmoryScreen.elm` (training
the army) and `src/Session.elm` (a level
being played), and the simulation state in `src/Game.elm`
(money, orders, waves, who wins) and `src/Game/Battle.elm` (what is on the
field, and what a tick does to it), for a reader who knows TypeScript but not Elm. A level is
drawn by `src/Hud.elm` (the side panel) and `src/BoardView.elm` (the 3D
board and the mouse). A screen that has buttons for something outside itself
takes a record of messages (like a React component's `onPause`, `onRestart`
props), which `Main` fills. In Elm, `update` is a pure
reducer: `(msg, model) => [newModel, effect]`. A "custom type" is a
discriminated union. A `type alias` of a record is a plain object type.

## `Main.Model`: everything the app remembers

```elm
type alias Model =
    { campaign : Campaign          -- which levels are won, open or locked; renown; the army's training
    , screen : Screen              -- the list of levels, the armory, or a level being played
    , frameReadout : FrameReadout  -- the frame-time readout (shown only while playing)
    , window : Window              -- the browser window's inner size, CSS pixels: { width, height }
    , pixelRatio : Float           -- the screen's devicePixelRatio when the page loaded
    , devControls : Bool           -- show the frame-time button (dev server only)
    }

type Screen
    = ChoosingLevel LevelSelect.Model -- the list of levels
    | InArmory Random.Seed         -- the armory, holding only the seed the next level starts from
    | Playing Session              -- a level being played

-- LevelSelect.Model
type alias Model =
    { seed : Random.Seed           -- the seed the next level chosen starts from
    , confirmingReset : Bool       -- asking "forget your progress?" after "Reset progress"
    }

-- Session.Session
type alias Session =
    { play : LevelInPlay           -- the game, and the board and range ring meshes built for its level
    , clock : Clock                -- turns frame times into simulation ticks
    , unitChoice : UnitChoice      -- which of the level's units the deploy buttons/clicks send
    , hoveredTile : Maybe Tile     -- tile under the mouse, if any
    , aim : Aim                    -- NotAiming | Aiming Command: whether the next board click uses a command
    }
```

In TS terms, `screen` is
`{ kind: "choosingLevel", list: { seed: Seed, confirmingReset: boolean } } | { kind: "inArmory", seed: Seed } | { kind: "playing", session: Session }`.
Everything that only makes sense while playing lives in the `Session`, and
the seed lives only on the list and in the armory (Phase 12), which hands it
back. What the armory changes, the army's training, is in the campaign. So the list of levels has no game, clock
or hovered tile to go stale, and entering or leaving a level builds a fresh
record: there is nothing to remember to reset.

`main.js` passes Elm's start-up value ("flags", like a constructor
argument; not a port), a JSON object:
`{ testLevel, window: { width, height }, pixelRatio, savedProgress,
seed, devControls }` (`devControls` is true on the dev server only; `seed` is
a random number per visit, `null` on a test level), read
once from `window.innerWidth`/`innerHeight`, `window.devicePixelRatio` and
`localStorage` (`savedProgress`: what was stored, or `null`).
`Main.init` takes it as raw JSON and `Flags.decode` reads each field on its
own (tests pass raw JSON) (Phase 9): a missing or malformed field falls back to
its default (no test level, 1280 × 720, a ratio of 1, nothing won, the
fixed seed 2026, no developer controls) and the
others are kept, so a wrong shape starts the game instead of throwing. The
campaign starts with the saved levels won (`Campaign.restore`). The app
starts on the list of levels in that window. For test runs only, the dev
server sets `testLevel` to the page's `?level=` name: that built-in level
starts being played at once, locked or not, and an unknown name is
ignored. A production build always passes `null` (`Nothing`).

**The window and the layout** (Phase 8; phones since 2026-12-20). While a
level is played, `Render.Layout.arrangement window` decides where the HUD
goes. In a window at least as wide as it is tall it is a side panel down
the left, 360 px wide, or 260 px below 1100 px wide (`PanelBeside`; the
game sets its width, not the CSS), and the canvas takes the rest of the
window (`Render.Layout.boardDimensions`), so nothing scrolls. In a window
taller than it is wide (a phone held upright, `BoardAbove`), the canvas
goes across the top at the full width and 0.6 of that tall (at most 55%
of the window's height), and the HUD fills the space below at full width,
scrolling on its own if it must; the page gets the class `board-above`.
On a phone held sideways the HUD panel may scroll the same way. The HUD
is told the arrangement (`Hud.Context.arrangement`). `window`
follows resizes (`WindowResized`). The camera is fitted to the canvas's
shape and the level each time it is drawn (`Render.Camera.forLevel`). The
canvas keeps its size in CSS pixels, so mouse positions stay in CSS
pixels, but on a high-DPI screen it draws more pixels: its drawing buffer
is its size times `Render.Layout.drawingScale pixelRatio` (the ratio, kept
between 1 and 2). `pixelRatio` isn't updated after the start: moving the
window to a screen with another ratio keeps the old sharpness until a
reload. Tests' campaigns (`Main.startCampaign`) start in the smallest
desktop window, 1280 × 720, at 1× (phones are smaller and have a layout of
their own).

The frame-time readout stays at the top because it is the player's
preference across levels: switched on in one level, it is still on in the
next. It is drawn and fed with frames only while playing.

Initial state: `Main.startCampaign Levels.all (Random.initialSeed seed)`.
That is a new campaign over every built-in level with nothing won, the list
of levels on screen (holding the seed from the flags), the frame-time readout hidden,
and a 1280 × 720 window at 1× until `init` puts in the real one.
(`startCampaign` is also how tests start campaigns of their own levels.)

A new `Session` (`Session.start upgrades level seed`) is a new game on the
level from that seed, with the campaign's training (Phase 12), a running clock, nothing hovered, the level's first
unit selected, and nothing aimed.

`Aim` (Phase 10) is `NotAiming | Aiming Command`. `Aim.inForce game
aim` is the aim that counts right now: a command picked but no longer
usable (no assault, no units on the field, too dear, cooling down) counts
as `NotAiming`, so the board goes back to sending units. After every
message and frame `Session.dropLapsedAim` also clears it for good, so it can't come back
by itself when the command is allowed again.

`UnitChoice` (in `src/UnitChoice.elm`, Phase 9) is opaque: the level's
units split around the selected one (those before it, it, those after
it). It is made only from a level (`UnitChoice.forLevel`, the first unit
selected), and `select` moves the selection only to a unit in it, so the
selected unit is always one the level offers. `UnitChoice.selected` reads
it.

- `Campaign` (in `Game.Campaign`) is opaque. Inside, it is the levels in
  order and **how many have been won**. Levels must be beaten in order, so
  the won levels are always the first N, and storing just N means "level 3
  won while level 2 is locked" can't be represented. `Campaign.levels`
  gives each level with its `Standing`: `Won` (can be replayed), `Open`
  (the next to beat) or `Locked`. `Campaign.canPlay level` is true for won
  and open levels. `Campaign.recordWin level` only changes anything when
  `level` is the open one. `Campaign.start` keeps only the first copy of a
  level listed twice, since a second copy could never be won. Progress is
  saved (Phase 9): `Campaign.progress`, a `Progress`
  `{ won : List String, bests : Dict String Best, reached : Dict String
  GoalsReached, upgrades : Upgrades }` (the last two since Phase 12: goals
  reached, and the army's training; both are kept inside the campaign too),
  is what goes into
  `localStorage`, `Campaign.restore` rebuilds the campaign from it, and
  `Campaign.reset` forgets it. A `Best` is `{ budgetLeft, survivors }`, each
  the most in any victory on that level (Phase 11). `Campaign.recordBest`
  notes a victory's; `Campaign.best level` is `Nothing` for a level not won,
  or won before results were recorded. Inside, the campaign also keeps any saved names `restore`
  couldn't count yet (a won level after one that isn't won, as when a
  level is inserted mid-campaign, or a level this campaign lacks): they are
  saved again with the rest, so a save never loses a win, and they count as
  soon as every level before them is won.
- `LevelInPlay` (in `src/LevelInPlay.elm`) is opaque: a `Game`, and the
  board and range ring meshes built for its level. It can only be made by
  `LevelInPlay.start upgrades level seed`, which builds them all, and its game can only
  be changed with `LevelInPlay.mapGame`, which ignores a change that would
  leave a game on another level. So the board drawn is always the level
  being played.
- The seed a chosen level starts from is the **current** random state:
  the one stored in `ChoosingLevel` when choosing from the list, or the
  game's own when "Next level: …" is clicked after a victory. Leaving a
  level stores the game's random state in `ChoosingLevel`. So every game
  in a visit
  rolls differently, all following from the one seed in the flags (random
  per visit; 2026 for tests and test levels).

- `Clock` (in `Game.Clock`) is a `Speed` (`Normal | Double`) plus either
  `Running Float` or `Paused PauseReason` (`TabHidden | PlayerPaused`).
  `Running` carries the milliseconds left over from the last frame, which
  are not yet a whole tick. `Paused` carries only why, so a pause can't keep
  stale time around. In TS terms: `{ speed: "normal" | "double", run: {
  kind: "running", carriedMs: number } | { kind: "paused", reason:
  "tabHidden" | "playerPaused" } }`.
- `Ticks` (in `Game.Ticks`) is a count of simulation ticks: every
  cooldown, reload and lifetime (a tower's and a unit's cooldown, a
  catapult's reload, a bolt's `ticksLeft`, and the tick counts in the unit
  and tower stats). It is opaque, like a branded `number` in TS that only
  `Ticks.fromInt` can make: a negative number becomes 0, and
  `Ticks.countDown` stops at 0, so a cooldown can't go negative and can't
  be mixed up with HP, damage or budget. `Ticks.toInt` reads it back.
- `UnitKind` (in `Game.Unit`) is `Footman | Ram | Scout | Shieldbearer |
  Sapper | Catapult | Priest`, like `"footman" | "ram" | "scout" |
  "shieldbearer" | "sapper" | "catapult" | "priest"`. Its numbers come from `Unit.stats` (cost,
  HP, speed, keep damage, gate damage with the ticks between hits), along
  with its name, a one-line `description` the HUD shows under the unit
  buttons for the selected unit, and its `ability`:

  ```elm
  type Ability
      = NoAbility
      | Taunt
      | Sap { towerDamage : Int }
      | Shell Ranged -- Ranged = { range, damage, cooldownTicks }
      | Heal Healing -- Healing = { range, amount, cooldownTicks }
  ```

  Like `{ kind: "none" } | { kind: "taunt" } | { kind: "sap", towerDamage:
  number } | { kind: "shell", range, damage, cooldownTicks } | { kind:
  "heal", range, amount, cooldownTicks }`. One ability per kind: the
  shieldbearer taunts, the sapper saps, the catapult shells, the war
  priest heals; the others have none. `Unit.taunts`, `Unit.saps`, `Unit.towerDamage`,
  `Unit.ranged` and `Unit.healing` read it from a unit's `stats`. The battle
  uses the first three, and for shells and heals the unit's own
  `AbilityState` (below), never a check on the kind's name; the last two
  give the armory its numbers. Towers work the same way: `TowerKind` (in
  `Game.Tower`) is `Archer | Ballista | Cauldron | Lookout | Cannon | Mortar | Spire | Sniper`, and
  `Tower.stats` gives its `name`, a one-line `description` for the HUD,
  `range`, `maxHp` and `role`. A shooter
  has shooting numbers; a spotter (the lookout) has only its speed-up, so
  a lookout with damage or a cooldown can't be written. `range` is how far
  a shooter shoots, or how far a spotter's speed-up reaches.

  Each tower also has a `Rank` (Phase 12): `RankOne | RankTwo | RankThree`,
  written I, II and III. A rank is 40 more HP (`Tower.maxHp rank kind`;
  `stats.maxHp` is a rank I tower's) and 20% faster fire
  (`Tower.fasterPercent`) than the one below, and changes nothing else. The
  level gives it, and it never changes during a game. The board shows it as
  gold studs in front of the tower (none, two or three,
  `Render.Structures.studCount`); the HUD names it on hover ("Archer tower
  II") and says once what the studs mean.

  ```elm
  type Role
      = Shoots { cooldownTicks : Ticks, damage : Damage, targeting : Targeting }
      | Spots { fasterPercent : Int } -- lookout: 25; other towers in its range fire 25% faster

  type Damage
      = Roll { min : Int, max : Int } -- archer: 8-12, random, drawn from the seed
      | Fixed Int -- cauldron: 15 to each unit hit; no seed
      | ShareOfMaxHp { percent : Int } -- ballista: 50% of the struck unit's own max HP (its training counted), rounded up; no seed

  type Targeting
      = Nearest -- archer
      | MostHp -- ballista: most HP left, ties to the nearer, then the lowest id
      | Everyone -- cauldron: every living unit in range
      | SpecialistsFirst -- sniper: the nearest sapper, catapult or priest, else the nearest
      | ThroughNearest { halfWidth : Length } -- cannon: all in a line through the nearest
      | Lob { radius : Length, flightTicks : Ticks, blindSpot : Length } -- mortar
      | JumpingFromNearest { jumps : Int, reach : Length } -- storm spire
  ```

  Like `{ kind: "shoots", cooldownTicks, damage, targeting } | { kind:
  "spots", fasterPercent }`. `Tower.shooting kind` gives a shooter's
  numbers, or `Nothing` for a spotter. A
  unit in range whose kind taunts (the shieldbearer) overrides the rule of
  all but `Everyone`:
  the tower picks among taunting units only.
- `Hp` (`Game.Hp`, Phase 11) is HP with its maximum: `Hp.left` and
  `Hp.most` read it, `Hp.damage` stops at 0 and `Hp.heal` stops at the
  maximum, so a unit's, tower's, gate's or the keep's HP can't leave
  0 to its maximum. `Game.keepHp` still gives a plain number.
- `Tile` is `{ column : Int, row : Int }`, like `{ column: number; row: number }`
  (Phase 11; it was a bare pair, which could be swapped or mistaken for
  any other pair of numbers).
- `FrameReadout` (in `src/FrameReadout.elm`) is
  `ReadoutHidden | ReadoutShown (List Float)`. While shown, it keeps the last
  60 frame deltas (ms), newest first. Values that aren't a real frame time
  (0, negative, NaN, infinite) are ignored, and the rest are clamped to
  0.01 ms – 60 s so the average and fps can't overflow. While hidden, it keeps nothing,
  so a hidden readout can't hold stale samples. It is plain HUD text:
  average, fps, and worst of the recorded frames.

While playing, the level lives inside the game (`Game.level`). `Main` reads
lanes, units and keep HP from there, and the renderer draws it:

- The `LevelInPlay`'s board holds the merged tile meshes for the level,
  one per color: grass, lane, tar and spawn (a tar pit on a spawn tile is
  drawn as spawn, so it can't be seen; no built-in level puts one there).
  Building meshes is expensive, so they are built once, when the level is
  chosen, never in `view` (elm-3d-scene's advice). A test checks that the
  board is built for the chosen level, using a level that isn't the default.
- The keep, towers and gates (`Render.Structures.entity`) are drawn each
  frame from the level together with the game's towers and gates: a tower
  site whose tower the game says is `Destroyed` is drawn as rubble, a
  damaged tower is drawn shorter (`Render.Structures.towerHealth`), and
  each standing gate is drawn lower as it loses HP (a fallen gate isn't
  drawn, unless the level rebuilds it: then its two posts stand with an open
  gateway until it is back). The towers drawn are exactly `Game.towers`: before the first
  assault, the level's towers, all standing at full HP; during a break
  between waves, the battle's (damaged, rubble, and the next wave's new
  towers); then the battle's. `Game.gates` likewise gives the level's
  gates at full HP before the first assault, and the standing ones after. They use
  elm-3d-scene's shared primitives, which cost nothing to build, though
  each block is still its own draw call (by count, about 135 on The Last Keep with all three
  roads answered, 56 of them gold studs, before any units, and before the two draw calls of each
  road's banner).
- `Render.Entries` draws the way in to each road (Phase 12): a banner, green
  or, while the road holds, red, and up to 14 of the units held there, at 60%
  size, standing on the rim outside the board. `entries` is the pure part.

## Saved progress and the port (Phase 9)

Progress is kept in the browser's `localStorage` under
`forlorn-hope.progress`, as `{"version":1,"won":[level names],"best":{level
name: {"budgetLeft":0,"survivors":12}},"goals":{level name:
{"budgetLeft":false,"survivors":true}},"army":{"ram":["former","latter"]}}`
(`src/SavedProgress.elm`). `goals` says which goals were reached; `army` lists
the choice made at each step, for trained kinds only (both Phase 12). `best`,
`goals` and `army` may be missing (older saves), and a part that can't be read
is left out without costing the win. A saved best that meets a goal counts as
having reached it, so an old save arrives with its renown. Training that costs
more than the renown earned is all given up, to be chosen again. Names, not a count, so a save keeps meaning the
same levels if levels are added or reordered; `Campaign.restore` counts
the levels won in order, ignoring unknown names. The page has **two
ports**, both outgoing, both approved by the owner under hard rule 5:
`saveProgress` (to `main.js`, which stores it) and `telemetry` (the
player's actions, for Rastro; see "Telemetry" below). Nothing comes back
through a port: saved progress comes in once, through the flags.

`Main.update` returns `( Model, Cmd Msg )` as Elm requires, but is built
on `Main.updateWithEffect : Msg -> Model -> ( Model, Effect )`, where
`Effect` is `NoEffect | SaveProgress Campaign.Progress`. A `Cmd` can't be
looked inside, so tests check the `Effect`. After every message, if the
progress changed (a first win, a better result, a goal reached, training, or a reset), the effect is
`SaveProgress` with it; otherwise `NoEffect`.

## `Main.Msg`: what can happen

```elm
type Msg
    = ChooseLevel Level
    | ReturnToLevelSelect
    | OpenArmory
    | OnList LevelSelect.Msg       -- something done on the list of levels
    | InArmoryDo ArmoryScreen.Msg  -- something done in the armory
    | OnLevel Session.Msg          -- something done on a level being played
    | FrameElapsed Float
    | ToggleFrameTimeReadout
    | WindowResized Int Int
```

Each screen handles its own messages (since 2026-12-26), so `Main` keeps only
those that change the screen or something both screens share. Like a reducer
that hands `{ type: "onLevel", msg }` to the level's own reducer.

`Main` handles:

| Message | Sent when | What `update` does |
| --- | --- | --- |
| `ChooseLevel level` | a level's button on the list is clicked (locked levels' buttons are disabled), or "Next level: …" is clicked after a victory | If `Campaign.canPlay level`: a new `Session` on it (`Playing`), from the current random state (see above). A locked level, or one not in the campaign, does nothing |
| `ReturnToLevelSelect` | "Back to levels" is clicked (always shown while playing and in the armory) | Leaves the level, even mid-assault, with no confirmation, like Restart: `ChoosingLevel` with the game's random state. The session (clock, pause, hover, selection) is dropped with it |
| `OpenArmory` | "Armory (N of M renown left)" on the list (shown once something is won), or "Armory (N renown)" in the panel (shown once the game is over and a step can be paid for) | the armory, `InArmory`, with the random state passed on. During a game that isn't over it does nothing: training is between levels |
| `FrameElapsed ms` | every browser animation frame, while subscribed (see below) | `Clock.advance` decides how many fixed ticks to run (0–5, or 0–10 at 2× speed), and `Game.steps n` runs them. The raw delta is also recorded in the readout (if shown) |
| `ToggleFrameTimeReadout` | the F key is pressed, or the "Show/Hide frame time (F)" button is clicked (the button exists only with `devControls`, on the dev server; the F key works everywhere) | `FrameReadout.toggle` while playing. On the list of levels it does nothing, because there is no readout to show there |
| `WindowResized width height` | the browser window is resized (`Browser.Events.onResize`, in CSS pixels) | sets `window`, on any screen, and forgets the hovered tile (the board moved under the mouse; the next mouse move picks again). Nothing in the game changes; the canvas, the camera and mouse picking follow it at the next draw |

`Session.update` handles, wrapped in `OnLevel`:

| Message | Sent when | What `update` does |
| --- | --- | --- |
| `SelectUnitType kind` | a unit button ("Footman (cost 10)", "Ram (cost 30)", or "Ram (cost 30, 2 left)" on a level that limits rams) is clicked. Only the units the level offers get a button | `UnitChoice.select kind`: selects it if the level offers it, and otherwise keeps the selection (Phase 9; only offered units have buttons). The HUD shows the selected unit's description |
| `DeployToLane lane` | a "Deploy to … lane" button is clicked, **or** a lane tile on the board is clicked | `Game.deploy selectedUnit lane`. If the road holds, the unit gathers at its entry instead of queueing to walk in. It pays and orders the unit if the level offers it, it's affordable, it's under the level's limit, the lane is one of the level's, and the game isn't over. The buttons are disabled when `Game.canDeploy` is false |
| `StartAssault` | "Start assault" is clicked (shown while planning), or "Start wave N" (shown between waves) | `Game.startAssault` |
| `PauseGame` | "Pause" is clicked (shown during the assault when not paused) | `Clock.pause PlayerPaused`, **only during the assault**; otherwise nothing. The status line reads "Paused." |
| `ResumeGame` | "Resume" is clicked (only shown while paused, for either reason) | `Clock.resume`: running again, with nothing carried over |
| `ChangeSpeed speed` | "Speed up (2×)" or "Slow down (1×)" is clicked (shown during the assault, paused or not) | `Clock.setSpeed`, **only during the assault**; otherwise nothing. A paused clock stays paused. At 2× the status line reads "Assault in progress (2× speed)." |
| `RestartGame` | "Restart" is clicked (always shown) | `Game.restart`: a fresh game on the same level, seeded from the old game's seed. `Clock.restart`: running, nothing carried over, so a pause never outlives the assault it interrupted; the speed is kept, since it is the player's choice. Choosing a level from the list starts at normal speed. The selected unit goes back to the level's first, as on a fresh level (owner's choice, Phase 8); the hovered tile and readout are kept |
| `AimCommand command` | a command's button ("Rally (cost 15)", or "Cancel rally" while aiming) is clicked; shown on levels that offer the command, disabled unless `Game.canCommand` | Toggles: the command being aimed is put down; otherwise, if `Game.canCommand`, it is picked up (`aim = Aiming command`). The line under the button then says "Click the board where your units should rally.", and the board shows the command's reach around the hovered tile (`BoardView.aimRing`) |
| `UseCommandAt command tile` | a board click while a command is aimed (`BoardView.boardClick`) | `Game.command command tile` (it does nothing unless `canCommand`), and the aim goes. Restart also clears the aim, and so does every message after which the game no longer allows the command (out of money, no units on the field, the wave over), so a lapsed aim can't come back by itself after a refund or in the next wave (`Session.dropLapsedAim`, Phase 10 seed review) |
| `TakeBackOrder place order` | a run's "−" button in the queue ("Take back one Ram from North") | `Game.takeBack place order`: the order at that place in `Game.waiting` leaves the queue and is refunded, if it is still the order named. The queue (Phase 10) shows the orders not on the field, in order, as runs of the same unit on the same lane ("2 × Ram → North"; no lane on a one-lane level); each run's button takes back its last order. Held runs come last, marked ", held". It is shown while planning, between waves and during the assault (orders still waiting to enter) |
| `HoldEntry lane`, `OpenEntry lane` | a road's "Hold" button, pressed or pressed again (Phase 12). It reads "Holding (45 s)", with the seconds left, and shows as pressed while the road holds. It is disabled once the game is over, or the time for holding is up in this assault (`Game.canHold`) | `Game.hold`, `Game.open` |
| `ChargeEntry lane` | a holding road's "Charge (n)" button; enabled during an assault with someone held there | `Game.charge` |
| `MarkTower tile` | a mouse click (not a tap) on a standing tower beside a road, on a level with sappers (`Game.canMark`), or the panel's "Sappers:" button, which is labelled with the tower they go for and steps through them in the order an army meets them and then off | `Game.markTower`; also sets `hoveredTile`, so the panel describes that tower |
| `PointAtTile tile` | the mouse moves over the board, or leaves it (`Nothing`); or a click or tap on the board has nothing else to do (not on a lane or, with a mouse, on a tower that can be marked; no command aimed): it points at the tile tapped, or at nothing off the board, which is how a touch screen shows a tower's description and range ring | sets `hoveredTile`. The HUD's hover line then describes what is on that tile: a tower's name, HP, description and damage ("destroyed" if rubble), or for a lookout how many towers it is speeding up (`Game.spedUpBy`), which the board outlines in white; a gate's HP ("broken" once down); or tar. The line is last in the panel, so when a long description wraps it pushes no button down (the Phase 8 player review saw Pause and Restart move mid-battle) |
| `TabVisibilityChanged v` | the tab is hidden or shown | `Hidden` pauses the clock (`TabHidden`) **only during the assault**; if the player had already paused, the pause stays the player's. While planning, between waves or after the end, nothing moves, so it does nothing. `Visible` never does anything: the player resumes with the button |

`LevelSelect.update` handles, wrapped in `OnList`:

| Message | Sent when | What `update` does |
| --- | --- | --- |
| `AskToResetProgress` | "Reset progress" is clicked (shown on the list of levels once something is won) | sets `confirmingReset`: the list asks "Forget the N levels you have won?" with "Yes, forget my progress" and "Keep my progress". |
| `ResetProgress` | "Yes, forget my progress" is clicked | only while `confirmingReset`: `Campaign.reset` (nothing won), the question goes, and the effect saves nothing won. Otherwise nothing. |
| `KeepProgress` | "Keep my progress" is clicked | the question goes; nothing changes |

`ArmoryScreen.update` handles, wrapped in `InArmoryDo` (Phase 12):

| Message | Sent when | What `update` does |
| --- | --- | --- |
| `Train kind step choice` | one of a step's two upgrades is clicked (disabled unless `Campaign.canTrain`) | `Campaign.train`: chooses it, or swaps the step's other choice for it at no cost |
| `GiveUp kind step` | "Give up" is clicked on a step taken | `Campaign.giveUp`: the step goes, and the second with the first; their renown is free again |

`Main` looks at the message and the screen together, and lists every pair by
name. Some pairs do nothing: a message for the screen the player isn't on,
such as a frame that arrives just after leaving a level. A new message is a
compile error until its screen's `update` and `telemetry` say what it does.

**Winning a level.** After every message, if the level being played is
won, `update` records the win and its result in the campaign
(`Campaign.recordWin`, `Campaign.recordBest`).
Recording a win twice changes nothing, so this is safe to repeat. Losing
records nothing.

**Accessibility** (Phase 9). The HUD's status line is a polite live
region (`role="status"`, `aria-live="polite"`): screen readers announce
it when it changes, which is only when the game's phase or the clock's
state changes, never every frame. Every button and the "How to play"
summary show a gold outline when focused from the keyboard
(`style.css`, `:focus-visible`).

**Board clicks.** `BoardView.boardClick session tile` decides (Phase 10): while
a command is aimed (and still usable, `Aim.inForce`), a click on any tile
becomes `UseCommandAt command tile`; otherwise a click on a lane tile
becomes `DeployToLane lane` (`Level.laneAt` of the level being played; none on a tile where two lanes
cross, since the click could mean either); otherwise a click on a tower that
can be marked (`Game.canMark`) becomes `MarkTower tile`, unless a finger made
it (the event's `pointerType` is `"touch"`): a tap only describes the tower, so
on a touch screen the panel's button is what marks. A
click on the board that does none of these becomes `PointAtTile tile`, so a tap on
a touch screen describes the tower there, as hovering does with a mouse. A
click off the board points at nothing (`PointAtTile Nothing`).

**Mouse positions.** These are `offsetX`/`offsetY` from the canvas, in CSS
pixels. The decoder `BoardView.tileUnderMouse` passes them to
`Render.Picking.pointedAt`, which casts a ray from the camera and gives the
tile of the tower or gate it meets first (`Render.Structures.solids`), or of
the ground. While a command is aimed, only the ground counts.
The camera (`Render.Camera.forLevel`, for the level and the current
window) and the board's edges (`Level.size`) are the same ones the scene
is drawn with.
It returns `Nothing` off the board, and also when the ray could only hit the
ground behind the camera. The listeners sit on the wrapper `div.board`. The
canvas fills it exactly, and `offsetX`/`offsetY` are measured from the
canvas (the event target).

**Range rings** (Phase 8). `BoardView.rangeRings game hoveredTile` returns a
list of `Render.Rings.Ring` records, `{ tile, kind, radius }` (the tower's
tile, its kind, and its kind's range), and decides
which towers get a ring on the ground as wide as their range (how far
they shoot, or how far a lookout's speed-up reaches): every standing
tower while planning and between waves, and during the battle and after
the end only the hovered tower. A mortar has a second, inner one: its blind spot. Rubble has none. `Render.Rings` draws
them (cream for shooters, yellow for lookouts). Each ring is trimmed where
it would leave the ground, so its mesh is built for its level, once, with
the board (`LevelInPlay.rings`).

**Health bars** (Phase 8). `Render.Bars.bars game` lists a bar over
every hurt unit, damaged standing tower and damaged standing gate, as
full as its share of HP left; nothing at full HP has one. They are drawn
from the assault on, including the break between waves (rubble stays,
and a damaged tower keeps its bar); while planning nothing is hurt.

**Keys.** `Main.keyDecoder` turns only a plain F (either case) into a
message. F with Ctrl, Cmd or Alt (for example the browser's Find), and
auto-repeat from a held key, produce nothing.

**Subscriptions.** These are always on:

- the tab-visibility event;
- key presses;
- window resizes.

Animation frames are subscribed to only when `Main.wantsAnimationFrames` is
true: a level is being played, its clock is not paused, and either its
game's status is `Assault Running` (not `Assault Stalled`), or the
readout is shown. So on the list of levels, while planning, between waves, while stalled, after the
game ends, or while paused, the app does no per-frame work and doesn't
redraw the 3D scene every frame.

`update` produces two commands, both going out through a port: the saved
progress, when it changed (see "Saved progress and the port" above), and
what the player did, when it is worth reporting (see "Telemetry" below).

## `Game.Game`: the simulation

`Game` is **opaque**: other modules can read it only through functions, and
change it only through the game's own rules. In TypeScript terms, it's a
class with private fields and public getters, and no public constructor
except `initWith` and the test helpers `init` (an untrained army) and the fixture below. So code outside `Game` can't
build the worst kind of impossible state, such as "won, but the keep still
has HP": a won or lost game only comes from a tick. The fixture can start
an assault in situations a real battle wouldn't produce, such as units
bunched closer than spawn spacing; see its section. Only tests use it.

Inside, it is:

```elm
type Game
    = Game
        { level : Level        -- the level this game is played on
        , upgrades : Upgrades  -- what the army is trained in (Phase 12)
        , budget : Int
        , seed : Random.Seed   -- the simulation's own random state
        , phase : Phase
        , bought : List Order  -- every unit bought this game and its lane, dead or alive, every wave
        , held : List HeldEntry -- the roads that hold (Phase 12): { lane : Lane, mustered : List Order }
    , holdLeft : Ticks -- how much longer units can be held in this wave
        , marked : Maybe TowerId -- the tower the sappers go for (Phase 12), if one was chosen
        }

type Phase                     -- internal, not exported
    = PlanningPhase (List Order)                 -- wave 1, before the first assault
    | AssaultPhase WaveNumber Battle             -- the wave number, from 1
    | RegroupPhase Break                         -- the break before wave 2 or later
    | OverPhase Outcome WaveNumber Battle        -- the wave it ended in

type alias Break =             -- internal, not exported
    { wave : WaveNumber                 -- the wave the break comes before
    , orders : List Order               -- its units, paid for
    , defences : Battle.Defences        -- what they will meet
    , answered : Maybe ReserveTarget }  -- where the wave's reserve went up, if it had one

-- in Game.Battle: what carries over between waves
type alias Defences =
    { towers : Dict Int Tower, gates : Dict Int Gate, broken : List BrokenGate, keepHp : Hp, nextUnitId : Int
    , struckKeep : Int }                -- units that reached the keep so far

type ReserveTarget = EveryLane | Beside Lane
```

- `level` and `upgrades` are fixed for the whole game. Tests can run the same rules on a
  modified level, for example one without towers, by passing it to `init`.
  See "`Game.Level` and `Game.Levels`" below for how levels are made.
- `seed` is the simulation's random state, used for tower damage rolls. It
  is advanced explicitly every time a number is drawn and stored back, so the
  same seed and the same inputs always give the same game.
- `budget` is how much the player can still spend. Each deploy pays the
  unit's cost up front. The starting budget comes from the level
  (`Level.budget`, from 100 on The Approach to 330 on Kill Zone). On a
  level with waves, each wave's budget is added at the break before it
  (Reinforcements, The Reserve and The Last Keep; for example 180, then 340
  more).
- The wave number lives inside the phases that have one, so "planning,
  but wave 2" can't be written: planning is always wave 1. `Game.wave`
  reads it (1 while planning) and `Game.waveCount` says how many the
  level has (1 + the level's `waves`). A `Level.WaveNumber` (Phase 11)
  can only come from `Level.firstWave` or `Level.waveAfter` (the next
  wave's number and what it brings, or nothing after the last), so it
  always names a wave the level has. `Level.waveNumber` turns it into a
  number to show; `Game.comingWave` is the wave a break comes before.
- `Phase` is a four-case union (a TS discriminated union with four
  variants):
  - `PlanningPhase orders`: before the attack. `orders` are units paid for
    and assigned to a lane. Nothing moves; ticks do nothing.
  - `AssaultPhase wave battle`: wave `wave` is running. Units exist
    **only** here and in `OverPhase`, so "units walking during planning"
    or "units on the field between waves" can't be represented.
  - `RegroupPhase break`: the break before wave `break.wave`
    (Phase 6). Reached only when a wave's field clears (nothing on it or
    waiting) and the level has another wave. `defences` is what carries
    over: towers (damage and rubble kept, every standing tower ready to
    fire, the new wave's towers added at full HP), gates still standing,
    the keep's HP, the next unit id and how many units have reached the
    keep (`struckKeep`). `answered` is where the new wave's reserve went
    up. A break has no field at all.
    `orders` are the next wave's units, paid for. Nothing moves; ticks do
    nothing. `status` reads it as `BetweenWaves`, and `startAssault`
    turns it into `AssaultPhase` with `orders` waiting.
  - `OverPhase outcome wave battle`: the game ended in `Victory` or
    `Defeat`, in wave `wave`.
    `battle` is frozen as it was on the last tick, so the board can still
    show it (its units, but not its bolts). Ticks, deploys and
    `startAssault` all do nothing. Only this case carries an `Outcome`, so
    "won but still running" can't be represented. The only way into it is
    a tick that decides the game is over.
- `Order` is `{ kind : UnitKind, lane : Lane }`.
- `Battle` (in `Game.Battle`, with `Order`, `Unit`, `Tower`, `Gate` and
  `Shot`) is `{ upgrades, units, waiting, nextUnitId, towers, gates, broken, shots, shells, keepHp, struckKeep, cooldowns }`.
  `struckKeep` counts the units that reached the keep, over every wave;
  `Game.survivors` is that plus the units on the field.
  - `cooldowns : List ( Command, Ticks )` (Phase 10): the commands used
    this wave that aren't ready yet, with the ticks left. A command whose
    cooldown runs out leaves the list, so a listed one always has at least
    a tick left. Each wave starts with none.
  - `gates : Dict Int Gate`: `Gate` is `{ id : GateId, tile, hp : Hp }`,
    a gate still standing, in a map by id (Phase 11; like a
    `Map<number, Gate>`). Gates are numbered from 1 in the level's order;
    only the game makes a `GateId`. They come from the level's gates when the assault starts, at
    full HP (the level's number is its `Hp.most`). A gate whose HP reaches
    0 is removed, so every gate in the list has 1 HP or more.
  - `waiting` holds orders not yet on the field. Each tick, a waiting order
    enters if its lane is clear: the newest unit on that lane has walked at
    least `spawnSpacing` (0.75 m), and fewer than `maxUnitsOnField` (200)
    units are on the field. That gives at most one new unit per lane per
    tick, and the queue keeps its order. The cap is the number the
    performance check measured; a level's budget may buy more, and the rest
    wait.
  - `nextUnitId` numbers units so tests can follow one unit over time. In a
    real game the first unit is 0 (`startAssault` starts the count at 0);
    the test fixture below numbers from 1. Ids only break ties (lowest
    wins), so nothing depends on where they start.
  - `towers : Dict Int Tower`: `Tower` is `{ id : TowerId, tile, kind : TowerKind, rank : Rank, condition : TowerCondition }`,
    in a map by id (Phase 11). Towers are numbered from 1 in the level's
    order, and a later wave's new towers after every tower so far, so the
    map's order is the level's order; a destroyed tower keeps its id.
    `Game.towers` and `Game.gates` still give lists, in id order.
    In wave 1 they are created from the level's towers when the assault
    starts, all standing at full HP and ready; from wave 2 they come from
    the break's `Defences`.

    ```elm
    type TowerCondition
        = Standing { hp : Hp, cooldown : Ticks }
        | Destroyed
    ```

    Like `{ kind: "standing", hp, cooldown } | { kind: "destroyed" }`.
    `hp` runs from 1 to `Tower.maxHp rank kind` (100 for every kind at rank
    I);
    `cooldown` counts down the ticks until it can fire again (0 means
    ready). A destroyed tower is rubble: it has no HP or cooldown, so it
    can't fire and its HP can't go below zero. Sappers damage towers
    and catapults (Phase 4), through `damageTowers` in
    `Game.Battle`: HP only goes down, and a
    destroyed tower stays destroyed (fuzz-tested). Tests can also set HP
    with the fixture `Game.setTowerHp tile hp`, which play never uses. It
    works during the assault only; 0 or less destroys the tower, and more
    than the maximum is kept at the maximum.
  - `shells : List Shell`: a mortar's shells in the air (Phase 12), each `{ from, at, left, flight, damage, radius }`.
    Unlike shots they still have their damage to do: a shell lands when `left`
    runs out, even if its mortar has fallen, and an assault with one in the
    air isn't stalled. A wave that ends drops them.
  - `shots : List Shot`: `Shot` is `{ from, to, ticksLeft, look }` (`look` is `Arrow | Ball | Spark | Burst`, how it is drawn). It is purely visual:
    an arrow from a tower to the unit it hit, or from a catapult to the tower
    or gate it hit; a cannon's ball, from the cannon to the end of its range;
    one leg of a spire's lightning; or a shell bursting where it landed (`from`
    and `to` are the same point). It shows a hit already dealt. There
    are never more than `maxShots` (32); when a new one would exceed that,
    the oldest is dropped.
  - `keepHp` starts at the level's keep HP (`keepHp` in each level of
    `Game.Levels`, from 40 to 185) and never goes below 0. Between waves it carries over as it was.
- `Unit` is `{ id, kind, stats, lane, progress : Length, hp : Hp, action : UnitAction, ability : AbilityState, hurry : Hurry }`.
  `stats` (Phase 12) are the unit's own numbers: its kind's, with the army's
  training counted when it entered the field. Everything a unit does reads
  them; `Unit.stats kind` is only the untrained kind.
  `hurry` (Phase 10) is whether a rally has the unit walking faster:

  ```elm
  type Hurry
      = NotHurried
      | Hurried { fasterPercent : Int, ticksLeft : Ticks }
  ```

  Like `{ kind: "notHurried" } | { kind: "hurried", fasterPercent, ticksLeft }`.
  A hurried unit's step is its usual step plus `fasterPercent` (tar
  still halves it). `ticksLeft` counts down every tick, walking or
  stopped, and at zero the unit is `NotHurried` again, so a `Hurried`
  unit always has at least a tick left (fuzz-tested).
  `ability` is the kind's ability with its own timer, the ticks until it
  may be used again (zero = ready):

  ```elm
  type AbilityState
      = NoTimedAbility
      | Shells Unit.Ranged Ticks  -- the catapult: its shell's numbers and reload
      | Heals Unit.Healing Ticks  -- the priest: its heal's numbers and cooldown
  ```

  Like `{ kind: "none" } | { kind: "shells", shell: Ranged, reload: Ticks }
  | { kind: "heals", heal: Healing, cooldown: Ticks }`. A unit gets it
  from its kind on entering the field and keeps that case for life; only
  the timer changes. A footman, ram, scout, shieldbearer or sapper has no
  cooldown to read (before Phase 10 every unit had an `abilityCooldown`
  that stayed 0 for them). A catapult fires at the nearest standing tower or
  gate within its range whether it is walking or stopped, and each shot
  shows a bolt, like a tower's.
  `progress` is the distance walked along the lane, in meters (an
  `elm-units` `Length`). It never decreases. When it reaches the lane's
  end, the unit hits the keep and leaves the field. `Battle.unitPosition`
  turns it into a world point.

  ```elm
  type UnitAction
      = Walking
      | Attacking { gate : GateId, cooldown : Ticks }
      | Sapping { tower : TowerId, cooldown : Ticks }
  ```

  Like `{ kind: "walking" } | { kind: "attacking", gate: GateId, cooldown: number }
  | { kind: "sapping", tower: TowerId, cooldown: number }`.
  A walking unit that reaches the next standing gate on its lane stops at
  the gate tile's near edge (`Lane.gateStop`: half a tile before its
  center) and attacks it. It hits for its kind's `gateDamage` whenever its
  `cooldown` runs out (`attackCooldownTicks`). When the gate falls, its
  attackers walk on. No unit is ever inside a standing gate (fuzz-tested).
  A unit can be past one only where gates are rebuilt (Crossroads): the gate
  went up again behind it.
  A walking sapper also stops for a standing tower beside its lane: the marked
  one if that is still ahead, otherwise the first
  (`Lane.sapStop`: the center of the first lane tile, after the spawn
  tile, that shares an edge with the tower) and saps it for its
  tower damage (its `Sap` ability) whenever its cooldown runs out. When the tower is
  destroyed, the sapper walks on. Whichever stop comes first, gate or
  tower, is the one it makes.

### Reading a game

| Function | Returns |
| --- | --- |
| `status` | `Planning`, `BetweenWaves`, `Assault Running` / `Assault Stalled`, or `Over Victory` / `Over Defeat`. A plain union with no game data inside (like `"planning" \| "betweenWaves" \| { assault: "running" \| "stalled" } \| { over: "victory" \| "defeat" }`), so nothing can be built from it. Before Phase 10, "stalled" was a separate true/false (`isStalled`) that `Main` combined with the status by hand |
| `wave`, `waveCount` | the wave being planned or fought (from 1), and how many the level has |
| `reserveTarget` | where the reserve would go if the next wave with one began now: `Beside lane` (the lane with the most units ordered this game, a tie going to the lane listed first) or `EveryLane` (fewer than `Level.fewestToRead`, 10, ordered in all). `Nothing` when no reserve is still to come. The HUD shows it live |
| `reserveAnswered` | in a break only: where this wave's reserve went up |
| `isInAssault` | true while an assault is under way, running or stalled: the only time Pause and the speed control apply |
| `level`, `budget`, `seed` | the fields of the same name |
| `unitStats kind` | a kind's numbers in this game, training counted: what the HUD shows |
| `unitUpgrades kind` | the names of the upgrades the kind has in this game, for the HUD's "Trained: …" |
| `savings` | what a victory now would leave unspent (Phase 12): the budget, plus the cost of orders still waiting. The money of a wave never played isn't counted. A level's budget goal and best result count this |
| `keepHp` | the level's value before the first assault, the battle's afterwards (between waves too) |
| `brokenGates` | the gates being rebuilt, each `{ gate, left }`: the gate as it will stand (full HP) and the ticks until then, 0 when it is only waiting for units in its gateway to pass. Always empty on a level whose `gateRepair` is `StaysBroken` |
| `gates` | the standing gates: the level's at full HP before the first assault, then the battle's (between waves too) |
| `towers` | the level's towers, every one standing at full HP and ready, before the first assault; then the battle's, standing or destroyed (between waves, with the next wave's towers added). The renderer draws this list directly |
| `queue` | every waiting order with its place (what `takeBack` goes by) and whether it is held |
| `shells` | the mortar shells in the air, each with where it was fired from, where it will land and the ticks left; empty when no assault is running |
| `units`, `shots` | what's on the field; empty lists while planning and between waves. After the end, `shots` still returns the last tick's bolts; the view chooses not to draw them |
| `waiting` | orders paid for but not on the field yet: `marching`, then those mustered at the entries that hold |
| `marching` | the orders that go in by themselves: all but the mustered ones while planning or between waves, then those still waiting for their lane |
| `canHold`, `holdLeft` | (Phase 12) whether a road can be told to hold, and the ticks left for holding in this wave: the level's `holdLimit` at the start of each wave, running down only in the assault, while someone is held. At zero every road opens, everyone held walks in, and no road can hold until the next wave |
| `isHolding lane`, `mustered lane` | (Phase 12) whether units sent to this lane gather at its entry, and the orders gathered there, in the order they were sent |
| `Assault Stalled` (in `status`) | during an assault, when nothing can happen until the player acts: no units on the field, none walking in, no bolts or shells in flight, no gate being rebuilt and nobody held outside (held units walk in when their time is up, so something will happen). No animation frames are asked for. There is money to send more, and it is the last wave: "Your units are spent and the keep still stands. Send more, or restart." Before the last wave an empty field with nobody mustered isn't a stall: the next tick begins the break (this was a bug: the game stopped asking for frames and never reached the break) |

### Changing a game

All pure: each takes a game and returns a new one.

- `deploy` (does nothing unless the level offers the unit, it's
  affordable, it's under the level's limit, the lane is one of the level's,
  and the game isn't over),
  `startAssault`, `restart`, and `steps n`;
- `canAfford`, `canDeploy` (the level offers it, it's affordable, it isn't
  at the level's limit for its kind, and the game isn't over) to ask first;
- `canCommand command game`, `command command tile game` and
  `commandCooldown command game` (Phase 10): a commander's ability
  (`Game.Command`; rally is the only one). `command` does nothing unless
  an assault is under way, the level offers the command
  (`Level.commands`), the player can afford it, its cooldown has run
  out, and at least one unit is on the field (units waiting to enter
  don't count). Then it pays the cost, starts the cooldown, and applies the effect
  around the tile's center. Rally (cost 15, cooldown 5 s) hurries every
  unit within 2.5 m, on any lane, by 50% for 4 s. It is a moment, not a
  place: a unit that walks into the area afterwards isn't hurried.
  `commandCooldown` is the ticks until it is ready (zero when ready or no
  assault is under way).
- `takeBack place order game` (Phase 10): the order at that place in
  `waiting` leaves the queue, its cost is refunded, and it stops counting
  against the level's limit, but only if it is still the order named (a
  queue moves as units enter the field). Works while planning, between
  waves and during the assault; not once the game is over.
- `hold lane`, `open lane`, `charge lane` and `canCharge lane` (Phase 12):
  every lane's entry is open or holds. Units sent to one that holds gather
  there (`mustered`) and never enter by themselves. `hold` also gathers the
  units still outside, ahead of those already mustered. `charge` (only
  during an assault, with someone mustered) moves the group to the end of
  the queue, in order, and the entry **goes on holding**, so the next group
  can gather meanwhile. `open` lets everyone in and stops holding. An entry
  holds from one wave to the next; `restart` opens them all. A mustered unit
  counts as ordered (against limits, and for where the reserve goes) and as
  budget not risked; it can be taken back but can't change lanes. Inside,
  `Game` keeps `held : List HeldEntry`, the roads that hold, each with its
  own mustered units, so nobody can be mustered at an open road.
  `Game.Battle` knows nothing of holding. `queue` lists every waiting order
  with its place (what `takeBack` goes by) and whether it is held.
- `markTower tile`, `markedTower`, `canMark tile` and `markable` (Phase 12):
  the tower the sappers go for. `Game` keeps `marked : Maybe TowerId`. A
  sapper on a road beside the marked tower, not yet past it, walks by every
  other tower to it, leaving one it is already sapping; every other sapper
  stops at the first, as before. Marking it again takes the mark off. A
  destroyed tower counts as unmarked, and `restart` clears the mark. A sapper
  sent to a tower it can reach from where it stands keeps the wait until its
  next blow, so switching the mark to and fro gains nothing. `markable` lists
  the towers in the order an army meets them, `{ tower, number }`: the number
  tells several of a kind apart, stays when another falls, and is `Nothing` for
  the only one of its kind.
- `remaining kind game`: how many more of that kind the level lets the
  player use this game (its limit minus every one bought so far, dead or
  alive), or `Nothing` if the level doesn't limit it.

### The test fixture: `assaultUnderWay`

Tests need exact situations, such as one unit next to one tower.
`Game.assaultUnderWay setup` starts an assault from a description of the
battlefield (`Setup`: level, seed, budget, keep HP, units, waiting orders,
bolts). Every tower in the level is on the field and ready to fire. It
**corrects** values outside the ranges the real game keeps to, instead of
trusting them:

- units are numbered 1, 2, 3, ... in the order given;
- unit HP is kept between 1 and the unit's maximum, and progress on the
  lane and not past any gate (all of the level's gates stand, at full HP);
  units start walking, with their `AbilityState` ready (a catapult is
  ready to fire, a priest to heal); a
  unit placed exactly at a gate, or a sapper exactly beside a tower,
  starts attacking it on the next tick;
- keep HP is kept between 1 and the level's keep HP;
- the budget is kept between 0 and the level's starting budget;
- units and orders on lanes that aren't in the level, or of kinds the level
  doesn't offer, are dropped, and at most `maxUnitsOnField` units are kept
  (the first ones given);
- units and orders past the level's limit for their kind are dropped,
  counting units first, then orders; the ones kept count as bought, so
  they count against the limit;
- only the newest `maxShots` bolts are kept, each with at
  least 1 tick left and no more than its look is shown for
  (`shotLifetime`: 20 for a cannon's ball, 8 for the rest).

Allowed on purpose, because tests need them: a unit may start exactly at
the end of its lane (the next tick it hits the keep), and units may be
anywhere along their lanes, closer together than spawn spacing would allow.

It always starts in wave 1's assault, with only the first wave's towers. A
test that needs a won or lost game, or a break between waves, sets up the
situation and runs a tick, so the real rules decide the outcome.

`steps n` runs n fixed ticks of 1/60 s. A tick of a stalled assault
(`Assault Stalled`) changes nothing but the outcome: cooldowns, reloads
and the random state wait for the player, so it doesn't matter how many
frames arrive during a stall (the frame-time readout asks for them).
Before the Phase 10 seed review, a stall shown with the readout ran its
cooldowns down and one without it didn't. Otherwise each tick
does this. Steps 0 to 9 are `Battle.tick`, whose code lists them in this
order; step 10 is `Game`'s own (the unexported `step` and `decide`):

0. Count down every command's cooldown (`cooldowns`); a ready one leaves
   the list.
1. Move every walking unit (and every unit whose gate or tower has
   fallen) one tick at its kind's speed (plus its hurry's percent, if a
   rally hurried it; then its hurry counts down a tick, walking or not),
   or half that if it stands on a
   tar pit at the start of the tick (`Lane.tileAt`: tile k of a lane runs
   from k − 0.5 m to just short of k + 0.5 m along it), never past its
   next stop: the next standing gate on its lane,
   or, for a sapper, the marked tower if it is beside its lane and ahead,
   otherwise the next standing tower beside it (`Lane.sapStop`).
   A unit that reaches a gate stops and attacks it; a sapper that reaches
   a tower stops and saps it.
2. Units at a standing gate hit it when ready (`gateDamage`, e.g. footman
   2, ram 30): the first hit lands on the tick the unit arrives, then one
   every `attackCooldownTicks` (60 for most units, once a second). A gate
   at 0 HP is removed.
3. Sappers at a standing tower hit it the same way, for their tower damage
   (25, every 30 ticks). A tower at 0 HP is destroyed (`damageTowers`).
4. A unit that reaches the end of its lane hits the keep for its
   `keepDamage` (e.g. footman 10, ram 10) and leaves the field.
5. Age the bolts and drop expired ones.
6. Fire the catapults: each counts down the reload in its `Shells`
   ability state, and a ready one hits
   the nearest standing tower or gate within its range (3.5 m; ties go to
   towers), walking or not, adds a bolt, and reloads (90 ticks). Towers
   and gates take the damage through the same `damageTowers` and
   `damageGates` as above. This comes before the towers fire, so a tower
   a catapult destroys doesn't fire this tick.
6b. Heal (`Battle.healUnits`): each war priest counts down its
   heal timer (`Heals`). A ready one with some other living unit within
   1 m hurt heals every other living unit within 1 m by its amount
   (6 HP, then 60 ticks), never above that unit's max HP. Never itself;
   several priests' heals add up; reach is measured from where everyone
   stands before any heal lands. With nobody near hurt it stays ready.
   This comes before the towers fire, so a heal can save a unit from
   this tick's arrow.
6c. Rebuild gates (`Battle.rebuildGates`), only on a level whose `gateRepair`
   is `RebuiltAfter ticks` (Crossroads). A gate that fell this tick joins
   the battle's `broken` list with that many ticks to go; those already on
   it count down. One at 0 stands again at full HP once no unit is in its
   gateway, and leaves the list.
6d. Land the shells whose flight is over (`Battle.landShells`): each hits
   every living unit within its radius of where it was aimed, and leaves a
   `Burst` shot.
7. Fire the towers, in level order. Destroyed towers and spotters (the
   lookout) do nothing here. Each standing shooter counts down its
   cooldown. A ready tower hits its target
   (`Battle.aimAt`): among the living units within its kind's
   range, what its kind's `targeting` picks: the nearest (`Nearest`, ties
   to the lowest id), the one with the most HP left (`MostHp`), both
   among taunting units only if a shieldbearer is in range, or all of
   them (`Everyone`). It does its kind's `damage` to each (a roll uses
   the seed, once per unit hit; a fixed amount or a share of max HP
   doesn't), adds the shots that show it (one arrow or ball; a spark for each
   jump of a storm spire; none for a mortar until its shell lands), and resets its
   cooldown to its kind's `cooldownTicks`, shortened by its rank and by a
   standing lookout tower within 2 m (`Battle.cooldownAfterShot`): the two
   percentages are added, so 45% faster means 100/145 of the wait, rounded
   up. Lookouts don't stack. `Game.spedUpBy tile game` lists the standing
   shooters the lookout on that tile is speeding up, by the same reach
   test (`Battle.speedUp`), for the HUD. A ready tower with nobody in
   range stays ready. Archer tower: 2.5 m, 8–12, 40 ticks. Ballista:
   3.5 m, half the struck unit's own max HP rounded up, 120 ticks. Cauldron:
   1.5 m, 15 to each, 150 ticks. The Phase 12 towers aim at the nearest
   unit too, taunting ones first, and then (`Tower.Targeting`):
   - `ThroughNearest` (cannon): everyone within 0.35 m of the line from the
     tower through that unit to the end of its range;
   - `Lob` (mortar): nobody yet. A shell flies to where that unit stands and
     lands 45 ticks later. It can't aim within its 1.5 m blind spot;
   - `JumpingFromNearest` (storm spire): that unit, then up to 4 more, each
     within 0.7 m of the last. Units marching in line are 0.75 m apart along
     the road, so on a straight only a crowd passes it on; round a bend they
     are nearer than that (0.53 m at the least), and a column passes it on
     once or so;
   - `SpecialistsFirst` (sniper): the nearest sapper, catapult or priest
     (`Unit.isSpecialist`), and only then the nearest of the rest.
8. Remove units at 0 HP. HP is clamped at 0, never negative.
9. Let waiting units enter (one per clear lane, while the field has room).
10. Decide the phase. Keep HP 0 means `Over Victory`, in any wave. While
   any unit is mustered at an entry that holds, no wave ends and nothing is
   lost: with the field empty and nobody walking in, the assault is
   `Stalled` until the player acts. Otherwise, if no units are on the field
   and none are walking in, and the level has another
   wave, the break begins (`RegroupPhase`): the wave's budget is added and
   `wave` goes up. In the last wave, with the field clear and the player unable
   to buy any unit the level offers (each is too dear or at its limit),
   it is `Over Defeat`. Otherwise the assault goes on.

## `Game.Level` and `Game.Levels`: levels

`Game.Level` says what a level is and what rules it must keep;
`Game.Levels` holds the built-in ones, as data.

A `Level` is **opaque**, like `Game`. The way to make one is
`Level.fromDefinition`, which takes a `Definition` (plain data) and returns
either `Ok level` or `Err problems`. In TS terms:
`(d: Definition) => { ok: true, level: Level } | { ok: false, problems: Problem[] }`.
So the game can trust any `Level` it's given. Inside, a checked level
keeps its units and lanes as a first one and the rest (Phase 9), so a
level with no units or no lanes can't be written, and `Level.firstUnit`
needs no fallback; `units` and `lanes` still give plain lists.

A level's lanes are written as `Lane.Definition`s (plain data), and the
level turns each into a `Lane` once (Phase 11). `Lane` (in `Game.Lane`) is
opaque: it holds the lane's tiles, path and length, so a unit walking or a
tower measuring reads them instead of working them out again. Units and
orders carry a `Lane`. `Lane.name` gives its name and `Lane.definition` the
data it was built from (by `Lane.fromDefinition`, which checks nothing: the
rules about lanes are the level's). The geometry is there too: `Lane.tiles`
(the tiles a lane covers, in walking order), `Lane.length`, `Lane.pointAt`
(the point a given distance along it), `Lane.tileAt` (the tile a unit stands
on at a given distance: tile k runs from k − 0.5 m to just short of
k + 0.5 m), `Lane.gateStop` (where a unit stops in front of a gate tile) and
`Lane.sapStop` (where a sapper stops beside a tower: the center of the first
lane tile sharing an edge with it, not counting the spawn tile or the last
tile).

```elm
type alias Definition =
    { name : String              -- shown to the player, e.g. "Two Roads"
    , briefing : String          -- one line on the level's threat, never naming a unit
    , units : List UnitKind      -- what the player may deploy, in HUD order
    , size : Board.Size          -- { columns : Int, rows : Int }
    , lanes : List Lane.Definition -- { name, start : Tile, legs : List ( Heading, Int ) }
    , keep : Keep                -- { southWest : Tile, northEast : Tile }
    , keepHp : Int
    , budget : Int               -- what the player starts with
    , towers : List TowerSite    -- { tile : Tile, kind : TowerKind, rank : Rank }
    , gates : List GateSite      -- { tile : Tile, hp : Int }
    , holdLimit : Ticks          -- how long units can be held in each wave: 30 s with one road, 45 s with more
    , gateRepair : GateRepair    -- StaysBroken, or RebuiltAfter ticks (Crossroads only)
    , tarPits : List Tile        -- lane tiles where units walk at half speed
    , unitLimits : UnitLimits    -- { footman : Maybe Int, ram : Maybe Int, … }: most of a kind per game, Nothing = budget only; levels write { noLimits | ram = Just 4 }
    , waves : List Wave          -- assaults after the first: { budget : Int, towers : List TowerSite, reserve : List ReserveTower }
    , commands : List Command    -- the commander's abilities offered here (Phase 10), in HUD order
    , goals : Goals              -- { budgetLeft : Int, survivors : Int }: what pays renown beyond winning (Phase 12)
    }
```

A valid level has:

- a name that isn't blank, and at least one unit to deploy, none listed
  twice;
- at least one lane, and no two lanes with the same name or a blank name;
- everything on its own board (`size`);
- lanes that start on any edge of the board (Phase 11; column 0 only,
  before), stay on it, never cross themselves, never enter the keep, and
  end next to it, with at least one leg and every leg at least one tile
  long;
- lanes that share a tile only where they cross at right angles, each
  walking straight through (Phase 11; not where either starts, ends or
  turns). Units on crossing lanes don't block each other;
- a keep that covers at least one tile, all on the board;
- keep HP of at least 1 and a budget of at least 0;
- towers on the board, off every lane, off the keep, one per tile, counting
  every later wave's towers too (so a wave's tower never lands on an
  earlier tower's site, rubble or not);
- each reserve tower with exactly one tile for every lane, by name
  (`ReserveMissesLane`, `ReserveListsLaneTwice`, `ReserveForUnknownLane`),
  and every one of those tiles as free as a tower's own, since any may be
  used;
- each later wave's budget at least 0 (`NegativeWaveBudget wave`, with the
  wave numbered from 2);
- gates on lane tiles, at least two tiles from their lane's spawn (a unit
  stopped at a gate on the next tile would stand within the 0.75 m spawn
  spacing and block that lane for good), never where two lanes cross, one
  per tile, with at least 1 HP;
- tar pits on lane tiles (a spawn tile is allowed), one per tile, never
  under a gate. A tar pit has no HP: nothing attacks it or destroys it;
- unit limits only for units the level offers, each at least 1 (one per
  kind by the record's type). `Level.unitLimit kind level` reads one;
- goals of at least 1 each, so winning alone never reaches one.

Each broken rule is reported as a `Problem`, naming the lane or tile, for
example `TowerOnLane { column = 4, row = 7 }` or `LaneDoesNotReachKeep "North"`. `Level.describeProblem` turns one into a sentence, such as "A tower
at (4, 7) stands on a lane."

`Levels.all` lists the built-in levels in campaign order: `Levels.approach`
("The Approach"), `Levels.twoRoads` ("Two Roads", the original level; tests
use it as their default), `Levels.longWay` ("The Long Way"),
`Levels.killZone` ("Kill Zone"), `Levels.gatehouse` ("The Gatehouse",
the first level with a gate), and the Phase 4 levels, one per new unit:
`Levels.drawingFire` ("Drawing Fire", scouts), `Levels.shieldWall` ("Shield
Wall", shieldbearers), `Levels.sappersRoad` ("Sappers' Road", sappers) and
`Levels.outOfReach` ("Out of Reach", catapults), then the Phase 5 levels,
one per new defender: `Levels.heavyBolts` ("Heavy Bolts", ballistas) and
`Levels.boilingOil` ("Boiling Oil", cauldrons), `Levels.tarRoad` ("Tar
Road", tar pits) and `Levels.lookout` ("The Lookout", the lookout tower),
then Phase 6's `Levels.gauntlet` ("The Gauntlet", the war priest) and
`Levels.reinforcements` ("Reinforcements", the first level with two waves),
then Phase 12's `Levels.downTheBarrel`, `fallingFire`, `theStorm` and
`marksman`, each built around a new tower (cannon, mortar, storm spire,
sniper),
then Phase 11's exam levels, starting with `Levels.crossroads`
("Crossroads", the first whose roads cross and the first with a way in
from the north) and `Levels.theReserve` ("The Reserve", two waves, the
first where the defender responds), `Levels.watch` ("The Watch", a lookout
on each road) and `Levels.lastKeep` ("The Last Keep", two waves, a reserve
and three roads).
Built-in levels are made with `Level.builtIn`, not `fromDefinition`, so
there is no result to unwrap for a level written in the code. It checks
nothing, so only `Game.Levels` may call it (the `NoUncheckedLevel` review
rule), and a test checks that every level in `Levels.all`
would pass it.

**A reserve** (Phase 11) is a wave's towers whose place the player decides:
`ReserveTower = { kind : TowerKind, rank : Rank, tiles : List ( String, Tile ) }`, one
tile per lane. When the wave before it ends, `Game` asks `readPlayer` which
lane was used most and `Level.arriving lanes wave` gives the towers that
join: the fixed ones, then the reserve on those lanes' tiles. An order
taken back stops counting; one sent during the assault counts.
`Level.waveSites wave` is every tile a wave may use, for the checks and for
the camera, which keeps room for a reserve wherever it goes.

`Levels.chapters` groups the built-in levels by what they teach, in
campaign order ("Learning the siege", "Your new troops", "Their new
defences", "Engines of war", "The last lines"), and `Levels.chapter level` names a level's
chapter; the list of levels shows them that way (Phase 9). The list shows
each level as a card with its number, standing ("Won", "Next" or
"Locked") and a button named exactly as the level; the next level's
briefing is shown above the grid, a won level's is its card's tooltip,
and a locked level's isn't shown at all. It also says "N of M won" (counting levels that show as won, not saved
names that don't count yet), and
"Every level won" once they are.

Reading a level: `definition`, `name`, `briefing`, `units`, `firstUnit`, `size`, `lanes`, `firstLane`, `keep`, `keepHp`, `budget`, `gates`, `holdLimit`, `gateRepair`,
`towers`, `ranks` (those its towers have in any wave), `tarPits`, `waves` (the assaults after the first), `waveAfter`,
`laterWave` and `firstWaveOf` and `isLastWave` (wave numbers), `commands`, `goals`, `unitLimit`, `keepTiles`, `laneAt`,
and the HUD's lines `gateDescription`, `tarPitDescription` and `reserveDescription`. `describeProblem` turns a `Problem` into a
sentence. The panel describes each kind of tower in a line, unless that would
take more than `Hud.mostDefenderLines` (7): then it names each wave's towers,
and pointing at one describes it. Two changes can't make a level invalid, so they're
offered for tests and later for level variants: `withBudget` (a negative
amount becomes 0) and `keepTowers` (keep only the towers that pass a test,
in every wave).

## `Game.Armory`: training the army (Phase 12)

Each unit kind has two steps, and each step is a choice of one of two
upgrades. The first step costs 3 renown, the second 5.

```elm
type Training = Untrained | OneStep Choice | TwoSteps Choice Choice
type Choice = Former | Latter      -- the upgrade listed first, or the other
type Step = First | Second
```

Like `{ kind: "untrained" } | { kind: "oneStep", first } | { kind: "twoSteps",
first, second }`, so a second step without a first can't be written.
`Upgrades` is opaque: one `Training` per kind, so a new kind doesn't compile
until it has its upgrades. An `Upgrade` is a name and one `Change` (such as
`MoreHp 10`), and both what it does (`Armory.stats upgrades kind`) and the
text the player reads (`Armory.describe`) come from that change, so they
can't disagree. Upgrades never change what a unit costs.

**Renown is worked out, never stored.** `Campaign.renown` gives `{ earned,
left }`: 1 for each level won and 1 for each of its goals reached in any
victory, less what the training costs. So it can't be paid twice, a replay
can only add to it, and giving a step up returns it. The goals reached are
stored as yes or no, apart from the best results, so making a goal harder in
a later version takes nothing back. `Campaign.knownKinds` are the kinds
offered on won and open levels, and any already trained (so training can
always be given up): only those can be trained. `Armory.describe kind change`
gives the number before and after, "+10 HP (30 → 40)".

## `Game.Clock`: the fixed timestep

`Clock.advance ms clock` returns `( ticksToRun, newClock )`. Each frame's
delta is clamped to 0–250 ms; NaN and negative values count as 0. At most 5
ticks run per frame. Time beyond that is dropped, so the leftover is always
less than one tick. A background tab that comes back after 10 seconds
therefore runs 5 ticks, not 600. In practice the 5-tick cap (about 83 ms of
game time) is what limits a long frame; the 250 ms clamp is a second guard.
At 2× speed the clamped delta is doubled before it is turned into ticks, and
the cap is 10 ticks per frame (`ticksPerFrameCap`), so a 60 fps frame runs
two ticks. `Clock.accumulate speed carried delta` is the pure arithmetic,
exposed so it can be fuzz-tested at both speeds.

## Telemetry (2026-12-18)

`Main.update` also sends `Main.telemetry msg before after` through the
`telemetry` port (`src/Telemetry.elm`): a list of events, each a fixed
name such as `level.won` and its details (`Text`, `Whole` or `Flag`
values). `Session.telemetry`, `LevelSelect.telemetry` and `ArmoryScreen.telemetry` say what each of their
messages reports. It is a pure function of the message and the model before
and after it, so tests call it directly, as they check `Effect`. `main.js`
passes the events to Rastro on the dev server with `VITE_RASTRO_DIR` set,
and on the hosted game unless the player opted out (`recording.js`);
otherwise nothing listens. The events and why are in
`docs/DECISIONS.md`, "Telemetry for Rastro".

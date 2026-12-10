# Game state, in plain English

This file explains the `Model` (the app's state) and `Msg` (the events that
change it) in `src/Main.elm`, and the simulation state in `src/Game.elm`, for
a reader who knows TypeScript but not Elm. In Elm, `update` is a pure
reducer: `(msg, model) => [newModel, effect]`. A "custom type" is a
discriminated union. A `type alias` of a record is a plain object type.

## `Main.Model`: everything the app remembers

```elm
type alias Model =
    { game : Game              -- the simulation (see below)
    , clock : Clock            -- turns frame times into simulation ticks
    , selectedUnit : UnitKind  -- which unit the deploy buttons/clicks send
    , hoveredTile : Maybe Tile -- tile under the mouse, if any
    , frameReadout : FrameReadout -- the HUD's frame-time readout
    }
```

Initial state: `Game.init Level.level (Random.initialSeed 2026)`, a running
clock with nothing carried over, `Footman` selected, nothing hovered, and the
frame-time readout hidden.

- `FrameReadout` (in `src/FrameReadout.elm`) is
  `ReadoutHidden | ReadoutShown (List Float)`. While shown, it keeps the last
  60 frame deltas (ms), newest first. While hidden, it keeps nothing, so a
  hidden readout can't hold stale samples. It is plain HUD text: average,
  fps, and worst of the recorded frames.

- `Clock` (in `Game.Clock`) is `Running Float | Paused`. `Running` carries the
  milliseconds left over from the last frame, which are not yet a whole tick.
  `Paused` carries nothing, so a pause can't keep stale time around. In TS
  terms: `{ kind: "running", carriedMs: number } | { kind: "paused" }`.
- `UnitKind` (in `Game.Unit`) is `Footman | Ram`, like `"footman" | "ram"`.
- `Tile` is `( column, row )`, like `[number, number]`.

## `Main.Msg`: what can happen

| Message | Sent when | What `update` does |
| --- | --- | --- |
| `SelectUnitType kind` | a unit button ("Footman (cost 10)", "Ram (cost 30)") is clicked | sets `selectedUnit` |
| `DeployToLane lane` | a "Deploy to … lane" button is clicked, **or** a lane tile on the board is clicked | `Game.deploy selectedUnit lane` (pays and orders the unit, if affordable and the game isn't over). The buttons are disabled when `Game.canDeploy` is false |
| `StartAssault` | "Start assault" is clicked (only shown while planning) | `Game.startAssault` |
| `ResumeGame` | "Resume" is clicked (only shown while paused) | `Clock.resume`: running again, with nothing carried over |
| `RestartGame` | "Restart" is clicked (always shown) | `Game.restart`: a fresh game on the same level, seeded from the old game's seed. The clock, selection and readout are kept |
| `ToggleFrameTimeReadout` | the F key is pressed (either case), or the "Show/Hide frame time (F)" button is clicked | `FrameReadout.toggle` |
| `PointAtTile tile` | the mouse moves over the board, or leaves it (`Nothing`) | sets `hoveredTile` |
| `FrameElapsed ms` | every browser animation frame, unless paused | `Clock.advance` decides how many fixed ticks to run (0–5), then `Game.steps n` runs them. The raw delta is also recorded in the readout (if shown) |
| `TabVisibilityChanged v` | the tab is hidden or shown | `Hidden` pauses the clock. `Visible` does nothing: the player resumes with the button |

Board clicks: a click on a lane tile becomes `DeployToLane lane`. A click
anywhere else produces **no message at all**, because the event decoder fails
on purpose. Mouse positions are `offsetX`/`offsetY` from the canvas, in CSS
pixels. The decoder `Main.tileUnderMouse` passes them to
`Render.Picking.tileAt`, which casts a ray from the camera onto the ground.
It returns `Nothing` off the board, or when the ray could only hit the ground
behind the camera. The listeners sit on the wrapper `div.board`. The canvas
fills it exactly, and `offsetX`/`offsetY` are measured from the canvas (the
event target).

Subscriptions: always the tab-visibility event and key presses
(`Main.keyDecoder`: only F produces a message). Animation frames only while
the clock is running, so a paused game does no per-frame work.

No commands (side effects) are ever produced.

## `Game.Game`: the simulation

```elm
type alias Game =
    { level : Level        -- the fixed level this game is played on
    , budget : Int
    , seed : Random.Seed   -- the simulation's own random state
    , phase : Phase
    }

type Phase
    = Planning (List Order)
    | Assault Battle
    | Over Outcome Battle

type Outcome
    = Victory
    | Defeat
```

- `level` is fixed for the whole game. It is stored so tests can run the
  same rules on a modified level, for example one without towers.
- `seed` is the simulation's random state, used for tower damage rolls. It
  is advanced explicitly every time a number is drawn and stored back, so the
  same seed and the same inputs always give the same game. `Main` starts
  with a fixed seed (2026).
- `budget` is how much the player can still spend. Each deploy pays the
  unit's cost up front. Starting budget: 200.
- `Phase` is a two-case union:
  - `Planning orders`: before the attack. `orders` are units paid for and
    assigned to a lane. Nothing moves, and `Game.step` does nothing.
  - `Assault battle`: the attack is running. Units exist **only** here and
    in `Over`, so "units walking during planning" can't be represented.
  - `Over outcome battle`: the game has ended in `Victory` or `Defeat`.
    `battle` is frozen as it was on the last tick so the board can still show
    it. Ticks, deploys and `startAssault` all do nothing here.
    (`Phase` is a TS union with three cases. Only `Over` carries an
    `Outcome`, so "won but still running" can't be represented.)
- `Order` is `{ kind : UnitKind, lane : Lane }`.
- `Battle` is `{ units, waiting, nextUnitId, towers, shots, keepHp }`.
  `keepHp` starts at `level.keepHp` (120) and never goes below 0.
  `waiting` holds orders not yet on the field. Each tick, a waiting order
  enters if its lane is clear: the newest unit on that lane has walked at
  least `spawnSpacing` (0.75 m). That gives at most one new unit per lane per
  tick, and the queue keeps its order. `nextUnitId` numbers units so tests
  can follow one unit over time.
- `towers : List Tower`: `Tower` is `{ tile, cooldown : Int }`. They are
  created from `level.towers` when the assault starts. `cooldown` counts
  down the ticks until the tower can fire again (0 means ready).
- `shots : List Shot`: `Shot` is `{ from, to, ticksLeft }`, a purely visual
  bolt from a tower to the unit it hit. The hit itself is instant. There are
  never more than `maxShots` (32) bolts; when a new one would exceed that,
  the oldest is dropped.
- `Unit` is `{ id, kind, lane, progress : Length, hp : Int }`. `progress` is
  the distance walked along the lane, in meters (an `elm-units` `Length`). It
  only ever grows, and stops at the lane's end next to the keep.
  `Game.unitPosition` turns it into a world point.

Operations, all pure: `deploy`, `startAssault`, `canAfford`, `canDeploy`
(affordable and not over), `restart`, and `steps n`.
`steps n` runs n fixed ticks of 1/60 s. Each tick does this:

1. Move every unit. A unit that reaches the end of its lane hits the keep
   for its `keepDamage` (footman 10, ram 40) and leaves the field.
2. Age the bolts and drop expired ones.
3. Fire the towers, in level order. Each tower counts down its cooldown. A
   ready tower hits the nearest living unit within 2.5 m (ties go to the
   lowest id) for a random 8–12 damage, adds a bolt, and resets its
   cooldown to 40 ticks.
4. Remove units at 0 HP. HP is clamped at 0, never negative.
5. Let waiting units enter.
6. Decide the phase. Keep HP 0 means `Over Victory`. If no units are on the
   field, none are waiting, and the budget can't buy the cheapest unit, it is
   `Over Defeat`. Otherwise the assault goes on.

## `Game.Clock`: the fixed timestep

`Clock.advance ms clock` → `( ticksToRun, newClock )`. Each frame's delta is
clamped to 0–250 ms; NaN and negative values count as 0. At most 5 ticks run
per frame. Time beyond that is dropped, so the leftover is always less than
one tick. A background tab that comes back after 10 seconds therefore runs
5 ticks, not 600. `Clock.accumulate` is the pure arithmetic, exposed so it
can be fuzz-tested.

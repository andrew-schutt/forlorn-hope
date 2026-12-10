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
    }
```

Initial state: a fresh `Game.init`, a running clock with nothing carried
over, `Footman` selected, nothing hovered.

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
| `DeployToLane lane` | a "Deploy to … lane" button is clicked, **or** a lane tile on the board is clicked | `Game.deploy selectedUnit lane` (pays and orders the unit, if affordable) |
| `StartAssault` | "Start assault" is clicked (only shown while planning) | `Game.startAssault` |
| `ResumeGame` | "Resume" is clicked (only shown while paused) | `Clock.resume`: running again, with nothing carried over |
| `PointAtTile tile` | the mouse moves over the board, or leaves it (`Nothing`) | sets `hoveredTile` |
| `FrameElapsed ms` | every browser animation frame, unless paused | `Clock.advance` decides how many fixed ticks to run (0–5), then `Game.steps n` runs them |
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

Subscriptions: always the tab-visibility event. Animation frames only while
the clock is running, so a paused game does no per-frame work.

No commands (side effects) are ever produced.

## `Game.Game`: the simulation

```elm
type alias Game =
    { budget : Int
    , phase : Phase
    }

type Phase
    = Planning (List Order)
    | Assault Battle
```

- `budget` is how much the player can still spend. Each deploy pays the
  unit's cost up front. Starting budget: 200.
- `Phase` is a two-case union:
  - `Planning orders`: before the attack. `orders` are units paid for and
    assigned to a lane. Nothing moves, and `Game.step` does nothing.
  - `Assault battle`: the attack is running. Units exist **only** here, so
    "units walking during planning" can't be represented.
- `Order` is `{ kind : UnitKind, lane : Lane }`.
- `Battle` is `{ units : List Unit, waiting : List Order, nextUnitId : Int }`.
  `waiting` holds orders not yet on the field. Each tick, a waiting order
  enters if its lane is clear: the newest unit on that lane has walked at
  least `spawnSpacing` (0.75 m). That gives at most one new unit per lane per
  tick, and the queue keeps its order. `nextUnitId` numbers units so tests
  can follow one unit over time.
- `Unit` is `{ id, kind, lane, progress : Length, hp : Int }`. `progress` is
  the distance walked along the lane, in meters (an `elm-units` `Length`). It
  only ever grows, and stops at the lane's end next to the keep.
  `Game.unitPosition` turns it into a world point.

Operations, all pure: `deploy`, `startAssault`, `canAfford`, and `steps n`.
`steps n` runs n fixed ticks of 1/60 s. Each tick moves every unit, then lets
waiting units enter.

## `Game.Clock`: the fixed timestep

`Clock.advance ms clock` → `( ticksToRun, newClock )`. Each frame's delta is
clamped to 0–250 ms; NaN and negative values count as 0. At most 5 ticks run
per frame. Time beyond that is dropped, so the leftover is always less than
one tick. A background tab that comes back after 10 seconds therefore runs
5 ticks, not 600. `Clock.accumulate` is the pure arithmetic, exposed so it
can be fuzz-tested.

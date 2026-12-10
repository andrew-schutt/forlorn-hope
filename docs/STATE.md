# Game state, in plain English

This file explains the `Model` (the app's state) and `Msg` (the events that
change it) in `src/Main.elm`, for a reader who knows TypeScript but not Elm.
In Elm, `update` is a pure reducer: `(msg, model) => [newModel, effect]`.

## Step 2 (board)

### `Model`

```elm
type alias Model =
    { hoveredTile : Maybe Tile }
```

- `hoveredTile` is the board tile under the mouse cursor, or `Nothing` when
  the cursor is off the board or outside the canvas. `Maybe Tile` is like
  `Tile | null` in TypeScript.
- `Tile` (from `Game.Board`) is a pair of integers `( column, row )`, like a
  TS tuple `[number, number]`. Column 0 is the attackers' spawn edge (west,
  left on screen); the keep is on the east edge (right on screen).
- Initial state: `{ hoveredTile = Nothing }`.

The level itself (lanes, keep, towers) is not in the `Model`: it is a fixed
constant, `Game.Level.level`, because nothing can change it yet.

### `Msg`

```elm
type Msg
    = PointAtTile (Maybe Tile)
```

A custom type with one case, like a TS discriminated union
`{ kind: "PointAtTile", tile: Tile | null }`.

- `PointAtTile tile` is sent whenever the mouse moves over the canvas (with
  the tile under it, or `Nothing` if the cursor is over empty space), and
  with `Nothing` when the mouse leaves the canvas.
  `update` stores it in `hoveredTile`. The 3D view draws a yellow highlight
  on that tile.
- How the tile is found: the mouse position is read relative to the canvas
  (`offsetX`/`offsetY`, CSS pixels) and passed to `Render.Picking.tileAt`,
  which casts a ray from the camera through that point onto the ground plane.
  That happens in the event decoder in `Main.view`, so `update` only ever sees
  the resulting tile.

No commands (side effects) are produced, and there are no subscriptions yet.

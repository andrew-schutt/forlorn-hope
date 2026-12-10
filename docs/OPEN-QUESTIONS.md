# Open questions

Game-design decisions that were deferred or filled with a placeholder. Each
entry says what was chosen for now and why.

## Board and level

- **Board size: 15 × 9 tiles, one meter each.** Odd sizes put the camera's
  aim point on a tile center, which makes picking easy to test. No other
  reason.
- **One fixed level** (`Game.Level.level`) with two lanes, North and South.
  They start on the west edge (red spawn tiles) and end next to a keep that
  covers a 1 × 3 rectangle of tiles on the east edge. Six towers stand between and beside
  the lanes. The layout was chosen by eye. Open: more levels, level loading,
  more lanes, lanes that merge or branch.
- **Lanes never share tiles.** This keeps "click a lane tile to deploy there"
  unambiguous. Merging lanes would need another way to choose a lane.
- **Fixed canvas size, 960 × 600 CSS pixels**, and a fixed camera. Resizing
  with the window and moving the camera are open.
- **Level validity is checked by tests, not by types.** Lanes are made of
  straight legs, so diagonals can't be written, and the keep is a
  rectangle. Tests on the one fixed level check the rest: it stays on the
  board, lanes are contiguous and don't overlap, and towers are off the
  lanes. If levels ever become loadable, they need a validating constructor.
- **High-DPI screens render at 1× resolution** (slightly blurry). Getting
  `devicePixelRatio` would need a flag passed from JS, and supersampling
  costs fill rate. Deferred until the slice works.

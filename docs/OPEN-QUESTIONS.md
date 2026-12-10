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

## Player and units

- **Budget: 200, paid when a unit is ordered.** There is no refund, income,
  or way to cancel an order.
- **Two unit types**, with numbers picked by feel:
  | Unit | Cost | HP | Speed |
  | --- | --- | --- | --- |
  | Footman | 10 | 30 | 1.6 m/s |
  | Ram | 30 | 120 | 0.8 m/s |
- **Deploying is allowed both before and during the assault.** Orders queue
  up and enter their lane one by one, 0.75 m apart.
- **Units on a lane don't collide.** Faster footmen walk through a slower ram.
- **Units stop at the end of their lane**, next to the keep, until keep
  damage exists (Step 5).
- **Simulation runs at 60 ticks per second** (fixed timestep), capped at 5
  ticks per frame.
- **Pause:** hiding the tab pauses the game, and the player must click
  "Resume". There is no manual pause button yet.

## Towers

- **One tower type.** Range 2.5 m, 0.75 s between shots, 6–10 damage per
  hit (random, from the game's seed), instant hits. Bolts are visual only.
- **Targeting: nearest unit in range.** Ties go to the lowest unit id.
  "First along the path", "lowest HP" and similar rules are open.
- **The seed is fixed at 2026**, so every game rolls the same way when
  played the same way. A random seed per game would need a seed from JS
  (flags) or a `Random.generate` command in `Main`.
- **Towers can't be destroyed** and have no HP.

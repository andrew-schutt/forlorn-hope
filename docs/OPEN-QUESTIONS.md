# Open questions

Game-design decisions that were deferred or filled with a placeholder. Each
entry says what was chosen for now and why.

## Board and level

- **Board size is set per level; today's level is 15 × 9 tiles**, one
  meter each. Odd sizes put the camera's aim point on a tile center, which
  makes picking easy to test. No other reason. There is no upper limit on
  board size yet; a very large board would be slow to build and too small
  on screen to play.
- **One fixed level** (`Game.Level.level`) with two lanes, North and South.
  They start on the west edge (red spawn tiles) and end next to a keep that
  covers a 1 × 3 rectangle of tiles on the east edge. Six towers stand between and beside
  the lanes. The layout was chosen by eye. Open: more levels, level loading,
  more lanes, lanes that merge or branch.
- **Lanes never share tiles.** This keeps "click a lane tile to deploy there"
  unambiguous. Merging lanes would need another way to choose a lane.
- **Fixed canvas size, 960 × 600 CSS pixels**, and a camera the player
  can't move. The camera frames the level's board: it aims at the middle
  and pulls back in proportion to the board (the 15 × 9 view, scaled by
  whichever side needs more room). Resizing with the window and moving the
  camera are open.
- **Level rules are a placeholder set.** `Level.fromDefinition` enforces
  them (see STATE.md). Lanes must start on the west edge, have at least
  one leg, end next to the keep, and may not share tiles. The keep may
  stand anywhere on the board (decided after the Phase 1 review: the
  roadmap leaves placement open, so the rule wasn't added). Open: spawns
  on other edges, lanes that merge, towers that share a tile with
  something, a maximum board size.
- **High-DPI screens render at 1× resolution** (slightly blurry). Getting
  `devicePixelRatio` would need a flag passed from JS, and supersampling
  costs fill rate. Deferred until the slice works.

## Campaign

- **Progress is lost on reload.** The owner chose this for Phase 2; saving
  it would need `localStorage` and so a port (hard rule 5).
- **No score or stars.** A level is won or not.
- **Levels are beaten in order.** Won levels can be replayed. There is no
  way to skip a level or reset progress (other than reloading).
- **Leaving a level ("Back to levels") has no confirmation**, like
  Restart. Nothing is saved, so nothing is lost but the game in progress.

## Player and units

- **Budget: 200 (set per level), paid when a unit is ordered.** There is no refund, income,
  or way to cancel an order.
- **Two unit types**, with numbers picked by feel:
  | Unit | Cost | HP | Speed | Keep damage |
  | --- | --- | --- | --- | --- |
  | Footman | 10 | 30 | 1.6 m/s | 10 |
  | Ram | 30 | 120 | 0.8 m/s | 40 |
- **Deploying is allowed both before and during the assault.** Orders queue
  up and enter their lane one by one, 0.75 m apart.
- **Units on a lane don't collide.** Faster footmen walk through a slower ram.
- **A unit that reaches the keep hits it once and is gone.** It doesn't
  stay to keep attacking.
- **Simulation runs at 60 ticks per second** (fixed timestep), capped at 5
  ticks per frame.
- **Pause:** hiding the tab during the assault pauses it, and the player
  must click "Resume". While planning or after the end, hiding the tab
  does nothing. Restart clears a pause. There is no manual pause button yet.

## Towers

- **One tower kind, the archer tower** (`Game.Tower`). Range 2.5 m, 0.67 s
  between shots, 8–12 damage per hit (random, from the game's seed),
  instant hits. Bolts are visual only. Each tower site in a level names
  its kind, so new kinds slot in (roadmap Phase 5).
- **Targeting: nearest unit in range.** Ties go to the lowest unit id.
  "First along the path", "lowest HP" and similar rules are open.
- **The seed is fixed at 2026**, so every game rolls the same way when
  played the same way. A random seed per game would need a seed from JS
  (flags) or a `Random.generate` command in `Main`.
- **Towers can't be destroyed** and have no HP.

## Winning and losing

- **Win: keep HP reaches 0** (keep HP 120). "Enough units reach the keep" is
  the same idea expressed through keep damage.
- **Lose: nothing left to fight with.** That means, during the assault, no
  units on the field, none waiting, and too little budget for the cheapest
  unit. With budget left the game waits for you; there is no time limit, and
  "give up" is the restart button.
- **Balance was tuned with a simulation** over a few fixed armies, now kept
  as `tools/balance/run.sh`. With towers at 8–12 damage every 0.67 s, 6 rams
  plus 2 footmen on one lane wins on either lane (49–50 of 50 seeds).
  Footmen-only and split armies lose on every seed. 3 rams plus 11 footmen
  is a coin flip on the North lane (22 of 50) and almost never wins on the
  South lane (1 of 50). Weaker towers let every army win, and stronger towers
  made every army lose. Real balance is open.

## HUD and controls

- **Restart is always available**, with no confirmation. It keeps the
  selected unit and the frame-time readout, clears any pause, and gives the
  new game the old game's current seed, so each replay rolls differently.
- **Frame-time readout:** F key or button. It shows the average, fps and
  worst of the last 60 frames.
- **Performance check (not part of normal play).** A temporary build with a
  huge budget and tight spawn spacing put 200 units on the field. Headless
  Chrome on an Apple M4 GPU (Metal) held 60 fps (16.7 ms average, 18 ms
  worst). Software rendering (SwiftShader) managed 47 fps. Normal play can't
  reach 200 units (the budget buys at most 20). Since Phase 1 each level
  sets its own budget, so the game caps the field at 200 units
  (`Game.maxUnitsOnField`); further orders wait. `tools/browser/stress.sh`
  applies the stress settings temporarily and restores `src/` afterwards.
  A built-in dev-only mode is open.
- **No manual pause button**, no menus, no settings, no sound.

## Engineering items deferred from the final review

- **The keep and the towers are about 20 separate draw calls.** elm-3d-scene
  reuses one shared mesh per primitive, so it's cheap. The worst case is
  about 80 draw calls, and the 200-unit stress test held 60 fps. Merging
  them into one mesh per material is easy if it's ever needed.
- **No render interpolation.** The simulation runs at a fixed 60 Hz and the
  view shows the latest tick, so motion can judder on 120 Hz displays.
- **Lane paths are recomputed on demand** (well over a thousand times per
  tick with 200 units and six towers, because every tower measures its
  distance to every unit). Measured on 2026-12-10: 200 units on the field
  with all six towers checking targets every tick held 60 fps (16.7 ms
  average, 18 ms worst) on an Apple M4 GPU. Precomputing them means lanes
  become a computed type that units and orders carry, a sizable refactor,
  so it waits until a measurement says it's needed. Re-measure when Phases
  4–5 add per-tick work.
- **Lanes are identified by their whole record** (`{ name, start, legs }`).
  `DeployToLane`, orders and units each carry a copy, and `Game.deploy`
  checks it with `List.member`. Lane names are now unique (the level
  rules), so a name would be a safe key. Revisit together with
  precomputing lane paths, which needs the same change.
- **Some list building is quadratic** (appending one item at a time in
  `deploy`, `spawnWaiting`, `fireTowers`, and the duplicate check in level
  validation). Harmless at today's sizes; the field is capped at 200 units.
- **The subscription wiring itself is not tested.** elm-program-test can
  only simulate port subscriptions, not `Browser.Events`. The *decision*
  (`Main.wantsAnimationFrames`) and every message handler are tested. The
  single line that connects them to `Browser.Events` is checked by playing.

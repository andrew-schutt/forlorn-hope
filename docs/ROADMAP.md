# Roadmap

What to build after the first vertical slice, in phases. Each phase ends
with something new to play and an independent review (the seed's review
prompt, unchanged). The hard rules in `CLAUDE.md` apply to every step: write
the test first, keep `npm run check` green, commit after each green step,
and never weaken a check.

This is a plan, not a contract. When a phase starts, its design questions
(listed at the end of each phase) get answered or given placeholders in
`OPEN-QUESTIONS.md`, and anything surprising goes in `DECISIONS.md`.

## The order, and why

| Phase | What you can play at the end | Review |
| --- | --- | --- |
| 1. Foundations | The same game, but levels, towers and units are data the code reads, not values it hard-codes | yes |
| 2. Levels | A short campaign of 3–4 levels with a level-select screen, using today's units and tower | yes |
| 3. Siege mechanics | Towers that can be damaged and destroyed, and gates that block a lane | yes |
| 4. New attackers | 3–4 new units, each with a level that teaches it | yes |
| 5. New defenders | 3–4 new tower and trap types, each with a level that teaches it | yes |
| 6. Ideas menu | Pick from the list; each item is small and stands alone | per item |

Levels come before new units because new pieces need places to matter. A
ram is only interesting on a level where a footman rush fails. Phase 3 sits
between levels and units because most of the interesting new attackers
(sappers, catapults) need towers that can be hurt. Doing that once, as its
own phase, is cheaper than bolting it onto the first unit that needs it.

Phases 4 and 5 can swap or interleave: each new piece is a self-contained
step (stats, behavior, mesh, HUD button, teaching level, tests).

---

## Phase 1: Foundations

Pay off the deferred items in `OPEN-QUESTIONS.md` that would otherwise make
every later phase harder. No new gameplay.

1. **Make `Phase` opaque, with a test-fixture API.** Today tests (and in
   principle any module) can build impossible states like `Over Victory`
   with keep HP left. Add a small `Game.Fixture` (or similar) that builds
   the exact situations tests need, then stop exporting the constructors.
   Do this before the state grows, as the final review suggested.
2. **The renderer draws `game.level`, not the fixed `Level.level`.** Build
   the board meshes when a level starts and keep them in the model, so
   meshes are still built once and never in `view`.
3. **A validating level constructor.** `Level.fromDefinition : Definition ->
   Result (List LevelError) Level`. The checks that today are tests on the
   one fixed level (on the board, lanes contiguous and not overlapping,
   towers off lanes, keep reachable) move into the constructor and get
   fuzz-tested: any definition it accepts is valid.
4. **Board size comes from the level,** not a global 15 × 9. The camera
   frames whatever board it is given. Picking tests run on two board sizes.
5. **Towers become kinds, like units.** `TowerKind` with a `stats`
   function (range, cooldown, damage range), even though there is still
   only one kind (`Archer`). Each level's tower site names its kind.
6. **Precompute lane paths** when a level is built. *Deferred on
   2026-12-10:* measured first, and 200 units with all six towers
   targeting still held 60 fps, so the refactor waits for a measurement
   that needs it (see OPEN-QUESTIONS). Re-measure in Phases 4–5.
7. **Balance tool takes a level and an army as input,** so each new level
   can be checked the same way. *Done, and today's level got its par-army
   test early (Phase 2, item 5).*

Tests that guard it: the existing suite stays green with expected behavior
unchanged; new fuzz test for the level constructor; picking on a second
board size.

## Phase 2: Levels

1. **A list of levels and a level-select screen.** Plain HTML buttons, one
   per level, with locked levels shown but disabled. `Msg` names like
   `ChooseLevel` and `ReturnToLevelSelect`.
2. **Per-level settings:** starting budget, keep HP, which units are
   available, board size, tower placement.
3. **Campaign progress:** winning a level unlocks the next. Progress lives
   in the model only for now (lost on reload; see design questions).
4. **Three or four hand-made levels** using only footmen, rams and archer
   towers. Variety comes from layout:
   - *The Approach* — one lane, few towers. Teaches deploying.
   - *Two Roads* — today's level. Teaches choosing a lane.
   - *The Long Way* — a long winding safe lane and a short deadly one.
     Teaches that the short route isn't always best.
   - *Kill Zone* — towers clustered at a chokepoint where lanes run close.
     Teaches sending rams to soak fire. *Built as "footmen can't survive
     the gauntlet, rams split across both lanes can"; see DECISIONS for
     why.*
5. **Every level ships with a "par army" test.** Each level carries a known
   army that must win on most seeds and a naive army that must lose. That
   turns "this level is solvable but not trivial" from a hope into a test,
   and catches balance regressions when later phases change numbers.

Design questions: Should progress survive a reload? (That needs
`localStorage`, which in Elm means a port, so it needs your sign-off under
hard rule 5.) Do levels have a score or stars (budget left, units lost)?
Does every level need to be beaten in order? *Answered on 2026-12-10: no
saving (no port), no score, and strict order. See DECISIONS.*

## Phase 3: Siege mechanics

The step that makes it a *siege* rather than a march past towers.

1. **Towers have HP and can be destroyed.** A destroyed tower stops
   firing and is drawn as rubble. Nothing in today's game damages towers
   yet, so this ships together with:
2. **Gates.** A level can put a gate on a lane tile. Units stop at a gate
   and attack it; nobody passes until it falls. Rams deal heavy damage to
   gates. This finally gives the ram a job that footmen can't do.
3. **Units that stop.** Today units only walk. Units that halt (at a gate,
   later to attack a tower) need a state (`Walking | Attacking target`)
   rather than a flag. `progress` still never decreases.
4. **A level that needs a ram:** a gated lane under light fire. *Built as
   "The Gatehouse", level 5.*

New invariants to fuzz: tower and gate HP never go negative; a destroyed
tower never fires; no unit's progress passes an intact gate.

Design question: does a unit that reaches the keep still vanish, or stay
and keep attacking? (Today it hits once and disappears.)

## Phase 4: New attackers

Each unit is one step: stats, behavior, a distinct low-poly mesh, a HUD
button, a teaching level, and tests written first. Numbers below are
starting guesses for the balance tool, not commitments.

| Unit | Role | Starting numbers | Behavior |
| --- | --- | --- | --- |
| **Scout** | Cheap decoy | cost 5, HP 15, 2.4 m/s, keep 3 | Fast and fragile. Towers fire at the nearest unit, so scouts sent first draw fire away from what follows |
| **Shieldbearer** | Protector | cost 20, HP 70, 1.2 m/s, keep 10 | Towers in range must target a shieldbearer if one is in range ("taunt"). Simple rule, real choices |
| **Sapper** | Tower killer | cost 25, HP 40, 1.4 m/s, keep 5 | Stops beside the first tower within 1 tile of its lane and damages it until it's destroyed, then walks on. Needs Phase 3 |
| **Catapult** | Ranged siege | cost 45, HP 80, 0.6 m/s, keep 20 | Fires at the nearest tower within 3.5 m while walking. Slow, expensive, outranges archers. Needs Phase 3 |
| **War priest** | Support | cost 30, HP 50, 1.2 m/s, keep 5 | Heals units within 1 m a few HP per second, never above their max |

Suggested order: scout (no new mechanics), shieldbearer (changes
targeting), sapper and catapult (use Phase 3), priest (new invariant: HP
never exceeds max).

The HUD unit picker will need to grow: probably a row of buttons showing
cost and a one-line description, filtered to the units the level allows.

## Phase 5: New defenders

Same shape as Phase 4: one kind per step.

| Defender | Role | Starting numbers | Behavior |
| --- | --- | --- | --- |
| **Archer tower** | Today's tower | range 2.5, every 0.67 s, 8–12 | Unchanged |
| **Ballista** | Anti-ram | range 3.5, every 2 s, 35–45 | Targets the unit with the most HP in range. Punishes ram-heavy armies |
| **Oil cauldron** | Anti-swarm | range 1.5, every 2.5 s, 15 to all | Hits every unit on the lane tile next to it. Punishes footman blobs |
| **Tar pit** | Lane trap | on a lane tile | Units on it move at half speed. No damage. First defender that sits *on* a lane |
| **Signal tower** | Support | range 2 | Doesn't attack. Towers within range fire 25% faster. Makes it a priority target for sappers and catapults |

Each tower kind gets its own targeting rule as data (nearest, most HP,
area), so targeting policies are tested in isolation.

New invariants: slowing never makes a unit walk backwards or stop
forever; area damage is still capped by the shot/effect cap.

## Phase 6: Ideas menu

Independent, smallish items. Pick in any order; each is a few steps.

**Playing feel**

- **Pause button and 2× speed.** Both are tiny changes to `Game.Clock`
  and easy to test. The fast-forward helps a lot once levels get longer.
- **Waves.** A level can be several assaults, with a planning break and
  extra budget between them, and the defender adding towers between waves.
  This is where "the computer holds the towers" becomes an opponent.
- **Commander abilities.** One-use or cooldown powers: smoke (towers in an
  area can't fire for 3 s), rally (units speed up briefly), or a volley
  that damages one tower. Spent from the same budget.
- **Scouting and fog.** Tower types are hidden until a unit gets close.
  Fits the name: the forlorn hope is the party that goes first and
  probably dies. A scout's job becomes finding out what's there.

**Levels**

- **Branching and merging lanes.** Today lanes never share tiles so a
  click picks one lane. Merging lanes need a different way to choose a
  route (click the spawn tile, or pick a route by button).
- **A level editor,** built on the Phase 1 validating constructor, with
  levels shared as a URL fragment (no port needed).

**Engineering**

- **Replays.** The simulation is deterministic, so a game is just a seed
  plus a list of timed orders. Recording them gives replays almost for
  free, makes bug reports reproducible, and later gives Rastro a clean
  event stream.
- **A random seed per game** via flags from `main.js`.
- **Window-sized canvas and high-DPI rendering.**
- **Camera pan and zoom,** with picking tests updated to match.
- **Render interpolation** for smooth motion on 120 Hz displays.
- **Sound.** Needs a port (Elm can't play audio), so it needs your
  approval first.
- **Juice:** units that fall over instead of vanishing, a keep that
  shakes when hit, floating damage numbers. All within the effect cap.

**Later, when you ask:** Rastro (as the seed describes).

---

## Things every phase must keep doing

- Re-run `tools/browser/stress.sh` whenever a new mesh or effect type is
  added, and record the result. More tower and unit types mean more draw
  calls; 200 units at 60 fps is still the budget.
- Keep `docs/STATE.md` in step with `Model`, `Msg` and `Game`.
- Break the code on purpose for each new rule's key test, to show it fails
  for the right reason.
- Update the par-army tests when numbers change, and say in the commit
  message why the expected result changed.

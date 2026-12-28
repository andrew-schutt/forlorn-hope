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

| Phase | What you can play at the end | Review | Status |
| --- | --- | --- | --- |
| 1. Foundations | The same game, but levels, towers and units are data the code reads, not values it hard-codes | yes | **Done** (merged `40bef39`; review `reviews/2026-12-10-phase1-foundations.md`) |
| 2. Levels | A short campaign of 3–4 levels with a level-select screen, using today's units and tower | yes | **Done** (merged `6278998`; review `reviews/2026-12-10-phase2-levels.md`) |
| 3. Siege mechanics | Towers that can be damaged and destroyed, and gates that block a lane | yes | **Done** (merged `70d628e`, pushed; review `reviews/2026-12-10-phase3-siege.md`) |
| 4. New attackers | 3–4 new units, each with a level that teaches it | yes | **Done** (merged `c79087d`, pushed; review `reviews/2026-12-10-phase4-attackers.md`) |
| 5. New defenders | 3–4 new tower and trap types, each with a level that teaches it | yes | **Done** (merged, pushed; review `reviews/2026-12-11-phase5-defenders.md`) |
| 6. Ideas menu | Pick from the list; each item is small and stands alone | per item | **First round done** (pause and 2×, tower descriptions, war priest, waves; review `reviews/2026-12-11-phase6-ideas.md`). The rest of the menu is open |
| 7. Safety net | The same game, with every level fuzzed, the checks run in CI, and a player review beside the code review | yes | **Done** (merged through PR #1; reviews `reviews/2026-12-12-phase7-safety-net.md` and the player review) |
| 8. See the battle | The board fills the window, sharp on high-DPI screens, with tower ranges, health bars and units you can tell apart | yes | **Done** (merged through PR #2; reviews `reviews/2026-12-13-phase8-see-the-battle.md` and `-player.md`) |
| 9. Ship it | Progress that survives a reload, a better level select screen, and the game hosted online | yes | **Done** (merged through PR #4; reviews `reviews/2026-12-13-phase9-ship-it.md` and `-player.md`) |
| 10. Decisions in the assault | Commander abilities, and briefings that describe the threat instead of the answer | yes | **Done** (merged through PR #5; reviews `reviews/2026-12-15-phase10-decisions-in-the-assault.md` and `-player.md`) |
| 11. Campaign depth | New layouts, levels that mix mechanics, an optional goal per level, and a ram that isn't the best at everything | yes | **Done** (four new levels, a reserve that answers the road you used, best results instead of goals, the ram as a gate breaker); reviews `reviews/2026-12-25-phase11-campaign-depth.md` and `-player.md`; merged through PR #9 |
| 12. The attacker's campaign | Renown earned by how well you win, an armory of upgrades between levels, and levels with several ways in where you choose who enters where | yes | **Part one done** (renown, the armory; merged through PR #20); parts two to four planned |
| 13. Juice | Units that fall, distinct shots, a heal effect, a keep that shakes; maybe sound | yes | Planned (from the audit) |

Phases 7–11 and 13 come from the audit of 2026-12-12
(`audits/2026-12-12-state-of-the-game.md`), which found the engineering
in good shape and the game still a tutorial. The order puts cheap
protection first (7), then what every player sees in the first second
(8), then what makes it an online game (9), then depth (10–11), then
polish (13). Phase 12 comes from the owner's own playthrough of the
whole campaign (2026-12-16, `PLAYTESTS.md`): it turns the campaign
into a war you build up over many levels.

Every review's findings were addressed in the commit that added the review
file; what was deliberately left for later is in `OPEN-QUESTIONS.md`.

Levels come before new units because new pieces need places to matter. A
ram is only interesting on a level where a footman rush fails. Phase 3 sits
between levels and units because most of the interesting new attackers
(sappers, catapults) need towers that can be hurt. Doing that once, as its
own phase, is cheaper than bolting it onto the first unit that needs it.

Phases 4 and 5 can swap or interleave: each new piece is a self-contained
step (stats, behavior, mesh, HUD button, teaching level, tests).

---

## Phase 1: Foundations

*Done 2026-12-10. Item 6 was deferred after measuring (see below).*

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

*Done 2026-12-10: five items built, plus "Back to levels", "Next level"
and a stalled-assault message from the review. The campaign is now five
levels (Phase 3 added The Gatehouse).*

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

*Done 2026-12-10, merged and pushed.*

The step that makes it a *siege* rather than a march past towers.

1. **Towers have HP and can be destroyed.** A destroyed tower stops
   firing and is drawn as rubble. Nothing in today's game damages towers
   yet, so this ships together with: *Done: `TowerCondition = Standing
   { hp, cooldown } | Destroyed`, archer tower 100 HP. As the owner chose,
   nothing damages towers yet; tests use the fixture `Game.setTowerHp`.
   (Phase 4's sappers and catapults now do, through `damageTowers`.)*
2. **Gates.** A level can put a gate on a lane tile. Units stop at a gate
   and attack it; nobody passes until it falls. Rams deal heavy damage to
   gates. This finally gives the ram a job that footmen can't do. *Done:
   footman 2 and ram 30 gate damage a second; gates must stand two or more
   tiles from their lane's spawn.*
3. **Units that stop.** Today units only walk. Units that halt (at a gate,
   later to attack a tower) need a state (`Walking | Attacking target`)
   rather than a flag. `progress` still never decreases. *Done:
   `UnitAction = Walking | Attacking { gate, cooldown }`.*
4. **A level that needs a ram:** a gated lane under light fire. *Built as
   "The Gatehouse", level 5 (retuned after the review so footmen really
   can't break the gate).*

New invariants to fuzz: tower and gate HP never go negative; a destroyed
tower never fires; no unit's progress passes an intact gate. *All fuzzed,
in `tests/Game/TowerHpTest.elm` and `tests/Game/GateTest.elm`, plus
"progress never decreases" on a gated level.*

Design question: does a unit that reaches the keep still vanish, or stay
and keep attacking? (Today it hits once and disappears.) *Answered on
2026-12-10: it still hits once and vanishes. See DECISIONS.*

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

*Done 2026-12-10, reviewed (fixes in `5c9dfd8`), merged and pushed. The owner chose scout, shieldbearer,
sapper, catapult, in that order; the priest waits (DECISIONS, Phase 4).
Scout: done, with level 6, Drawing Fire. Scouts work sent after the
footmen, not first. Shieldbearer: done, with level 7, Shield Wall, which
shows the taunt at a gate but doesn't force it (rams alone also win).
Sapper: done, with level 8, Sappers' Road (60 HP, not 40; see
DECISIONS). Catapult: done, with level 9, Out of Reach.*

The HUD unit picker will need to grow: probably a row of buttons showing
cost and a one-line description, filtered to the units the level allows.
*Done: each button shows the cost, and the HUD shows the selected unit's
one-line description. With five units the row wraps (OPEN-QUESTIONS).*

The war priest was deferred by the owner; it can come back in a later
phase, with its "HP never exceeds max" invariant.

### Before starting Phase 4

*Done; kept as the record of what Phase 4 started from. Every item here
was handled: see DECISIONS, "Phase 4: new attackers". Kill Zone's "soak"
idea became Drawing Fire (scouts drawing fire) and Shield Wall (the
taunt) rather than a change to Kill Zone, which the owner chose to leave
as it is.*

What exists now that each new unit plugs into (read the code to confirm;
`docs/STATE.md` describes it):

- **A unit kind** is a case of `UnitKind` in `src/Game/Unit.elm`, with a
  `stats` record: name, cost, max HP, speed, keep damage, **gate damage**
  and **ticks between gate hits**. A test requires every kind to do at
  least 1 gate damage, or it would stand at a gate forever.
- **Units already stop and attack**: `UnitAction = Walking | Attacking
  { gate, cooldown }`. The sapper ("stops beside a tower") needs a second
  kind of target, so this type grows; the gate rules
  (`Game.moveUnits`, `Game.attackGates`) are the pattern to follow.
- **Towers have HP but nothing damages them yet.** Real tower damage (sapper,
  catapult) must be its own function in `Game`. **Don't reuse the test
  fixture `Game.setTowerHp`**: it can bring a destroyed tower back, which
  the real rules must never do. Then add the roadmap's invariant: a
  destroyed tower stays destroyed. The archer tower's 100 HP is a
  placeholder waiting for its first attacker.
- **Targeting** is `Game.nearestTarget` (nearest unit in range, ties to
  the lowest id). The shieldbearer's taunt changes it; Phase 5 plans to
  make targeting a per-tower-kind rule, so keep the change small and
  tested in isolation. *(Done in Phase 5: `Game.chooseTargets`, a rule
  per tower kind.)*
- **Levels** list the units they offer (`Level.units`), and the campaign is
  `Level.all` (five levels today). A new level needs: an entry in
  `Level.all`, an entry in the par-army list in
  `tests/Game/ParArmyTest.elm` (a test fails if a level is missing), an
  entry in `tools/balance/BalanceReport.elm`, and, if the level's point
  is a mechanic, a test that the mechanic happens (see The Gatehouse's
  "the gate still stands" test). Prototype layouts against the balance
  tool before writing them in.
- **Kill Zone** was meant to teach "rams soak fire"; with only footmen and
  rams that couldn't be built (see DECISIONS). The scout or the
  shieldbearer may make a true "soak" level possible.
- **Each new mesh**: rerun `tools/browser/stress.sh` and record the result.
  Re-measure whether lane paths need precomputing once new units add
  per-tick work (OPEN-QUESTIONS, engineering items).
- **Phase 3 review notes left for later** are in `OPEN-QUESTIONS.md`
  ("Notes for later, from the Phase 3 review"): gate labels in the HUD,
  units bunched on one spot at a gate, and `Game.towers` being empty
  while planning.

Design questions to put to the owner at the start of Phase 4:

- Which 3–4 of the five units, and in what order? (The suggested order is
  above.)
- Does a sapper also attack gates, or only towers? Can a catapult hit
  gates?
- Do new units appear on the existing five levels, or only on new levels
  from here on? (Each level lists its units, so either works.)
- Does each new unit get a new teaching level appended to the campaign,
  making it about nine levels long?

## Phase 5: New defenders

*Done 2026-12-11, reviewed (fixes in `6053e5d`), merged and pushed. The
owner chose all four, in
the roadmap's order, with the signal tower renamed **lookout tower**
(DECISIONS, Phase 5). Step 0 (abilities and targeting as data, towers
while planning): done. Ballista: done, with level 10, Heavy Bolts; each
bolt takes half the target's max HP instead of the numbers below, which
made it anti-footman. Oil cauldron: done, with level 11, Boiling Oil
(a gate under four cauldrons; a pour hits everyone within 1.5 m). Tar
pit: done, with level 12, Tar Road (tar under archers; take the towers
down first). Lookout tower: done, with level 13, The Lookout (towers
within 2 m fire 25% faster; sappers knock it down first). All four
defenders are in.*

*After Phase 5, two owner requests, merged and pushed (not independently
reviewed): **unit limits**, so a level can cap how many of a kind the
player uses (ram spam won every level that offered rams; six levels now
cap rams; DECISIONS, "Ram spam and unit limits"), and **test runs of
every level** in parallel with JSON results (`tools/browser/levels.mjs`,
the dev-only `?level=` link; DECISIONS, "Test runs of every level").*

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

### Before starting Phase 5

*Done. Where each item went: the owner's answers are in DECISIONS
(Phase 5): all four defenders, new levels only, the taunt overrides the
single-target towers, sappers and catapults keep aiming by position
(catapults don't prefer targets ahead), and the tar pit is an
indestructible lane feature (`tarPits` on the level). Targeting became a
rule per tower kind; area damage adds one bolt per pour; movement halves
on tar; tower kinds became `Shoots` or `Spots` roles. The Phase 4
review's items: unit abilities are one `Ability` type, and `Game.towers`
returns the level's towers while planning (step 0). The distinct
catapult shot was not built; it stays in OPEN-QUESTIONS and in the
Phase 6 menu.*

What exists now that each new defender plugs into (read the code to
confirm; `docs/STATE.md` describes it):

- **A tower kind** is a case of `TowerKind` in `src/Game/Tower.elm`
  (only `Archer` today), with a `stats` record: name, range, ticks between
  shots, damage range and max HP. Each tower site in a level names its
  kind. `Render.Structures.tower` draws each kind; a new kind needs a
  mesh there, and `tools/browser/stress.sh` rerun afterwards.
- **Targeting** is `Game.chooseTarget` (nearest unit in range, ties to the
  lowest id, and the shieldbearer's taunt on top). The ballista's "most
  HP" and the cauldron's "everyone on the next lane tile" make this a rule
  per tower kind. Decide how the taunt combines with each rule.
- **Damage to units** happens only in `Game.fireTowers`, one target per
  shot, each shot adding a bolt to `shots` (capped at `maxShots`, 32).
  Area damage needs a rule for how many bolts or effects it adds while
  staying under the cap.
- **Movement** is `Game.moveUnits`/`walk`, at each kind's fixed speed. A
  tar pit changes speed by where a unit stands; the "progress never
  decreases" fuzz tests already exist and must keep passing.
- **Level rules** (`Level.fromDefinition`) forbid towers on lane tiles
  (`TowerOnLane`). The tar pit sits *on* a lane, so it is either a new
  kind of site (like gates) or the rule changes; either way it needs a
  level rule and tests.
- **Sappers and catapults** pick towers by position only (the first one
  beside the lane, the nearest in range), not by kind. "Makes the signal
  tower a priority target" would mean changing that.
- **Levels and checks** work as in Phase 4: an entry in `Level.all`, the
  par-army list, the balance report and `campaign.js`, plus a test that
  the level's mechanic happens. Prototype layouts first, and compare with
  the new rule switched off in a trial build: Phase 4 found layouts that
  won just as well without the mechanic they meant to teach.

Design questions to put to the owner at the start of Phase 5:

- Which of the four new defenders (ballista, oil cauldron, tar pit,
  signal tower), and in what order? The roadmap aims for 3–4.
- Do new defenders appear on the existing nine levels, or only on new
  levels? Does each get its own teaching level?
- Does the shieldbearer's taunt override every tower's targeting rule
  (ballista, cauldron), or only the archer's?
- Should sappers and catapults prefer some tower kinds (the signal
  tower), and should catapults prefer targets ahead of them?
- Is the tar pit a new kind of level feature on the lane (like a gate),
  and can it be destroyed?

Carried from the Phase 4 review (`reviews/2026-12-10-phase4-attackers.md`):

- **Describe unit abilities one way.** The catapult's ranged attack is
  data on its stats (`ranged : Maybe Ranged`), but sapping and the taunt
  are checks on the unit's kind in `Game.nextStop` and
  `Game.chooseTarget`, and every unit carries a `reload` only catapults
  use. Pick one shape (for example an `abilities` record, or a custom
  type) before Phase 5 adds per-kind tower rules and the priest arrives.
- **Make `Game.towers` return the level's towers, standing at full HP,
  while planning** (as `Game.gates` already does), so the renderer can
  draw `Game.towers` directly instead of joining tower sites to game
  towers twice (`isRubble`, `towerHealth`).
- **Targeting rules:** tower targeting becomes per tower kind in Phase 5.
  Decide at the same time whether a catapult should prefer targets ahead
  of it (OPEN-QUESTIONS, Towers).
- Optional: a distinct catapult shot (OPEN-QUESTIONS, Towers).

## Phase 6: Ideas menu

*Status (2026-12-11): the owner picked four items, all built on branch
`phase6-ideas`: pause and 2× speed, tower descriptions in the HUD (list
and hover), the war priest with its level (The Gauntlet), and waves with
one two-wave level (Reinforcements). Reviewed
(`reviews/2026-12-11-phase6-ideas.md`) and the findings addressed;
merged and pushed. DECISIONS
("Phase 6: ideas menu") has the owner's answers and what was found. The
rest of the menu below is still open.*

*After the audit (2026-12-12), some menu items moved into the planned
phases below: the window-sized canvas and high-DPI rendering (Phase 8),
commander abilities (Phase 10), a random seed per game (Phase 11), and
juice and sound (Phase 13). They stay listed here so the menu reads as
it was. Still only on this menu: scouting and fog, branching and merging
lanes, the level editor, replays, camera pan and zoom, and render
interpolation.*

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

**Carried over from earlier phases**

- **The war priest** (the Phase 4 table above): deferred by the owner in
  Phase 4. Heals units near it; new invariant: healing never takes a
  unit above its max HP.
- **Tower descriptions in the HUD** (Phase 5 review): units have a
  one-line description, tower kinds and tar don't, and nothing on screen
  shows which towers a lookout is speeding up.
- **A distinct catapult shot** (OPEN-QUESTIONS, Towers): shells and
  ballista bolts are drawn like arrows.

**Later, when you ask:** Rastro (as the seed describes).

### Before starting Phase 6

Phase 6 is a menu, so it starts with the owner choosing. What each item
plugs into today (read the code to confirm; `docs/STATE.md` describes
it):

- **Pause and 2× speed.** `Game.Clock` is `Running carriedMs | Paused`;
  the game already pauses when the tab is hidden (`TabVisibilityChanged`,
  then `ResumeGame`), so a pause button is a new `Msg` on the same path.
  `Clock.advance` runs at most `maxTicksPerFrame` (5) ticks a frame; 2×
  speed means more ticks per frame (or a second cap), and the clamp and
  cap fuzz tests in `ClockTest` must keep passing. `Main.wantsAnimationFrames`
  decides whether frames are requested; a paused game must stay out of it.
- **Waves.** `Game.Phase` is `PlanningPhase orders | AssaultPhase battle
  | OverPhase outcome battle`, one assault per level. Waves need a
  between-waves phase that keeps the battle's towers (damaged or
  destroyed), adds budget, and lets the defender add towers. The par-army
  tests, `Support.Siege.playOut` and `levels.mjs` assume one assault.
  Unit limits count every unit bought in the game (`Game.bought`);
  decide whether they reset each wave.
- **Commander abilities.** The budget lives in `Game`. Hooks that exist:
  a tower's `Standing { hp, cooldown }` (smoke could hold cooldowns),
  `Game.walk`'s step, already halved on tar (rally), and
  `Game.damageTowers`, which never revives a tower (volley).
- **Scouting and fog.** The renderer draws `Game.towers` directly. What a
  player knows is a game rule, so fog belongs in `Game` (for example a
  "seen" set per tower) and the renderer only draws what it's told.
- **Branching and merging lanes.** The level rules forbid shared lane
  tiles (`LanesShareTiles`), picking finds the one lane at a tile
  (`Level.laneAt`), and lanes are identified by their whole record
  (OPEN-QUESTIONS, engineering items). All three change together.
- **Level editor.** `Level.fromDefinition` and `describeProblem` already
  validate a definition and explain what's wrong. A URL fragment needs no
  port.
- **Replays.** Same seed and same inputs give the same game, but orders
  aren't recorded with the tick they were given on; a replay needs an
  order log with ticks.
- **A random seed per game.** `Main.init` already takes flags from
  `main.js` (the dev-only `?level=` name, a `Maybe String`); a seed would
  turn them into a record. Flags need no port.
- **Canvas, camera, interpolation.** `Render.Camera` and `Render.Picking`
  (picking has its own tests); the view shows the latest tick only.
- **Sound** needs a port: stop and ask the owner first (seed rule 5).
- **The war priest.** A new `Ability` case on its kind's stats; it can
  use `abilityCooldown`, which only the catapult uses today. Same level
  checklist as Phases 4 and 5.
- **Every new mesh or effect:** rerun `tools/browser/stress.sh`. **Every
  new level:** `Level.all`, the par-army list in `ParArmyTest` and in
  `tools/browser/par-armies.json`, the balance report, a test that the
  mechanic happens, a comparison with the mechanic switched off, unit
  limits if one kind alone would win (`SpamTest` checks rams), and a run
  of `tools/browser/levels.mjs`.

Design questions to put to the owner at the start of Phase 6:

- Which items, and in what order? (Pause and 2× speed are the smallest
  and help playtesting the longer levels; waves change the game most.)
- Should the ram limits and the level runner (added after Phase 5,
  merged without an independent review) get a review first?
- For waves: on new levels only, or replacing the single assault on
  existing ones? Does the defender choose its new towers, or does the
  level script them?
- For 2× speed: a toggle, or several speeds? Available while planning?
- Is the war priest still wanted, and with its own teaching level?

---

## Phases 7–12: from the audit

The audit (`audits/2026-12-12-state-of-the-game.md`) ranked ten
recommendations. Where each one went:

| # | Audit recommendation | Phase |
| --- | --- | --- |
| 1 | Fit the board to the screen and show tower ranges | 8 |
| 2 | Save progress | 9 |
| 3 | Commit the all-levels fuzz test; CI running `npm run check` | 7 |
| 4 | A player review and a human playtest log at each phase end | 7 |
| 5 | Rewrite briefings; hide locked levels' briefings | 9 (screen), 10 (wording) |
| 6 | Commander abilities | 10 |
| 7 | Campaign depth: new layouts, mixed levels, optional goals, ram numbers, an army search | 11 |
| 8 | Unit readability: health bars and shapes (8); death, shots, heal effects (13) | 8, 13 |
| 9 | Host it: deploy, favicon, no-WebGL message, desktop-only or touch | 9 |
| 10 | Measure on real low-end hardware, Firefox and Safari | 9 |

Each phase starts by putting its design questions to the owner and ends
with the seed's independent review, as before. From Phase 7 on, each
phase also ends with the player review that Phase 7 sets up, if the
owner approves it.

## Phase 7: Safety net

Small and mostly not gameplay: protection for everything after it.
Phases 8 and 11 change the camera, the layout and the numbers, which is
when a missed regression costs most.

1. **Fuzz every shipped level.** Commit the audit's throwaway test:
   random orders on each level in `Level.all`, checking budget, unit,
   tower, gate and keep HP ranges, the bolt and unit caps, progress
   never decreasing, towers never recovering, the keep never healing,
   and a finished game never changing outcome. Add a distribution check
   so it can't pass by never reaching combat (the audit's probe showed
   it reaches combat on 9 of 15 levels; the other 6 have no unit that
   hurts towers).
2. **CI.** A GitHub Actions workflow that runs `npm run check` on every
   push and pull request, and records the result where you can see it.
   Then, with Chrome installed in CI, the browser checks for real:
   `levels.mjs` (every level won) and, if CI hardware allows,
   `stress.sh`.
3. **A long fuzz run** on a schedule (nightly or weekly in CI): the same
   fuzz tests with many more runs (`elm-test --fuzz 2000`) and longer
   games, so late-game states (crowds at a gate, a field near 200 units)
   get explored without slowing the normal loop.
4. **Measure the test loop.** elm-test takes 72 s and the full check
   almost 5 minutes. Find what is slow (probably the par-army seeds)
   and offer a faster local subset. The full check stays the definition
   of done.
5. **A player review.** A second review at each phase end, beside the
   seed's (which stays verbatim): a fresh agent plays every level from
   the level select screen using only what is on screen (no source, no
   par armies, no docs), through the browser tools, and writes
   `docs/reviews/<date>-<phase>-player.md`: what was confusing, what
   was obvious, what was dull, where it got stuck, with screenshots.
6. **A playtest log.** `docs/PLAYTESTS.md`: one entry per human playtest
   (who, which levels, where they got stuck, what they said). The best
   playtester is someone who has never seen the game, playing while you
   watch.

Tests that guard it: the all-levels fuzz test, its distribution check,
and CI itself. Nothing existing is loosened.

Design questions:

- CI changes how checks run: may the workflow be added, and should a red
  CI block merges to `main` (branch protection), or only report?
- Approve the player review's prompt (to be drafted at the start of the
  phase), and should it run every phase or only at phases you name?
- Should the long fuzz run be nightly, weekly, or by hand?

## Phase 8: See the battle

What every player sees in the first second. Today the board starts
halfway down a 710 px window with its bottom rows cut off, the top
quarter of the 3D view is empty, it's blurry on Retina screens, tower
ranges are invisible and units are coloured boxes with no health bars.

1. **The board fills the window.** The canvas sizes itself to the
   window (window size through flags and `Browser.Events.onResize`, no
   port), and the HUD moves beside the board or over it, so nothing
   needs a scroll. Picking already takes the viewport as input; its
   tests run on several viewport sizes.
2. **Re-aim the camera** so the board fills the frame instead of
   sitting in its lower part.
3. **High-DPI rendering.** `main.js` passes `devicePixelRatio` as a
   flag; the canvas draws at that resolution while the mouse still
   works in CSS pixels (the seed's warning about picking applies; test
   it).
4. **Tower ranges.** A ring on the ground showing a tower's reach when
   it's hovered, and all rings while planning (or behind a toggle). The
   lookout's ring shows the towers it speeds up, as the outline does
   today.
5. **Health bars** over hurt units (and over towers and gates), within
   the draw budget.
6. **Units you can tell apart** without colour: a distinct low-poly
   shape per kind (a ram with a log, a catapult with an arm, a
   shieldbearer with a shield), and colours checked for colour-blind
   players.
7. **A layout check in the browser:** `levels.mjs` (or a new script)
   asserts that the whole board is on screen at a few common window
   sizes, so the fold problem can't come back. Written first, watched to
   fail on today's layout.

Tests that guard it: picking on several viewport sizes and at high DPI;
the layout check; `stress.sh` after each new mesh (shapes, rings, bars),
as always.

Design questions:

- HUD beside the board (a side panel) or overlaid on it?
- Range rings always on while planning, only on hover, or a toggle?
- Is there a smallest window the game supports (for example 1280 × 720)?

## Phase 9: Ship it

What turns a local project into an online game.

0. **Elm groundwork** (first, test-first, no change in behaviour; see
   "Bringing in Elm idioms" below). This phase reworks `Main`, the
   flags and the level select, so:
   - **No catch-all branches in `Main`.** `updateModel`'s
     `( _, ChoosingLevel _ ) -> model` silently ignores any new message
     on the level list (`WindowResized` nearly fell into it in Phase 8).
     List every message, so a new one is a compile error until each
     screen says what it does.
   - **Flags decoded, with defaults.** `Main.init` takes
     `Json.Decode.Value` and decodes the window, the pixel ratio, the
     test level and (new this phase) saved progress, falling back to
     defaults instead of throwing at start-up if `main.js` passes the
     wrong shape. The saved-progress decoder gets the round-trip test.
   - **Non-empty from validation.** `Level.fromDefinition` produces a
     level whose units and lanes are non-empty by type (a first element
     and the rest), so `Main.firstUnit`'s "never used" fallback and its
     kind disappear.
   - **The selected unit is one the level offers**, by construction
     (for example an index into the level's non-empty units), not by
     `Game.deploy` refusing it later.
   - **Test fixtures that can't fall back.** A `Support.Levels.build`
     that fails the test when `Level.fromDefinition` rejects a
     definition, replacing `Result.withDefault` in every test (Phase 8
     found gate tests passing with no gate; 10 function-built fixtures
     are still unguarded).
1. **Saved progress.** Two ways:
   - `localStorage` through a port (about 10 lines of JS). The standard
     answer, and Rastro will need ports anyway. **Needs your sign-off
     under hard rule 5.**
   - No port: read progress at start through flags (as `?level=` does)
     and write it to the URL with `Browser.application`'s
     `Navigation.replaceUrl`, so a bookmark keeps progress. Less robust.

   Either way: a test that saving then loading gives the same campaign,
   and a "reset progress" button.
2. **A better level select screen.** A line saying what the game is,
   the levels as a compact grid grouped by what they teach (fits on one
   screen), "N of 15 won", and **no briefing shown for a locked level**
   (today they give away answers to levels not yet reached).
3. **Hosting.** A static deploy of `dist/` from CI (GitHub Pages or
   similar) on every green push to `main`, with the URL in the README.
4. **Page polish.** A favicon, a page description and social-preview
   tags, and a short "how to play".
5. **When things go wrong.** A plain HTML message if WebGL is off or
   fails, instead of a blank canvas.
6. **Phones and tablets.** Either say "desktop only" on the page, or
   support touch (tap to deploy works today; hover doesn't). Decide
   first.
7. **Accessibility.** An `aria-live` region on the status line so
   changes are announced, and visible focus styles on buttons.
8. **Measure where players are:** the 200-unit check and a full
   campaign on a real low-end laptop, and in Firefox and Safari. Record
   the results in OPEN-QUESTIONS.

Tests that guard it: the groundwork's own tests (decoding bad flags
falls back; a rejected fixture fails its test; a new `Msg` with no
branch doesn't compile, checked by trying it); save and load round-trip; campaign tests for reset;
HUD tests for the level select screen (locked levels show no briefing,
the won count); the deploy runs only after a green check.

Design questions (answered 2026-12-13; see DECISIONS, "Phase 9"):

- Saved progress: a port for `localStorage`, or the URL? **A port
  (approved under hard rule 5).**
- Where to host, and under what name and address? **GitHub Pages,
  `andrew-schutt.github.io/forlorn-hope/`.**
- Desktop only, or touch support? **Desktop only for now; touch later.**
- Should a hosted build show the frame-time readout button, or keep it
  behind the F key only? **F key only.**

## Phase 10: Decisions in the assault

Today every decision is made before the first unit moves, assaults last
10–25 seconds, and the briefing tells you the answer. This phase gives
the player choices while the assault runs and makes them work out what
to send.

0. **Elm groundwork** (first, test-first, no change in behaviour). **Done
   2026-12-15**, with `Main` split into `Hud` and `LevelSelect` (the
   owner's addition). This phase changes the assault's flow and adds
   timed abilities, so:
   - **"Stalled" joins the status.** Today it is a `Bool`
     (`Game.isStalled`) beside `Status`, combined by hand in `Main`.
     Make it a case of the status (for example
     `Assault Running | Assault Stalled`), as `Phase` already does for
     the rest.
   - **Cooldowns live with what they belong to.** Every unit carries an
     `abilityCooldown` that only catapults and priests use; move it into
     the ability's own state, so a unit with no ability has no cooldown.
     Commander abilities (smoke holds tower cooldowns) then build on it.
   - **A `Ticks` type** for cooldowns and durations, so a count of ticks
     can't be mixed up with HP or budget, and "never negative" is the
     type's job (smoke's fuzz invariant gets simpler).
   - **No catch-all branches on custom types in `Game`** (`canDeploy`,
     the spotting rule and others: 10 in `Game.elm` today), so each new
     ability or status case is a compile error until handled.
   - **Complete `all` lists.** `Unit.all` and `Tower.all` are kept by
     hand, and the commander abilities add a third. Pair each with a
     function that `case`s over every kind and a test that the list
     holds them all, so a new kind can't be left out.
1. **Done 2026-12-15.** **Rewrite every briefing** to describe the threat, not the answer
   ("The towers stand back from the road, out of a sapper's reach"
   rather than "send catapults first"). Unit descriptions keep the
   hints. The par-army tests don't change; the HUD tests that quote
   briefings do, and the commit says why.
2. **Done 2026-12-15: rally only** (the owner's choice). **Commander abilities** (from the Phase 6 menu), spent from the
   budget or on a cooldown, used during the assault:
   - *smoke:* towers in an area can't fire for 3 s (holds their
     cooldowns);
   - *rally:* units in an area walk faster for a few seconds (`walk`'s
     step, already halved on tar);
   - *volley:* damages one tower (`damageTowers`, which never revives).

   Each is a level setting (which abilities a level offers), a HUD
   button, a way to aim it (click the board, using picking), a test
   for its rule, and fuzzed invariants (smoke never makes a cooldown
   negative; rally never makes progress go down).
3. **Done 2026-12-15:** rally is offered from Drawing Fire (level 6) on,
   with no teaching level. **One teaching level per ability** only if the ability needs it;
   otherwise offer them on existing levels and re-check every par army
   (abilities must not make a level trivial: the naive armies must
   still lose with abilities used).
4. **Optionally, a defender that responds:** before a later wave, the
   level's new towers go beside the lane the player used most, instead
   of fixed tiles. Small, and it makes "the computer holds the towers"
   an opponent.

Tests that guard it: the groundwork's tests (a unit with no ability has
no cooldown to read; the `all` lists are complete); per-ability rule tests and fuzz invariants; par
armies and naive armies re-run with abilities available; the all-levels
fuzz test (Phase 7) with ability actions added to its random actions.

**Answered 2026-12-15** (DECISIONS, "Phase 10"): rally only, paid
from the budget with a short cooldown; on existing levels plus a
teaching level only if needed; the responding defender moves to
Phase 11. Added: the groundwork also splits `Main` into `Hud` and
`LevelSelect`; the queue is shown in order with an undo (**done
2026-12-15**); Reinforcements'
briefing says what wave 2 brings.

Design questions:

- Which abilities, and are they paid from the budget or free on a
  cooldown?
- On existing levels, new levels, or both?
- Is the responding defender wanted now, or later?

## Phase 11: Campaign depth

Ten of fifteen levels use the same straight road, only two levels mix
mechanics, and a level is either solved (50 of 50 seeds) or not (0 of
50), with no reason to replay. The ram is the best value in HP, keep
damage and gate damage at once, which is why six levels cap it.

0. **Elm groundwork** (first, test-first, no change in behaviour). New
   layouts, crossings and exam levels lean hardest on tiles, lanes and
   the defenders' records, so:
   - **`Tile` becomes a record** `{ column, row }` (today a bare
     `( Int, Int )`, which can be swapped or mistaken for any other
     pair).
   - **`Hp` and `WaveNumber` types** whose only constructors keep them
     in range (damage and heal clamp; a wave number only comes from
     `Level.laterWave`), so the ranges the all-levels fuzz test checks
     become the types' guarantee.
   - **Towers and gates get ids**, as units already have, kept in a map
     rather than found with `List.filter` by tile. A unit attacking a
     gate then holds a gate id, which can only name a gate that exists.
     Towers' and gates' ids are numbers, so Elm's own `Dict` holds them.
   - **Unit limits become a record with a field per unit kind**
     (`{ footman = Nothing, ram = Just 4, … }`), not a list of pairs,
     which can name a kind twice. Custom types can't be `Dict` keys, and
     the owner chose this over a package such as `assoc-list` or
     string keys (2026-12-13): adding a unit kind then makes the
     compiler ask every level for its limit. A `noLimits` record keeps
     each level short (`{ noLimits | ram = Just 4 }`).
   - **Lanes are worked out once.** Lane paths are recomputed over a
     thousand times a tick (OPEN-QUESTIONS); a validated level can hold
     its lanes' paths, which branching lanes will need anyway.
1. **Look at the ram's numbers first,** since new levels are balanced
   against them. For example, less keep damage (rams are for gates), or
   ballistas on more levels. Re-run every par army and `SpamTest`; the
   commit says which expected results changed and why.
2. **An army search tool** in `tools/balance/`: random armies within a
   level's budget and limits, reporting the best ones found. It finds
   cheese (like ram spam) before players do. Run it on every new and
   changed level.
3. **New layouts:** spawns on other edges, keeps not on the east edge,
   bends and crossings. Branching and merging lanes (Phase 6 menu) if
   chosen; that changes how a click picks a lane.
4. **Four to six "exam" levels** that offer most units, mix defenders,
   and need the player to read the defence. Their par tests should
   show **several** winning armies, not one, and the army search
   should find nothing much cheaper.
5. **An optional goal per level:** for example a star for winning with
   a budget target left, or without losing a unit kind. `levels.mjs`
   already records the budget left. Shown on the level select screen.
6. **A random seed per game** (Phase 6 menu), through flags, so first
   attempts don't all roll the same. Tests keep fixed seeds.

Tests that guard it: par-army tests for every new level (several
winners on exam levels), a test that each level's mechanic happens,
`SpamTest`, the army search's results recorded in OPEN-QUESTIONS, and
`levels.mjs` after every change.

**Moved here from Phase 10** (owner, 2026-12-15): **a defender that
responds.** Before a later wave, the level's new towers go beside the
lane the player used most, instead of fixed tiles.

Design questions:

- Change the ram, or keep it and rely on limits and ballistas?
- How many new levels, and do they go at the end of the campaign or
  between today's?
- Stars, a budget target, or another kind of optional goal? Saved with
  progress (needs Phase 9)?
- Branching lanes now, or still later?

## Phase 12: The attacker's campaign

From the owner's playthrough of the whole campaign (2026-12-16,
`PLAYTESTS.md`). What made it dull:

- **Early levels fall to troop spam.** The budget is loose enough that
  numbers beat thinking.
- **The ram is overpowered but necessary**: it is the only real answer
  to a gate.
- **New troop types don't feel useful**, "just something else to use,
  not necessary".
- **The skill is the order you send troops in**, not skill or timing.

What was fun: **Kill Zone**, "because it was challenging and stretched my
unit mixture".

What the owner wants: **performance in one level carries into the
next**, the way a tower defense game lets you upgrade towers over time
(here, upgrading units), and **more control over deployment**, a way to
flank, where "where the soldiers enter and what type enters where
matter".

The owner's answers (2026-12-16, DECISIONS "Phase 12: the attacker's
campaign"): a won level pays out **renown**; the armory's upgrades are
**a choice of one of two** at each step; deployment control is
**several entry points plus Hold and Charge**; this is a **new phase
after Phase 11**, which stays as planned.

0. **Elm groundwork** (first, test-first, no change in behaviour):
   - **A unit's stats come from one function of its kind and the
     army's upgrades.** Today they come from the kind alone; with no
     upgrades bought, every stat stays as it is. Upgrades are a record
     with a field per unit kind, as unit limits become in Phase 11, so a
     new unit kind makes the compiler ask for its upgrades.
   - **A `Campaign` value beside `Game`:** the renown, the upgrades
     bought and each level's best result. `Game` plays one level and
     knows nothing of the campaign except the upgrades it is given.
   - **A versioned save format**, so saves from Phase 9 onwards still
     load (as wins with no renown yet).
1. **Renown.** Each won level pays renown for how well it was won: for
   example money left and units alive. Each level's best result is
   kept; replaying a level pays only the improvement on its best.
   Losing never costs renown, so a bad run can't leave the player
   stuck, and replaying old levels has a purpose. This takes the place
   of the audit's "star per level" if Phase 11 hasn't built one, or
   builds on it if it has. Saved with progress.
2. **The armory**, a screen between levels. Each unit kind has a few
   upgrade steps, and each step is **a choice of one of two**: rams
   with an iron head (more gate damage) or a covered roof (more HP),
   footmen with shields or with speed, and so on. The player's army
   ends up with a build of its own. Unlocking a unit kind could cost
   renown too (a design question below).
3. **A job for every unit.** Each unit kind gets something only it does
   well, and the levels after it are built so that job is needed. The
   ram stays the gate breaker, necessary but not the answer to
   everything (Phase 11 looks at the ram's numbers first; this phase
   builds on what it decides). Tested by the army search (Phase 11): on
   every level, no army of a single unit kind wins, at any upgrade
   level. **Part one did this for rams only**; the rest moved to item 6
   (DECISIONS, "Phase 12, part one").
4. **Several entry points.** A level can have more than one way in
   (the west road, a north track, a south gate). The player chooses
   where each group enters, and the defence covers the entries
   unevenly: a gate on one, tar on another, ballistas watching a
   third. What type enters where should decide the battle. This
   changes how a click picks a lane, and needs Phase 11's new layouts.
5. **Hold and Charge.** Units sent to an entry gather at its muster
   point instead of walking in. **Charge** sends a group in, in the
   order it was mustered, so rams can go first and footmen follow in
   their cover on purpose, not by timing clicks. Holding one entry
   while charging another is the flank.
6. **The campaign re-tuned for upgrades.** Early levels stop yielding
   to spam (tighter budgets, defences that punish an army of one
   kind), and later levels expect some upgrades without needing one
   particular build. Par armies are recorded with the upgrades they
   assume. The part one player review adds: no trained army should take
   Reinforcements, The Reserve or The Last Keep in wave 1 (OPEN-QUESTIONS,
   "What the player review found for the retune"). On Reinforcements and
   The Last Keep a well-trained mixed army still can.

7. **Towers that upgrade** (the owner's idea, 2026-12-26). Each tower a
   level places has a rank, and ranks rise slowly over the campaign, so
   the defenders keep pace with the armory. The player must be able to
   see a tower's rank on the board and read it in the HUD. Tuned
   together with item 6. Ranks leave room for difficulty settings later;
   those are not planned yet.

8. **New towers that work together** (the owner's idea, 2026-12-27). "Part
   of the fun of tower defense is having the correct mixture of towers
   where the sum of the parts is greater than the individual pieces."
   Each tower has a place where it is strongest, as fast shooters belong
   at bends and splash belongs where attackers slow down:

   | Tower | Attack | Strongest where | The player's answer |
   | --- | --- | --- | --- |
   | Archer (today's) | Fast single shots | Inside a bend | Shieldbearers |
   | Cannon | The ball goes through everyone in a line | At the end of a long straight | Gaps between groups, a bent road |
   | Mortar | A slow shell with a big splash; can't hit close by, misses fast units | Over tar or a gate, where units stop and bunch | Scouts, sappers inside its blind spot |
   | Storm spire (electric) | Jumps between units close together | Where a crowd gathers | Spreading out, a lone shieldbearer first |
   | Sniper | Very long range; sappers, priests and catapults first | Set back, watching the whole approach | A shieldbearer to draw its shots |

   Four short levels teach one tower each; later levels are reworked
   around the combinations (mortar with tar or a gate, sniper guarding
   anything a sapper could reach, spire with archers). **Sappers attack the
   tower the player marks**, if it stands beside their road; with none
   marked, the first one, as today. Sappers are the best answer on most of
   these levels and required on only one or two.

   Each level built around a combination gets four tests: its core
   strategy wins; at least two clearly different armies win too; no army of
   one kind wins; and without the key tower the level is much easier.

Tests that guard it: renown never decreases and a replay pays only
the improvement (fuzz tests); with no upgrades bought every unit's
stats are unchanged (a test per kind); every upgrade path changes only
what it says; old saves still load; par armies for every level at the
upgrades they assume, each recorded in both places as today; the army
search finds no single-kind winner on any level; a test per level that
its entries' differences matter (the same army does worse at the
wrong entry, as Two Roads' lesson should have shown, OPEN-QUESTIONS);
`SpamTest`; `levels.mjs` after every change.

Design questions: answered 2026-12-26 (DECISIONS, "Phase 12: the
attacker's campaign") and 2026-12-27 ("Phase 12, the new towers"). The
phase comes in four parts, each with its own reviews and pull request:

1. groundwork and items 1 to 3 (done);
2. items 4 and 5: ways in, Hold and Charge. First of the three left,
   because spacing is what splash towers test (done);
3. item 8: the four new towers, their combinations, and sappers told what
   to attack (done);
4. items 7 and 6: tower ranks, then the retune, once, with everything in
   (done and reviewed; DECISIONS, "Phase 12, part four").

## Phase 13: Juice

Visual feedback, within the effect cap. Each item is small.

0. **Elm groundwork** (first, test-first, no change in behaviour):
   - **Effects and shots as custom types.** A `Shot` says who fired it
     (`Arrow | Bolt | Shell | Pour`), and effects (a falling unit, a
     heal, a keep shake) are one type with a case each and one shared
     cap. Drawing them is then a `case` with no catch-all, so a new
     effect can't go undrawn.
   - **Render constants from one place**, as Phase 8 did for tower
     heights (`Render.Structures.towerTop`): an effect's size and
     timing are defined once and used by both its drawing and its cap.
1. **Units fall over** instead of vanishing (a short, capped effect).
2. **Distinct shots:** an arcing catapult shell, a heavy ballista bolt,
   a splash for the cauldron's pour. A `Shot` that says who fired
   (OPEN-QUESTIONS, Towers).
3. **A heal effect** for the war priest, so healing can be seen.
4. **The keep shakes when hit;** floating damage numbers, perhaps.
5. **Sound** needs a port (Elm can't play audio): **stop and ask the
   owner first** (hard rule 5).
6. **Render interpolation** (Phase 6 menu) for smooth motion on 120 Hz
   screens, if playtests show judder.

Tests that guard it: the effect cap (a fuzz test, as for bolts);
`stress.sh` after each new effect; rendering itself is checked by eye
and by the player review.

Design questions:

- Which effects, and is sound wanted (it needs a port)?

---

## Bringing in Elm idioms

The owner asked (2026-12-13) for the code to move gradually towards
idiomatic Elm and stronger types, a step in each phase rather than one
big rewrite. Each phase from 9 to 13 starts with its "Elm groundwork"
step, chosen because it touches the code that phase changes anyway. The
rules for that step:

- **First, and on its own.** Groundwork commits come before the
  phase's features and change no behaviour: every existing test passes
  unchanged (apart from tests that only construct values, which follow
  the new types, said in the commit message), and `levels.mjs` still
  wins every level.
- **Test-first where a guarantee moves into a type.** Before removing a
  check that a type now makes impossible, show the test or fuzz
  invariant that guarded it, and keep it unless the case can no longer
  be written (say so in the commit; it is a check change for the
  owner's table).
- **Make the compiler the checklist.** No new catch-all `_ ->` branches
  on the game's custom types; `Maybe.withDefault` only where a missing
  value is a real case, not "can't happen".
- **Record each change in STATE.md** in the same commit, since these
  steps change `Model`, `Msg` and `Game`.

The list behind these steps (from a review of the code against
idiomatic Elm on 2026-12-13): catch-all branches; "can't happen"
fallbacks; bare `Int`s and tuples for HP, ticks, waves and tiles; lists
used as maps and tiles used as references; fields only some cases use;
hand-kept `all` lists; and typed flags.

## Things every phase must keep doing

- End with the player review as well as the seed's review (the prompt is
  in `DECISIONS.md`, Phase 7), and log any human playtest in
  `PLAYTESTS.md`.
- Keep CI green; a red run blocks merging to `main`. Check the weekly long
  fuzz run's result before merging a phase.
- Re-run `tools/browser/stress.sh` whenever a new mesh or effect type is
  added, and record the result. More tower and unit types mean more draw
  calls; 200 units at 60 fps is still the budget.
- Keep `docs/STATE.md` in step with `Model`, `Msg` and `Game`.
- Break the code on purpose for each new rule's key test, to show it fails
  for the right reason.
- Update the par-army tests when numbers change, and say in the commit
  message why the expected result changed.
- After changing a level, a par army or the HUD, run
  `tools/browser/levels.mjs` and check every level is still won.

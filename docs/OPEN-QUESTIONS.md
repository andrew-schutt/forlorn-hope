# Open questions

Game-design decisions that were deferred or filled with a placeholder. Each
entry says what was chosen for now and why.

## Board and level

- **Board size is set per level** (The Approach is 11 × 7, the others
  15 × 9), one
  meter each. Odd sizes put the camera's aim point on a tile center, which
  makes picking easy to test. No other reason. There is no upper limit on
  board size yet; a very large board would be slow to build and too small
  on screen to play.
- **Nineteen built-in levels** (`Game.Levels.all`), in campaign order: The
  Approach, Two Roads, The Long Way, Kill Zone, The Gatehouse, Drawing
  Fire, Shield Wall, Sappers' Road, Out of Reach, Heavy Bolts, Boiling
  Oil, Tar Road, The Lookout, The Gauntlet, Reinforcements (two
  waves), Crossroads, The Reserve (two waves, and a defender that
  responds), The Watch and The Last Keep (two waves, a reserve, three
  roads). All but the last four have their lanes
  starting on the west edge (red spawn tiles) and a keep covering a 1 × 3
  rectangle on the east edge; Crossroads has a road in from the north and
  its keep two tiles in from the east edge; The Reserve has its keep in the
  middle and a road from each side; The Watch has its keep on the north
  side, with roads from the south and east; The Last Keep has roads from
  the west, south and east. Layouts were sketched by hand and then tuned
  with the balance tool (see "Balance" below). Open: level loading, more
  lanes, lanes that merge or branch.
- **Lanes share tiles only where they cross** (Phase 11), and a click on a
  crossing sends nobody. This keeps "click a lane tile to deploy there"
  unambiguous. Merging lanes would need another way to choose a lane.
- **The canvas fills the window beside the HUD panel** (Phase 8), and
  the camera is fitted to it; the player still can't move the camera.
  Below 1280 × 720 the HUD may need its own scroll; the board still fits.
  A window taller than it is wide puts the board on top instead.
  Moving the camera is open.
- **The level rules don't check that a level can be won.** A level whose
  budget can't buy any unit it offers passes `Level.fromDefinition` and is
  lost the moment the assault starts (Phase 2 review, 2.4). Built-in
  levels are covered by their par-army tests instead. Worth a rule once
  levels come from elsewhere (the editor in the roadmap's Phase 6); adding
  it now would change what today's tests accept (a budget of 0).
- **A level's unit list is a plain list the rules keep non-empty** (Phase 2
  review, 2.3), because `Definition` is meant to be plain data a person
  writes. The `Level` made from it holds a first unit and the rest
  (Phase 11), so nothing that reads a level needs a fallback.
- **Level rules are a placeholder set.** `Level.fromDefinition` enforces
  them (see STATE.md). Lanes must start on an edge of the board (any of
  the four, since Phase 11), have at least one leg, end next to the keep,
  and may share a tile only where they cross at right angles. The keep may
  stand anywhere on the board (decided after the Phase 1 review: the
  roadmap leaves placement open, so the rule wasn't added). Open: lanes
  that merge, towers that share a tile with
  something, a maximum board size.
- **High-DPI screens draw at their resolution, up to 2×** (Phase 8). The
  pixel ratio is read once at the start: dragging the window to a screen
  with another ratio keeps the old sharpness until a reload. Following it
  live would need a `matchMedia` listener, which means a port; not worth
  it yet.

## Campaign

- **Saved progress lives in one browser** (Phase 9): `localStorage`, so
  it doesn't follow the player to another browser or device, and clearing
  site data loses it. A private window saves nothing past the window.
  There is no export or import.
- **A WebGL context lost mid-game isn't handled** (Phase 9): the start-up
  check catches WebGL being off, but if the browser drops the context
  later (a driver reset, too many tabs) the board freezes with no message.
  A `webglcontextlost` listener in `main.js` could show the same message.
- **Touch support** was deferred in Phase 9 and done on 2026-12-20 (the
  owner's request, between Phases 11 and 12; DECISIONS, "Phones and
  touch"): a layout for phones either way up, larger buttons on touch
  screens, and tapping a tower shows what hovering does.
- **Renown is the only score** (Phase 12): up to 3 a level, shown as marks
  on its card (◆◆◇). Since Phase 11 the list also shows a won level's best
  result: budget left and units alive.
- **Cheap scouts make survivors easy** where a crowd of them wins (40 on
  Heavy Bolts): the survivors goal counts heads, not cost. Part two's
  retune should look at it.
- **Levels are beaten in order.** Won levels can be replayed. There is no
  way to skip a level; "Reset progress" (on the list, once something is
  won, with a question first) forgets every win.
- **Leaving a level ("Back to levels") has no confirmation**, like
  Restart. Only wins are saved, so nothing is lost but the game in
  progress.

## Army search results (Phase 11)

`tools/balance/search.sh` plays random armies on every level
(`tools/README.md`). The first run, on 2026-12-19, before the ram
change (80 armies drawn per level; each "won" army won at least 4 of
seeds 1–5 and all 20 of seeds 1–20):

- **An army of a single kind wins** on six levels: The Approach (10
  footmen; it is the first level), **The Long Way (20 footmen)**,
  **Heavy Bolts (20 footmen, or 40 scouts)**, **Out of Reach (5
  catapults)**, **Tar Road (4 catapults)** and **The Lookout (4
  catapults)**. This is the owner's playtest finding (early levels fall
  to spam) in numbers. Phase 12 ("the campaign re-tuned") is where the
  levels are changed so that no single kind wins; Phase 11's ram change
  may move some of these.
- **Every other level needs a mix**: Two Roads, Kill Zone and The
  Gatehouse only fall to rams with footmen, Drawing Fire to footmen with
  scouts, Shield Wall and Boiling Oil to rams with company, Sappers' Road
  to sappers with company, The Gauntlet only to shieldbearers, war
  priests and footmen (19 of 20), and Reinforcements to catapults in
  wave 1 then a mix in wave 2.
- **Catapults are strong wherever they are offered**: they win alone on
  three levels and take part in most winners on the others.

### One-kind armies that win, by training (2026-12-26, Phase 12)

The whole budget on one kind, down one road, winning on most of 5 seeds.
For part two's retune; rams are already covered by `SpamTest`.

- **Untrained:** footmen on The Approach (it offers nothing else), Two
  Roads, The Long Way and Heavy Bolts; scouts on Heavy Bolts; catapults on
  Tar Road and The Lookout.
- **With one step more:** footmen and scouts on Drawing Fire and Tar Road,
  shieldbearers on Tar Road, The Lookout and The Gauntlet, footmen on
  Crossroads and The Last Keep.
- **With both steps more:** footmen on Shield Wall, The Gatehouse, The Lookout, The
  Reserve and The Watch; scouts on Crossroads and The Lookout; shieldbearers
  on Shield Wall, Sappers' Road, Out of Reach, Boiling Oil and Crossroads;
  sappers on Sappers' Road, Tar Road, The Lookout and Crossroads.

(Measured again after Shield Wall's and Boiling Oil's keeps and budgets
changed, 2026-12-26.)

### What the player review found for the retune (2026-12-26, Phase 12)

From `docs/reviews/2026-12-26-phase12-part1-armory-player.md`, for part two:

- **A trained army skips the second wave.** With only Padded coats (3
  renown), 18 footmen down the East road take The Last Keep in wave 1, both
  times tried; untrained they leave its keep at 10 to 20 of 150. A fully
  trained army also takes The Reserve and Reinforcements in wave 1.
- **Money for a wave never played counts as "budget left".** The owner agreed
  on 2026-12-27 that it shouldn't; part four changes it with the retune.
- **The two extra goals often mean the same plan twice,** once cheap and
  once with everything spent (levels 1, 5, 6, 8 and 11).
- **The armory runs out of choices:** 57 renown, and one option on every step
  costs 56. Footmen first was the obvious pick throughout.
- **Two recipes win too much:** two shieldbearers and two sappers, then
  footmen (Sappers' Road, Crossroads, The Watch); two catapults alone nearly
  take Tar Road, untrained. Waiting costs nothing on most levels.
- **Trained footmen alone win Drawing Fire,** which is there to teach scouts.
- **Rally was never worth its 15** to this player.
- **Units at a gate stack on one spot,** so they can't be counted.

### What part two's player review adds (2026-12-27)

From `docs/reviews/2026-12-27-phase12-part2-player.md`:

- **Holding decides few levels.** The same army won with and without it on
  most later levels; Kill Zone and Boiling Oil are the exceptions. Waiting
  behind a closed entry costs nothing.
- **One plan wins most levels from 8 on:** sappers, then a held crowd of
  footmen.
- **For the owner:** should Charge send a crowd in packed closer than units
  usually march? It would give cauldrons, spires and mortars something to
  punish. Should a group, not a road, be what is held while planning?
- **A catapult's card doesn't give its reach** (3.5 m); only the armory does.

### Left for the retune by the four new levels (2026-12-27)

- **The Marksman: 28 footmen, some swapped for rallies, win 5 of 20.** Without
  Rally they never win. A gamble, not a plan, so it stays for now.
- **One kind alone wins with a little training** (both part three reviews):
  footmen, scouts or shieldbearers on The Marksman with one first upgrade (3
  renown), shieldbearers on Down the Barrel with one and on Falling Fire with
  two, sappers on Down the Barrel with two. The Storm holds.
- **The Reserve and The Last Keep fall in wave 1** to footmen down the East
  road with one upgrade, and the money for wave 2 then counts as saved.
- **`check:quick` is slower again:** `CombinationTest` took 84 s in the review,
  on a busy machine. Moving it out of the quick check is the owner's to decide.
- **No speed check has drawn the new towers' shots:** `stress.sh` runs on The
  Last Keep, which has none of them, and sends only rams.
- **A perfect campaign now pays 69 renown and all training costs 56,** so the
  armory runs out of choices even sooner.

## Player and units

- **The budget is set per level (100 to 330 to start), paid when a unit is
  ordered.** Taking back an order still in the queue refunds it (Phase 10).
  The only income is each later wave's budget (Phase 6).
- **Seven unit types** (these are their untrained numbers; `Game.Armory`
  has what training adds), with numbers picked by feel and then tuned with the
  balance tool:
  | Unit | Cost | HP | Speed | Keep damage | Gate damage | Special |
  | --- | --- | --- | --- | --- | --- | --- |
  | Footman | 10 | 30 | 1.6 m/s | 10 | 2 per second | |
  | Ram | 30 | 120 | 0.8 m/s | 10 (40 before Phase 11) | 30 per second | Breaks gates; little use at the keep |
  | Scout | 5 | 15 | 2.4 m/s | 3 | 1 per second | |
  | Shieldbearer | 20 | 70 | 1.2 m/s | 10 | 3 per second | Towers in range must shoot it first |
  | Sapper | 25 | 60 | 1.4 m/s | 5 | 2 per second | Saps the first tower beside its lane: 25 twice a second (50 per second) |
  | Catapult | 45 | 80 | 0.6 m/s | 20 | 5 per second | Shoots the nearest tower or gate within 3.5 m while walking: 25 every 1.5 s |
  | War priest | 30 | 50 | 1.2 m/s | 5 | 1 per second | Heals every other living unit within 1 m by 6 HP once a second, while one of them is hurt; never itself, never above max HP; priests stack |

  Gate damage is per hit times hits per second: the sapper's 1 per hit
  comes twice a second, because it hits gates and towers on the same
  half-second cooldown. Gate damage was a Phase 3 placeholder: rams were
  meant to break gates "much harder", and a test requires at least five
  times a footman's rate.
- **Notes for later, from the Phase 3 review.** (1) *Done in Phase 5,
  step 0:* `Game.towers` returns the level's towers, standing, while
  planning, and the renderer draws that list directly. (2) *Done in Phase 4:* tower damage has its own function,
  `damageTowers`, which never brings a tower back; `setTowerHp` stays a
  test fixture. (3) The
  HUD lists gate HP without saying which gate is which; a level with two
  gates will need labels. (4) A high-HP gate out of every tower's range
  would leave units hitting it for a long time with nothing else
  happening; no built-in level does this. (5) Units at a gate stand on
  one spot, so the player can't see how many are there. On Shield Wall
  (Phase 4) the tower at (6, 3), in front of the gate from the camera's
  side, also hides much of the gate fight, so the shieldbearer taking the
  arrows is hard to see. Moving the towers would mean rebalancing the
  level.
- **Gates stop every unit, and everyone at a gate attacks it.** Units stop
  at the near edge of the gate's tile, stand in a clump (no collision),
  and keep getting shot. A fallen gate disappears, except on
  Crossroads, where it is rebuilt 15 s after it falls (`gateRepair`). A
  standing gate is never repaired. Catapults (Phase 4) can hit a gate from
  up to 3.5 m.
- **Deploying is allowed both before and during the assault.** Orders queue
  up and enter their lane one by one, 0.75 m apart.
- **Units on a lane don't collide.** Faster footmen walk through a slower ram.
- **The priest's heal (6 HP a second, within 1 m) is the number the
  teaching level was prototyped with**; the roadmap only said "a few HP
  per second". Units enter 0.75 m apart, so a priest reaches only the
  unit just ahead of it and just behind it unless the column bunches up
  (at a gate everyone stands on one spot). Healing has no visual effect
  yet: the player sees it only as units surviving longer. Since Phase 8
  a hurt unit has a health bar, so its refilling can be seen.
- **A unit that reaches the keep hits it once and is gone.** It doesn't
  stay to keep attacking.
- **Simulation runs at 60 ticks per second** (fixed timestep), capped at 5
  ticks per frame (10 at 2× speed).
- **Pause:** hiding the tab during the assault pauses it, and so does the
  Pause button (Phase 6); the player must click "Resume". While planning
  or after the end, neither applies. Restart clears a pause but keeps the
  speed. 2× speed is a single toggle, offered only during the assault.

## Towers

- **Tower kinds** (`Game.Tower`): the archer tower (range 2.5 m, 0.67 s
  between shots, 8–12 damage per hit, random from the game's seed) and,
  from Phase 5, the ballista (3.5 m, 2 s, half the struck unit's max HP)
  the oil cauldron (1.5 m, 2.5 s, 15 to every unit in reach), and the
  lookout tower, which never shoots but makes towers within 2 m fire 25%
  faster.
  Hits are instant; bolts are visual only, and ballista bolts and
  cauldron pours are drawn like arrows (a pour as one arrow to the
  nearest unit hit). A splash effect for the pour is open. Each tower
  site in a level names its kind.
- **Targeting is a rule per tower kind:** the archer shoots the nearest
  unit in range (ties to the lowest id), the ballista the one with the
  most HP left (ties to the nearer). A shieldbearer in range taunts both:
  the tower picks among shieldbearers only (`Battle.aimAt`). The
  cauldron hits every unit in reach, and the taunt changes nothing.
  "First along the path", "lowest HP" and similar rules are open.
- **The cannon, mortar, storm spire and sniper** (Phase 12, part three):
  range 4, 5, 2.5 and 6 m; a shot every 2, 2.5, 1.25 and 3 s; 20, 20, 16
  and 60 damage; 100 HP each. First numbers, chosen so each is strong in
  its place and weak out of it.
- **The ballista's, the cauldron's and the lookout's 100 HP are
  placeholders,** copied from the archer tower. A sapper takes the
  lookout down in 4 hits (about 2 s). Nothing in Heavy Bolts attacks a ballista
  (sappers can't reach it and the par army has no catapults), and Boiling
  Oil offers neither sappers nor catapults.
- **Catapult targeting: the nearest standing tower or gate within 3.5 m,
  in any direction.** It keeps shelling towers it has walked past, and on
  a level with two lanes it could spend shots on a gate on the other
  lane. No level shows either today. Ties go to towers; a walking
  catapult moves before it fires, so an exact tie only happens by
  floating-point coincidence and isn't tested. Phase 5 kept it: the
  owner chose position-only aiming for sappers and catapults.
- **A catapult's shot is drawn like an arrow:** every bolt falls from
  tower height to unit height, so a catapult's shell starts 1.5 m above
  the catapult and lands at the tower's foot. A `Shot` that says who
  fired would let the renderer draw an arc. Low priority.
- **Towers have HP (archer tower: 100) and can be destroyed** by sappers
  and catapults (Phase 4), through `Battle.damageTowers`. A damaged tower
  is drawn shorter; a destroyed one never fires and is drawn as rubble.
  100 HP was a Phase 3 placeholder and is now what the Phase 4 levels
  were balanced against.

## Winning and losing

- **Win: keep HP reaches 0** (40 to 150 HP, set per level). "Enough units reach the keep" is
  the same idea expressed through keep damage.
- **Lose: nothing left to fight with.** That means, during the assault, no
  units on the field, none waiting, and no unit the level offers
  that the player can still buy: each is too dear or at its limit. With budget left the game waits for you (the HUD
  says your units are spent and to send more or restart); there is no time
  limit, and "give up" is the restart button.
- **Balance was tuned with a simulation** over a few fixed armies, now kept
  as `tools/balance/run.sh`, which reports every level. Wins out of 50
  seeds:
  - *The Approach* (footmen only, budget 100, keep 50, two towers): 10
    footmen win 50; 7 win 35; 5 win none.
  - *Two Roads* (budget 240, keep 120; two towers watch only the North
    road, four the South): 24 footmen win on North, and lose on South or
    split. 20 footmen on North win 24; 3 rams plus 11 footmen there 9;
    4 rams plus 8 footmen none on either road.
  - *The Long Way* (budget 200, keep 120; five towers on the Short lane,
    two on the Long): 20 footmen on the Long lane win 50. On the Short
    lane, or split, they never win; nor do 4 rams plus 8 footmen anywhere,
    or 10 footmen on the Long lane.
  - *Kill Zone* (budget 330, keep 90; both lanes between two rows of three
    towers; at most 5 rams and 18 footmen): 5 rams then 18 footmen win on
    either lane. Footmen first, rams alone (up to the limit), one ram
    fewer, and armies split across both lanes lose.
  - *The Gatehouse* (budget 200, keep 60; a 500 HP gate on the Gated lane
    covered by two towers, a third over the stretch after it, and five
    along the Open lane): 4 rams plus 8 footmen, or 2 plus 14, on the
    Gated lane win 50; 1 ram plus 17 footmen win 1. The rams must go
    first. Rams alone and footmen alone never win (a test checks the gate
    holds against 20). Before the Phase 3 review the gate had one tower,
    and 20 footmen broke it, against the level's briefing.
  - *Drawing Fire* (footmen and scouts, budget 150, keep 40; one road,
    four towers bunched near the keep): 10 footmen then 10 scouts win
    50; 8 footmen then 14 scouts 45; 12 footmen then 6 scouts 10. The
    same 20 units with the scouts first, scouts and footmen alternating,
    15 footmen, or 30 scouts win none.
  - *Shield Wall* (footmen, rams and shieldbearers, budget 260, keep 60
    since Phase 12; a 500 HP gate under four towers): rams followed by
    shieldbearers and footmen win 50 in every mix tried, and so do 4 rams
    then 14 footmen, without shieldbearers. The same units with the
    shieldbearers first, 13 shieldbearers, 26 footmen, or 8 rams alone win
    none.
  - *Sappers' Road* (footmen, scouts, shieldbearers and sappers, budget
    200, keep 60; six towers beside one road): 3, 4 or 5 sappers followed
    by footmen win 50, also with a shieldbearer in front. 10 footmen then
    4 sappers, 8 sappers, 2 shieldbearers then 16 footmen, 10 footmen then
    20 scouts, and 20 footmen win none.
  - *Out of Reach* (footmen, scouts, shieldbearers, sappers and
    catapults, budget 250, keep 110 since 2026-12-26; three pairs of towers
    two tiles back from one road): 3 catapults, a shieldbearer, then 9
    footmen win 50. All sent at once, 3 catapults then 11 footmen win 17, 2
    then 16 footmen 20, 4 then 7 footmen 3; given a few seconds' start,
    those catapults win too (DECISIONS). 5 catapults, 9 footmen then a
    shieldbearer and 3 catapults, 4 sappers then 15 footmen, 2 shieldbearers then 21
    footmen, 12 footmen then 26 scouts, and 25 footmen win none.
  - *Heavy Bolts* (every unit, budget 200, keep 70; two pairs of
    ballistas two tiles back from one road): 20 or 16 footmen, 40
    scouts, 2 rams then 14 footmen, and 2 catapults with 11 footmen win
    50. 4 rams then 8 footmen, 6 rams then 2 footmen, 10 shieldbearers,
    3 catapults with 6 footmen, and 8 sappers win none.
  - *Boiling Oil* (footmen, rams, scouts, shieldbearers, budget 280, keep
    45 since Phase 12; a 300 HP gate with four cauldrons around it; at most
    4 rams): 4 rams, 5 shieldbearers, 6 footmen, and 4 rams then 8
    shieldbearers, win 50. 4 rams, 4 shieldbearers, 8 footmen win none, nor
    do 4 rams alone; 9 would win, hence the limit. 4 rams then 16 footmen,
    3 rams then 19 footmen, 3 rams, 5 shieldbearers, 9 footmen, 28 footmen,
    56 scouts and 14 shieldbearers win none.
  - *Tar Road* (footmen, scouts, shieldbearers, sappers, catapults,
    budget 200, keep 45; tar on five road tiles between four archer
    towers beside the road): 3 or 4 sappers then footmen, 2 catapults
    with 11 footmen, and 4 shieldbearers then 12 footmen win 50; 3
    shieldbearers then 14 footmen win 13. 2 shieldbearers then 16
    footmen, 10 shieldbearers, 10 footmen then 4 sappers, 10 footmen then
    20 scouts, and 20 footmen win none.
  - *The Lookout* (footmen, scouts, shieldbearers, sappers, catapults,
    budget 200, keep 60; a lookout first beside the road with three
    archers near it and one near the keep): 3 or 4 sappers then footmen
    and 2 catapults with 11 footmen win 50, 2 sappers then 15 footmen 46,
    10 shieldbearers 15, 1 sapper then 17 footmen 4, 4 shieldbearers then
    12 footmen 3, 2 then 16 1. 1 catapult with 15 footmen, 12 footmen
    then 3 sappers, and 20 footmen win none.
  - *The Gauntlet* (footmen, shieldbearers, war priests, budget 240,
    keep 60; seven archers beside the road, alternating sides): 1
    shieldbearer then 3 shieldbearer-priest pairs then 7 footmen win 50,
    4 pairs with 4 footmen 49, 3 pairs with 9 footmen 44. 4
    shieldbearers then 3 priests then 7 footmen win 1; the par column
    with each priest swapped for a shieldbearer, 8 shieldbearers with 8
    footmen, 12 shieldbearers, 4 priests with 12 footmen and 24 footmen
    win none. With the heal switched off in a trial build, every army
    tried won none.
  - *Reinforcements* (footmen, shieldbearers, sappers, catapults; two
    waves: budget 160 then 120 more, keep 120; four archers beside the
    road, then three set back from it): 4 sappers and 6 footmen, then 3
    shieldbearers and 6 footmen (or 4 and 4) win 50. Wave 2 of 12
    footmen wins 23, of 2 catapults and 3 footmen none, of 4 sappers and
    2 footmen none. Everything in wave 1 wins none; everything held for
    wave 2 wins 23 or 4; footmen in both waves, and shieldbearers and
    footmen in both, win none.
  - *Crossroads* (every unit, budget 280, keep 100, at most 2
    catapults; two roads that cross). Army search, 194 random armies: 20
    won on 3 of 3 seeds, on both roads, in many different mixes, and none
    of a single kind. The cheapest cost 270.
  - *The Reserve* (every unit; two waves: budget 170 then 200 more, keep
    140; at most 18 footmen, 10 scouts and 3 priests; two roads, West with
    a gate, East with tar). Of 50: a shieldbearer and 13 footmen East,
    then 2 rams, 3 priests and 5 footmen West win 50, and East again none.
    2 catapults and 8 footmen West, then a ram, 3 priests and 6 footmen
    East win 50, and West again none. 8 scouts East while 2 catapults and 4
    footmen go West, then 3 priests and 11 footmen West win 50. One scout
    East, then everything West wins none. Army search, about 1,800 plans:
    winners turning both ways and after feints, in many mixes; none sending
    everything down one road twice. Open: a whole wave of 10 scouts as a decoy
    (50 of the 170) is a strong plan; judge by playing whether it feels
    like a trick or a loophole.
  - *The Watch* (every unit, budget 280, keep 110, at most 2 catapults; a
    South road and an East road, a lookout beside each). Of 50: 6 sappers
    and 13 footmen win 50 South and none East; 2 catapults, a sapper and 8
    shieldbearers win 50 East and 23 South. 28 footmen win none on either.
    2 catapults and 19 footmen South win 18, or all with no lookouts.
  - *The Last Keep* (every unit; two waves: budget 180 then 200 more, keep
    150, at most 2 catapults; three roads and a reserve). Of 50: 18
    footmen East, then 2 catapults, 2 sappers and 6 footmen South win 50,
    and East again none. Army search, about 3,500 plans: winners in five
    of the six ways of turning (South then West found none), none down
    West twice, and one army each down South twice and East twice (2
    catapults and 9 footmen, then 6 priests and 2 footmen South, win 50).
    A first wave of 10 scouts as a decoy works here too.
  With towers at 8–12 damage every 0.67 s. On Two Roads, weaker towers
  let every army win and stronger towers made every army lose. Real
  balance is open.

## HUD and controls


- *The HUD now describes tower kinds, gates and tar* (Phase 6): a
  "Defenders" list of what is on the level, and a hover line for the
  tile under the mouse; hovering a lookout outlines the towers it is
  speeding up. The list makes the HUD two or three lines taller, which
  pushes the board down on a short window. Worth judging by playing.
- **A tar pit on a spawn tile is drawn as spawn,** so it can't be seen.
  The level rules allow it and no built-in level does it; a level that
  wants it needs a visual cue first.

- **Restart is always available**, with no confirmation. It goes back
  to the level's first unit, keeps the frame-time readout, clears any pause, and gives the
  new game the old game's current seed, so each replay rolls differently.
- **Frame-time readout:** F key or button. It shows the average, fps and
  worst of the last 60 frames.
- **Performance check (not part of normal play).** A temporary build with a
  huge budget and tight spawn spacing put 200 units on the field. Headless
  Chrome on an Apple M4 GPU (Metal) held 60 fps (16.7 ms average, 18 ms
  worst). Software rendering (SwiftShader) managed 47 fps. Normal play can't
  reach 200 units (the largest shipped budget, all waves together, is 380, and the
  cheapest unit costs 5: at most 76). Since Phase 1 each level
  sets its own budget, so the game caps the field at 200 units
  (`Battle.maxUnitsOnField`); further orders wait. `tools/browser/stress.sh`
  applies the stress settings temporarily and restores `src/` afterwards.
  A built-in dev-only mode is open.
- **No menus, no settings, no sound.** (Pause and 2x speed arrived in
  Phase 6.)

## Engineering items deferred from the final review

- **Hot spots in a tick (Phase 6 review, 7.4).** Tower targeting finds
  each unit's position (which rebuilds its lane's path) for every unit,
  for every tower, twice a tick; catapults and the keep check do similar
  per-unit lane work; `attackGates`, `sapTowers` and `fireCatapults`
  rebuild the unit list by appending, which grows with the square of the
  units. None has failed a measurement: `stress.sh` held 16.6–16.7 ms
  at 1× and 2× with 200 units or 177 priests. **Partly done:** lanes keep their
  path since Phase 11, and none of the three appends any more
  (2026-12-26, `Battle.everyUnit`). Positions are still worked out per
  tower; the heal step shows the fix (once per tick) if it's ever needed.
- **Units, bars, rings and structures are separate draw calls.**
  elm-3d-scene reuses one shared mesh per primitive and only places it,
  so each is cheap, but since Phase 8 a unit is 3 or 4 draw calls and a
  health bar 2. The worst case is about 1,300 (200 units with bars, plus
  towers, rings and bolts). Bars have no cap of their own: there is one
  at most per unit, tower and gate, so the 200-unit field cap bounds
  them. Measured on an Apple M4 GPU: 200 units all showing bars held
  16.7 ms at 1440×900@2. Merging them into one mesh per material per
  frame is the fix if a slower machine needs it.
- **The camera fit is recomputed on every draw and mouse event** (20
  steps projecting about 60 points), though it only changes with the
  level and the window. It costs well under a millisecond; caching it
  per level and window in the session would remove it, at the price of
  one more thing to keep in step. Not done yet.
- **A footman or sapper on a spawn tile is harder to see for protanopes.**
  The colour test covers the lane and tar; against the red spawn tile,
  simulated protanopia puts the footman 10 apart and the sapper 13 (the
  test wants 15). Units cross a spawn tile in under a second, so it was
  left; changing the spawn tile's colour would fix it.
- **The balance tool and `check:quick` can't run at once**: the balance
  run copies `BalanceReport.elm` into `tests/`, which elm-review then
  sees. Run them one after the other.
- **No render interpolation.** The simulation runs at a fixed 60 Hz and the
  view shows the latest tick, so motion can judder on 120 Hz displays.
- **Lane paths are recomputed on demand** (well over a thousand times per
  tick with 200 units and six towers, because every tower measures its
  distance to every unit). Measured on 2026-12-10: 200 units on the field
  with all six towers checking targets every tick held 60 fps (16.7 ms
  average, 18 ms worst) on an Apple M4 GPU. Precomputing them means lanes
  become a computed type that units and orders carry, a sizable refactor,
  so it waits until a measurement says it's needed. Re-measure when Phases
  4–5 add per-tick work. *Re-measured after the sapper (2026-12-10):
  160 sappers on the field, each looking for its next tower every tick
  (which rebuilds lane tiles in `Lane.sapStop`), held 16.7 ms average,
  19 ms worst. After the catapult, 96 catapults each choosing a target
  every tick: the same. Still not needed. After Phase 5 (tar lookups
  every tick on tar levels, cauldron pours, the lookout scan): 16.7 ms
  average, 19 ms worst. Still not needed.* **Done in Phase 11's
  groundwork:** a level builds each lane once (`Lane.fromDefinition`), holding
  its tiles, path and length, and units and orders carry that.
- **Lanes are identified by their whole record** (`{ name, start, legs }`).
  `DeployToLane`, orders and units each carry a copy, and `Game.deploy`
  checks it with `List.member`. Lane names are now unique (the level
  rules), so a name would be a safe key. Revisit together with
  precomputing lane paths, which needs the same change. *Phase 11: lanes
  are now built once by the level and carried whole (tiles and path
  included); `Game.deploy` still checks them with `List.member`, which
  compares the whole value. Still fine at two or three lanes a level.*
- **Some list building is quadratic** (appending one item at a time in
  `deploy`, `spawnWaiting`, `fireTowers`, and the duplicate check in level
  validation). Harmless at today's sizes; the field is capped at 200 units.
- **The subscription wiring itself is not tested.** elm-program-test can
  only simulate port subscriptions, not `Browser.Events`. The *decision*
  (`Main.wantsAnimationFrames`) and every message handler are tested. The
  single line that connects them to `Browser.Events` is checked by playing.

## Where players are (Phase 9, item 8): partly measured

The roadmap asks for the 200-unit check and a full campaign on a real
low-end laptop, and in Firefox and Safari. Measured on 2026-12-13, on the
development machine (an Apple M4 with 16 GB, not low-end):

- **Safari** (through `safaridriver`, `tools/browser/webdriver.mjs`, a real
  window at 1440 × 900 on a Retina screen): the list shows the saved win;
  Two Roads, picked from the list and played with its par army, is won;
  both wins are saved to `localStorage`; the board draws (screenshots).
  Frame time mid-assault: 16.6–16.7 ms average (60 fps), worst 18–19 ms.
  One run paused itself when the window was covered (the tab-hidden
  pause, as designed); the script now presses Resume and says so.
- **Firefox 162, headless only** (`firefox --headless --screenshot`): the
  list and a level's HUD draw and the WebGL check passes, but the board
  was blank in the screenshot. Headless Firefox's screenshots may not
  capture a WebGL canvas, so this is inconclusive. Not checked in a real
  Firefox window: `webdriver.mjs --browser firefox` would do it with
  `geckodriver`, which isn't installed.
- **Not measured:** low-end hardware (none to hand), the 200-unit check
  and a full campaign outside Chrome.

Still to do by hand (the owner): open the hosted game in Firefox and play
a level; on the slowest laptop to hand, play Reinforcements with the
frame-time readout on (F), and if possible run `tools/browser/stress.sh`
there. Record the results here.

## Safety net (Phase 7)

- **Settled 2026-12-13:** the repo is public so branch protection works;
  the level runner runs only for merges into `main`; the balance report
  keeps its 50 seeds in the full check (see DECISIONS, Phase 7).
- **Deferred from the Phase 7 review** (Phase 7 changed no game code but
  Kill Zone's level, so these wait for a phase that works on the game;
  none is a bug today). **Now planned** in the roadmap's "Elm
  groundwork" steps: the selected unit (Phase 9), stalled and the
  ability cooldowns (Phase 10), the wave number (Phase 11):
  - The status line and the defenders list (then in `Main`, now in `Hud`)
    work out wave facts
    from `Level.waves` themselves, with a different indexing from
    `Game.step` (review 4.3). A `Game.comingWave` and a `Game.Level`
    function for "first wave each tower kind appears in" would give one
    source. Natural to do in Phase 8, which reworks the HUD. **Done in
    Phase 8** (after its review): `Level.laterWave` and
    `Level.firstWaveOf`, used by `Game.step` and `Main` alike.
  - "Stalled" is a `Bool` beside `Status`; `Main` combines them by hand
    in two places (2.2). An `Assault Running | Assault Stalled` status
    would remove that. **Done in Phase 10's groundwork** (`Game.Progress`).
  - `Session.selectedUnit` can name a unit the level doesn't offer, and
    `SelectUnitType` isn't checked against the level (1.2, 2.3);
    `Game.deploy` refuses such a kind, so no rule breaks.
  - The wave number is a plain `Int` inside `Game` (2.1), guarded by the
    all-levels fuzz test's "the wave left 1 to the level's count" rather
    than by a type; `abilityCooldown` and a lookout's cooldown exist for
    kinds that never use them (2.4). **`abilityCooldown` done in Phase
    10's groundwork** (`Battle.AbilityState`: only catapults and priests
    have a timer). A lookout's `Standing` still has a cooldown it never
    uses; the wave number is Phase 11's.
  - Real games number units from 0, the test fixture from 1 (1.1); STATE
    now says so. Nothing depends on it.
  - The weekly sieges (200 units at a gate, hundreds waiting) are the
    heaviest load the simulation has seen; `spawnWaiting` rescans the
    field per waiting order each tick (7.7). Time a siege game when the
    tick's list-building is next touched.

## From the Phase 11 reviews

`docs/reviews/2026-12-25-phase11-campaign-depth.md` (no High findings) and
`-player.md` (won 18 of 19 from the screen only; lost The Gauntlet four
times, and opened 15–19 with the dev-only address). Fixed:

- STATE.md's stale lines; the won count could pass the number of levels;
  the wave fuzz levels have a reserve; The Watch's one-kind test tries a
  split; `touch.mjs` also plays Crossroads and The Last Keep.
- The HUD says what ends a wave and that budget carries over, gives each
  unit's HP, speed and keep damage, says how far and how much a priest
  heals, and shows the result at a victory. "Alive" is now "survived", and
  "How to play" explains waves and best results. `layout.mjs` checks the
  panel with every unit selected.

Open, for the owner:

- **The Gauntlet locks five levels** behind the hardest one for this
  player. Its text now gives the priest's reach, which is the lesson.
  *Answered 2026-12-26: the next level never opens after losses; you must
  win to advance.*
- **Breakers first, wait, then footmen** won five single-assault levels
  first try, each down one road. Nothing there makes waiting cost anything.
  The owner (2026-12-26): waiting is the strategy, but they want to hear what
  it could cost. *Partly answered 2026-12-26: Crossroads' gate is rebuilt
  15 s after it falls (DECISIONS, "Gates that are rebuilt"). On the other
  levels waiting still costs nothing.*
- **Catapults alone won Out of Reach** with 70 of 250 left. *Fixed
  2026-12-26: its keep went from 60 to 110 HP (DECISIONS, Phase 11).*
- **The player never needed Rally.**
- **Pointing at a tower's top did nothing**, because picking looked for the
  ground tile under the mouse. *Fixed 2026-12-26: a tower or gate is picked
  by any part of it (DECISIONS, Phase 11).*
- **"Budget left"** doesn't count units still queued at the victory, and a
  win in wave 1 never gets wave 2's money. Matters once renown pays from it
  (Phase 12).
- **Rings and towers overlap** in the last levels' second wave, and
  **winning looks flat** (Phase 13, Juice).

Not changed, with reasons:

- *Reserve tiles keyed by road name; ids kept both as key and value; best
  results beside the wins:* each is guarded and tested, and changing them
  now buys no behaviour.
- *Two tests expect exactly 20 and 0 wins:* their seeds are fixed, so they
  can't fail by chance, and loosening a test needs the owner's say.
- *An older tab drops saved best results:* only results, never wins, and
  only until that tab is reloaded.

## From the Phase 9 reviews

Independent review (`reviews/2026-12-13-phase9-ship-it.md`), deferred:

- **Two tabs can overwrite each other's saved progress** (7.2): each tab
  reads `localStorage` once at start and writes its whole list on each
  change, so a stale tab can write a shorter list over a longer one.
  Merging in `main.js` would undo a reset, so it was left; it sits beside
  "Saved progress lives in one browser".
- **GitHub Actions are pinned by tag, not commit SHA** (7.6), in a public
  repo whose deploy job can write Pages. Pinning to SHAs (and keeping them
  current) is the usual fix; left for the owner to decide.
- **`deploy-guard.mjs` reads lines, not YAML** (7.4). Since
  2026-12-26 it tells a job's own `if:` from a step's, and its tests break
  each rule in turn, but YAML written another way (a list over several
  lines) fails it rather than being understood. Parsing YAML would mean a
  dependency.
- **A won level's briefing is only a tooltip** on the list, which keyboard
  and screen-reader users usually don't get; and **keyboard focus falls to
  the page** when the focused button disappears (Start assault once the
  assault starts) (7.8). The next accessibility pass.
- **`Main.elm` is about 1,400 lines, two thirds view code** (7.10). A `Hud`
  and a `LevelSelect` module would leave `Main` as wiring: a candidate for
  Phase 10's Elm groundwork, with the "can't happen" `Maybe.withDefault
  False` in the between-waves status line (2.2) and the older notes on
  `Unit.abilityCooldown` and `Attacking { gate }` (2.5). **Done in Phase
  10's groundwork:** `Hud` and `LevelSelect` (Main was 847 lines then), and
  `abilityCooldown`. Still open: the between-waves line's
  `Maybe.withDefault False` (now in `Hud.statusText`). `Attacking { gate }`
  named a gate by its tile; it holds a `GateId` since Phase 11.

Player review (`reviews/2026-12-13-phase9-ship-it-player.md`): 14 of 15
won, 11 at the first try. For Phases 10 (wording, decisions in the
assault) and 11 (campaign depth):

- **Reinforcements was lost all three tries**, the keep at 55/120 each
  time. The player read "keep some budget" as keeping a lot: wave 1 was
  only the 4 sappers (60 kept), while the par army also sends 6 footmen in
  wave 1 (30 kept). The briefing doesn't say what wave 2 adds (120), and
  footmen outran the catapults sent "first" in wave 2. Briefing wording
  and maybe the balance; the owner's call. **Wording done in Phase 10:**
  the briefing says wave 2 brings three more archers and 120 more budget,
  and no longer says "keep some budget"; balance waits for the next
  player review (the owner's choice).
- **"Send X first" means deploy first, not arrive first:** faster units
  overtake (catapults, priests). Nothing on screen gives unit speeds.
- **Range rings vanish when the assault starts** (the owner's Phase 8
  choice: hover a tower in battle). The player didn't find the hover.
- **Which towers are "beside the road"** for sappers isn't visible.
- **Kill Zone's two lanes look like one road** where they run close.
- **A unit's description shows only once it is selected**, and **unit
  limits differ by level** with no word why.
- **Lessons not needed** (known, Phase 11): Two Roads' lane choice, and
  Shield Wall without shieldbearers. **Two Roads' lane choice is done
  in Phase 11:** its roads are uneven, and 24 footmen win on North but
  lose split or on South (`ParArmyTest`). Most briefings name the answer, so
  the first try wins.
- **Entering The Gauntlet's pairs is tedious** (eight unit switches).
- The blue counter badge is the dev server's Elm debugger (as in Phase 8);
  the hosted build has none.

## From the Phase 8 player review

`docs/reviews/2026-12-13-phase8-see-the-battle-player.md`: an agent played
from the screen only, at 1280×713, and won all 15 levels (14 first try,
Reinforcements on the second). Range rings, hover-in-battle, unit shapes
and health bars were all called out as working. Fixed in Phase 8: health
bars floated a tile above towers (now 0.15 m over the top, 0.12 m over a
unit), and the hover line pushed Pause and Restart down mid-battle (it is
now last in the panel). Open, each with the phase meant to take it:

- **Nothing says units can be sent during the assault**, and Boiling Oil
  and Reinforcements were only won by doing it (holding footmen back
  until the rams or catapults were spent). The planning line reads as
  if ordering ends at "Start assault". **The owner chose Phase 10** (its
  briefing work): add one line of guidance then, such as "You can keep
  sending units once it's under way." **Done in Phase 10:** the planning
  line ends "You can keep sending units once it's under way."
- **Restart kept the selected unit**; the player expected the first unit
  back and sent 15 scouts by mistake. **Done:** the owner chose to have
  Restart select the level's first unit again.
- **The queue's order is invisible** ("N ordered") though Kill Zone,
  Drawing Fire, Shield Wall and The Gauntlet depend on it, and Restart is
  the only undo. Phase 10 (decisions in the assault) or a HUD round. **Done in
  Phase 10:** the queue shows in order, as runs, each with a take-back
  button.
- **Lessons not enforced:** Shield Wall won with 4 rams and 12 footmen,
  no shieldbearers; Two Roads' lane choice doesn't matter (the same army
  wins either lane). Phase 11. **Two Roads is done in Phase 11** (uneven
  roads; the weaker road wins, the other or a split loses).
- **No visible oil pour**, and the gate and cauldrons hide units behind
  them. Phase 13 (juice).
- **The campaign's ending is a line of text** (Phase 9): "That was the
  last level: you have won every level." in the HUD, and "Every level
  won" on the list. No screen or celebration; Phase 13 (juice) could add
  one.
- **Text:** unit stats (HP, speed, damage) aren't shown; "within 2 m"
  means little without the ring; The Gatehouse's lanes are "Open" and
  "Gated" while its briefing says "the south road". Phase 10. **The lane
  names are done in Phase 10:** the briefing names Open and Gated.
- **Range rings spill past the board's edge** on some levels. Kept on
  purpose (DECISIONS): that is where the reach ends.
- **The blue counter badge** is the dev server's Elm debugger (see the
  Phase 7 note below).

## From the first player review (Phase 7)

`docs/reviews/2026-12-12-phase7-safety-net-player.md`: an agent played
from the screen only, won 13 of 15 levels. Each item names the phase
meant to take it; only Kill Zone was changed in Phase 7.

- **Kill Zone (level 4) stopped the player: lost 4 of 4** (best: keep at
  30/120). Footmen outran the rams, and with no health shown it couldn't
  tell why. Level 5 stays locked until Kill Zone is won, so a real player
  would be stuck at level 4. **Done:** the owner chose a retune (see
  DECISIONS, "Kill Zone retune"); the player's best army now wins 50 of
  50.
- **Reinforcements lost 4 of 4** (best: keep at 35). The briefing doesn't
  say wave 2 adds 120 budget; footmen outran the catapults; two new
  towers near the keep survived. Phase 10 (briefings), Phase 11.
- **Lessons that didn't land:** Two Roads (the same army wins on either
  lane), Shield Wall (rams and footmen won without shieldbearers), Tar
  Road and The Lookout (both played like Sappers' Road again). Phase 11
  (campaign depth); par-army tests only show the lesson's army wins, so
  add "the army without the idea loses" tests where a level exists to
  teach one (as CLAUDE.md already asks).
- **Readability:** at 1000×800 the board and the buttons don't fit
  together (the lower lane is off-screen); units show no health; unit
  speeds aren't stated; the gate looks like a ram; healing has no visible
  effect; the lookout's speed-up can't be seen, and nothing says you can
  hover. Phase 8 (fit the board, ranges, health bars), Phase 13
  (effects). **Done in Phase 8:** the board fits beside the HUD at
  1280×720 and up (the scripts' default 1000×800 is below that; use
  `WINDOW`), health bars, range rings (the lookout's shows its reach),
  and a gate no longer shares its look with the ram's new shape.
- **HUD:** "N ordered" doesn't show the queue's order and Restart is the
  only undo; The Gatehouse's briefing says "the south road" but the
  buttons say "Open" and "Gated". Phase 10 (briefings), Phase 8 (HUD).
- **The blue badge in every dev-server screenshot is Elm's debugger**,
  which `vite-plugin-elm` turns on in development. Production builds
  don't have it. Player reviews could turn it off for clearer
  screenshots, but that changes `vite.config.mjs`.
- **Method notes for the next player review:** a fresh browser each run
  loses progress, so the agent opened later levels with the dev-only
  `?level=` link; it also played "control" armies to test each lesson,
  which proved the most useful part.

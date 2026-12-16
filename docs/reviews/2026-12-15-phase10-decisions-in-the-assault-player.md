# Player review: Phase 10, decisions in the assault

Date: 2026-12-15. Played on the dev server (http://localhost:5173) in
headless Chrome on the GPU (1280 × 800 window), driven through the HUD's
buttons and mouse clicks on the board. I did not read the source code,
the docs, the tests or the git history. All I had was the screen and the
HUD text. Screenshots are in
[`2026-12-15-phase10-decisions-in-the-assault-player/`](2026-12-15-phase10-decisions-in-the-assault-player/).

I played most assaults at 2× speed. I used Pause to aim Rally.

**How far I got:** I won the first three levels in the campaign and then
lost Kill Zone four times. That left level 5 onwards locked
([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/campaign-stuck-at-kill-zone.png)).
To play the rest I opened each level directly with the dev server's
`?level=<name>` link, as `tools/README.md` describes. A real player
couldn't do that, so a real player would have stopped at Kill Zone.
Wins on levels opened this way aren't saved, which matches the README.

## 1. Level by level

| # | Level | Result | Tries | What I think it wanted me to learn |
|---|-------|--------|-------|------------------------------------|
| 1 | The Approach | Won | 1 | The basics: choose a unit, deploy it, start the assault. 10 footmen won easily. |
| 2 | Two Roads | Won | 1 | Choose a lane, and rams are tough. I used 4 rams and 8 footmen on South. The footmen ran ahead and all died in about 8 s (at 2×), and the 4 rams took the keep on their own ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/two-roads-footmen-gone-first.png)). |
| 3 | The Long Way | Won | 1 | The long road past fewer towers beats the short one. The briefing says this outright, so it was over as soon as I read it. |
| 4 | Kill Zone | **Lost** | 4 | Something about who walks in front. I never found the answer (see Stuck). |
| 5 | The Gatehouse | Won | 1 | Rams on the gated lane. 4 rams then 8 footmen, all Gated. |
| 6 | Drawing Fire | Won | 4 | Send footmen first, then scouts, and the scouts catch up and draw the arrows. The scout's description says almost exactly this. My win was 10 footmen then 10 scouts, all queued before starting, **with no Rally**. Both tries where I spent budget on Rally lost. |
| 7 | Shield Wall | **Lost** | 4 | Shieldbearers soak the fire while rams break the gate. I always broke the gate (once it was left at 11 HP), but my best keep damage was 30 of 60. |
| 8 | Sappers' Road | Won | 1 | Sappers tear down towers that stand beside the road. 2 shieldbearers, 4 sappers and 6 footmen won in about 10 s at 2×. |
| 9 | Out of Reach | Won | 1 | Catapults hit towers that sappers can't reach. 2 shieldbearers with 3 catapults wrecked all six towers by about 10 s; footmen sent afterwards walked in. |
| 10 | Heavy Bolts | Won | 1 | Ballistas punish tough units, so send many cheap ones. 20 footmen won with 9 still alive. |
| 11 | Boiling Oil | Won | 1 | Don't crowd at the gate: break it with rams alone, then send footmen. I waited until the HUD said "Gates: all broken" before deploying 12 footmen. |
| 12 | Tar Road | Won | 2 | Tar under archers. I took that as a hint to Rally across the tar, and it failed (0 damage). Catapults won on the second try, the same answer as Out of Reach. |
| 13 | The Lookout | Won | 1 | Kill the lookout first. 1 shieldbearer, 2 sappers and 13 footmen won. I can't tell whether the sappers actually went for the lookout first. |
| 14 | The Gauntlet | **Lost** | 4 | War priests heal the column while it walks a long road. My best try was 4 shieldbearers, 2 war priests and 10 footmen, which left the keep at 5 HP. |
| 15 | Reinforcements | Won | 2 | Plan for two waves: sappers for wave 1's roadside towers, catapults for wave 2's towers set back from the road. Catapults fired at the keep too, which I hadn't expected. |

Overall I won 12 of 15 levels. I lost Kill Zone, Shield Wall and The
Gauntlet.

## 2. Confusing

- **Is Rally ever worth it?** It is the phase's new choice, and on
  every level where I tried it, it made things worse. It costs 15
  budget, which is one and a half footmen. It affects only units within
  1.5 m of the click. In practice that caught 4 scouts on Drawing Fire
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-catches-few.png))
  and only one unit on Tar Road
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-rally-marks-one-unit.png)).
  The boost lasts 3 s. From the screen I couldn't tell what it would
  achieve: the towers still shoot the nearest unit, so a faster unit is
  still in range, just for less time. Nothing in the HUD tells me
  whether a rally helped (no "saved N units", and no shorter list of
  dead). I won Drawing Fire, where Rally first appears, only after I
  stopped using it. Tar Road reads as if it was made for Rally ("walking
  through takes twice the arrows"), but catapults beat it and Rally
  didn't.
- **Rally on an empty road still takes the money.** On Drawing Fire my
  army died while I was aiming. I clicked the road anyway. The budget
  went from 30 to 15, nobody was hurried, and the game gave no warning
  ([before](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-on-empty-road.png),
  [after](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-cooldown-frozen.png)).
- **Rally's cooldown freezes when the field is empty.** After that
  wasted rally, the button read "Rally (ready in 5 s)". Eight seconds
  later it still did, because nothing was on the field so the clock
  didn't run. That's harmless, but it looks stuck
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-cooldown-frozen.png)).
- **Units hide behind towers.** On Tar Road the front of the column, and
  later the last survivors, were drawn behind the front-left and
  front-middle towers, so I couldn't see who was on the tar or aim a
  rally at them
  ([1](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-units-hidden-behind-tower.png),
  [2](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-survivors-hidden.png)).
  Aiming is the one moment in this phase where you need to see units
  exactly.
- **Units pile up in one spot at gates.** On Shield Wall everyone stood
  on the same tile at the gate. I couldn't tell whether my shieldbearers
  were still alive or where the rams were
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/shield-wall-pile-at-gate.png)).
- **How fast is each unit?** The queue sends units in the order I listed
  them, which is a real decision now. But the HUD says only "quick",
  "slow" or "fast". Whether a war priest keeps pace with footmen, or a
  shieldbearer with rams, decides whether escorting works at all, and I
  had to guess. On The Gauntlet, interleaving priests with footmen
  strung the column out with priests alone at the front
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/gauntlet-march.png)).
- **Does a catapult hit the keep?** Its description says "towers and
  gates". On Reinforcements two catapults took the keep from 55 to 15
  with no footmen, which surprised me. If that's intended, the
  description should say so.
- **Restart keeps 2× speed.** After Restart the next assault started at
  2× without my asking. That isn't a problem in itself, but I noticed
  it.
- A blue box with a running number sits in the bottom-right corner on
  every screen (for example
  [here](2026-12-15-phase10-decisions-in-the-assault-player/approach-assault.png)).
  It looks like a developer tool, not part of the game.

## 3. Obvious

- The queue and take-back buttons
  ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/queue-with-take-back.png)).
  "Queue: 3 × Footman −, 2 × Scout −, 1 × Footman −" is clear. Each −
  takes back one unit and refunds it. When I emptied the scout run, the
  two footman runs joined into "4 × Footman". During the assault the
  queue shows units still waiting to enter, and − refunds those too
  (budget 10 → 20). The buttons have proper labels ("Take back one
  Footman"). This is the best part of the phase.
- Rally's flow: the button changes to "Cancel rally", the HUD says
  "Click the board where your units should rally", a blue ring shows the
  reach under the cursor, hurried units get a blue mark, and the button
  then counts down "ready in N s". During planning it is greyed out and
  says "Use it once the assault is under way". It also works while
  paused, which is what made aiming possible for me.
- Briefings describe the threat, and the unit descriptions mostly name
  the answer: sappers for roadside towers, catapults for towers out of
  reach, scouts after footmen, rams for gates. Levels 5, 8, 9, 10, 11, 13
  and 15 were each won on the first try by matching the new unit to the
  new threat.
- Unit limits show on the buttons ("Ram (cost 30, 4 left)").
- Pause / Resume, Speed up / Slow down, and the wave flow ("Wave 1 is
  over and new towers stand. Send units for wave 2, then start it.")
  were all clear.

## 4. Dull

- **Heavy Bolts:** 20 footmen, one click, won in under 8 s at 2× with 9
  alive. There was no decision to make.
- **The Long Way:** the briefing names the answer.
- **Out of Reach and Tar Road share an answer:** shieldbearers and
  catapults, then footmen. Once I knew it from Out of Reach, Tar Road
  had nothing new except a Rally that didn't help.
- **Rally as a whole:** I won 12 levels and never used it in a win. On
  the levels I won, choosing whether to rally didn't matter, or not
  rallying was better.
- On most won levels everything was decided before "Start assault".
  Apart from Boiling Oil (waiting for the gate to fall before sending
  footmen) and Reinforcements, I never had to decide anything during the
  assault. For a phase called "decisions in the assault", that's the
  main gap I felt.

## 5. Stuck

- **Kill Zone (stuck, and it blocks the campaign).** The briefing:
  "whatever walks in front takes the arrows". The budget is 240, with up
  to 20 footmen and 5 rams. What I tried:
  1. 5 rams first, then 9 footmen 5 s later (at 2×), all North. The
     keep was left at **10 HP**, my closest
     ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/kill-zone-closest-loss.png)).
  2. 5 rams North and 9 footmen South, queued together. Keep at 80: the
     footmen ran ahead and died.
  3. 5 rams first, then 9 footmen about 9 s later. Keep at 120: the
     rams died alone in the zone, then the footmen.
  4. 9 footmen first, then 5 rams. Keep at 120: the footmen died first,
     then the rams
     ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/kill-zone-footmen-first.png)).

  I don't know what "in front" was asking for. It might mean a tough
  unit up front with the cheap ones tucked behind. But rams are slow and
  footmen quick, so the footmen always overtake, and I found no way to
  hold them back except timing my deploys by hand. Rally isn't offered
  here. A new player would stop at this point.
- **Shield Wall.** 500 HP gate, 4 towers, budget 240. What I tried:
  1. 3 shieldbearers, 4 rams, 6 footmen. The gate broke and the keep
     was left at 30 of 60.
  2. 2 shieldbearers, 3 rams, 9 footmen. Everyone died with the gate at
     157.
  3. 2 shieldbearers, 4 rams, 6 footmen. Everyone died with the gate at
     11.
  4. 5 shieldbearers, 4 rams, 2 footmen. The gate broke, but nobody was
     left to reach the keep, which took 0 damage
     ([screenshot](2026-12-15-phase10-decisions-in-the-assault-player/shield-wall-gate-broken-nobody-left.png)).

  I planned to Rally the survivors through once the gate broke. Each
  time, nobody was left to rally.
- **The Gauntlet.** 7 archers, budget 240, with footmen, shieldbearers
  and war priests. What I tried:
  1. 2 shieldbearers, 2 priests, 14 footmen. Keep left at 30.
  2. 4 priests, each followed by 3 footmen. Keep left at 60.
  3. Shieldbearers and priests alternated (4 shieldbearers, 2 priests),
     then 10 footmen. Keep left at **5**.
  4. The same with 5 shieldbearers and 8 footmen. Keep left at 10.

  I couldn't see whether the priests were healing anyone. There are no
  heal numbers or heal effect I could pick out at 2× speed, so I
  couldn't tell what to change.

## 6. Screenshots

All are in
[`2026-12-15-phase10-decisions-in-the-assault-player/`](2026-12-15-phase10-decisions-in-the-assault-player/):

- [campaign-stuck-at-kill-zone.png](2026-12-15-phase10-decisions-in-the-assault-player/campaign-stuck-at-kill-zone.png): 3 of 15 won, everything after Kill Zone locked
- [kill-zone-closest-loss.png](2026-12-15-phase10-decisions-in-the-assault-player/kill-zone-closest-loss.png): defeat with the keep at 10 HP
- [kill-zone-footmen-first.png](2026-12-15-phase10-decisions-in-the-assault-player/kill-zone-footmen-first.png): footmen gone, rams walking in alone
- [drawing-fire-rally-on-empty-road.png](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-on-empty-road.png): aiming Rally with no units on the field
- [drawing-fire-rally-cooldown-frozen.png](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-cooldown-frozen.png): 15 spent and "ready in 5 s" that never counts down
- [drawing-fire-rally-catches-few.png](2026-12-15-phase10-decisions-in-the-assault-player/drawing-fire-rally-catches-few.png): one rally marks 4 scouts
- [tar-road-rally-marks-one-unit.png](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-rally-marks-one-unit.png): one rally marks one unit
- [tar-road-units-hidden-behind-tower.png](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-units-hidden-behind-tower.png) and [tar-road-survivors-hidden.png](2026-12-15-phase10-decisions-in-the-assault-player/tar-road-survivors-hidden.png): units drawn behind towers
- [shield-wall-pile-at-gate.png](2026-12-15-phase10-decisions-in-the-assault-player/shield-wall-pile-at-gate.png): everyone on one tile at the gate
- [shield-wall-gate-broken-nobody-left.png](2026-12-15-phase10-decisions-in-the-assault-player/shield-wall-gate-broken-nobody-left.png): gate broken, army gone, keep at full HP
- [gauntlet-march.png](2026-12-15-phase10-decisions-in-the-assault-player/gauntlet-march.png): the column strung out, priests (white) not with the footmen
- [two-roads-footmen-gone-first.png](2026-12-15-phase10-decisions-in-the-assault-player/two-roads-footmen-gone-first.png): footmen dead, the rams win alone
- [queue-with-take-back.png](2026-12-15-phase10-decisions-in-the-assault-player/queue-with-take-back.png): the queue with its − buttons (works well)
- [approach-assault.png](2026-12-15-phase10-decisions-in-the-assault-player/approach-assault.png): the blue counter box in the bottom-right corner

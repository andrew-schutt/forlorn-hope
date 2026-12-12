# Player review: Phase 7 (safety net), 2026-12-12

A first-time player's notes. I saw only the screen: the level list, the
briefing line, the HUD text and buttons, and the 3D board. I didn't read
the source, docs, tests or git history. I drove headless Chrome (GPU
renderer, 1000×800 window) with a small step runner built on
`tools/browser/cdp.mjs`, clicking the HUD's real buttons and taking
screenshots part-way through each assault. I didn't open `par-armies.json`
or the scenario scripts, because they contain the answers. Screenshots are
in [`2026-12-12-phase7-safety-net-player/`](2026-12-12-phase7-safety-net-player/).

**How I reached each level.** Every run starts with a fresh browser, so
campaign progress doesn't carry over between runs. I played The Approach
from the level list and followed "Next level: Two Roads" from its victory
screen. Every later level I opened with the dev server's `?level=<name>`
link. **A real player would have been stuck at Kill Zone (level 4)**: I
lost it four times, and level 5 stays locked until it's won. I played
levels 5–15 anyway so this review covers them.

"Tries" counts real attempts to win (at most 4: the first try plus 3
retries). After most wins I also played one "control" army, the obvious
army without the level's new idea, to see whether the lesson is actually
needed. Controls aren't counted as tries.

## 1. Per level

| # | Level | Result | Tries | Winning army (or best try) |
|---|-------|--------|-------|---------------------------|
| 1 | The Approach | Won | 1 | 10 footmen. 3 left standing |
| 2 | Two Roads | Won | 1 | 4 rams, then 8 footmen, North. 0 left: the last hit took the keep |
| 3 | The Long Way | Won | 1 | 4 rams + 8 footmen on Long. 1 left |
| 4 | Kill Zone | **Lost** | 4 | Best: 5 rams, then 9 footmen. Keep at 30/120 |
| 5 | The Gatehouse | Won | 1 | 4 rams + 8 footmen on Gated |
| 6 | Drawing Fire | Won | 1 | 10 footmen, then 10 scouts |
| 7 | Shield Wall | Won | 1 | 4 rams, then 6 shieldbearers |
| 8 | Sappers' Road | Won | 1 | 4 sappers, then 10 footmen |
| 9 | Out of Reach | Won | 1 | 3 catapults, then 11 footmen |
| 10 | Heavy Bolts | Won | 1 | 20 footmen. 9 left: very comfortable |
| 11 | Boiling Oil | Won | 2 | 4 rams, then 6 shieldbearers |
| 12 | Tar Road | Won | 1 | 4 sappers, then 10 footmen |
| 13 | The Lookout | Won | 2 | 4 sappers, then 10 footmen |
| 14 | The Gauntlet | Won | 1 | (shieldbearer, war priest) ×4, then 4 footmen |
| 15 | Reinforcements | **Lost** | 4 | Best: wave 1, 4 sappers; wave 2, 4 catapults. Keep at 35/120 |

What I thought each level wanted me to learn, and whether it made me
learn it:

1. **The Approach.** How to order and start an assault. Nothing to
   decide.
2. **Two Roads.** "Choose where to strike." But the same army also won on
   the South lane, so the choice didn't matter for me
   ([03](2026-12-12-phase7-safety-net-player/03-two-roads-south-also-wins.png)).
3. **The Long Way.** A longer road past fewer towers beats a short road
   past many. This one landed: the same army lost on Short (keep at 40)
   and won on Long.
4. **Kill Zone.** "Send something that can take a beating": rams. I
   couldn't make it work (see Stuck).
5. **The Gatehouse.** Rams break gates, and footmen can't. It landed:
   20 footmen got the gate to 214/500 and died, and the same 4 rams + 8
   footmen lost on the Open lane without touching the keep.
6. **Drawing Fire.** Order matters: scouts sent after the footmen catch
   up and soak the arrows. It landed clearly. Scouts first lost, and
   15 footmen alone lost.
7. **Shield Wall.** Shieldbearers pull fire away from rams at the gate.
   It didn't land: 4 rams + 12 footmen also won, with no shieldbearers
   ([08](2026-12-12-phase7-safety-net-player/08-shield-wall-won-without-shieldbearers.png)).
8. **Sappers' Road.** Sappers tear down towers beside the road. It
   landed: 20 footmen lost without denting the keep. The rubble left
   where a tower stood is great feedback.
9. **Out of Reach.** Catapults for towers set back from the road. It
   landed: 25 footmen lost without denting the keep.
10. **Heavy Bolts.** Against ballistas, numbers beat hit points. It
    landed: 6 rams + 2 footmen lost (keep at 70), and 20 footmen won with
    9 to spare.
11. **Boiling Oil.** Don't crowd the gate. I lost with 4 rams + 12
    footmen (keep at 10) and won with 4 rams + 6 shieldbearers: fewer
    bodies at the gate. That fits the briefing, but I worked it out by
    swapping units, not from anything on screen.
12. **Tar Road.** Clear the towers before walking through the tar.
    It played exactly like Sappers' Road with tar added. The tar never
    changed my plan.
13. **The Lookout.** Kill the lookout first. Two sappers did kill it
    ([09](2026-12-12-phase7-safety-net-player/09-lookout-down-still-lost.png))
    and I still lost. Four sappers (which also take the archers by the
    road) won. So what won it was "clear the road towers", the Sappers'
    Road lesson again, more than the lookout.
14. **The Gauntlet.** Pair a war priest with each shieldbearer. It
    landed: 24 footmen lost without denting the keep, and 8 shieldbearers
    + 8 footmen lost at 20. Priest pairs won easily.
15. **Reinforcements.** Plan across two waves: spend some budget now and
    keep some for later. I never won it (see Stuck).

## 2. Confusing

- **I couldn't see the board and the buttons at the same time.** In a
  1000×800 window the HUD takes the top ~370 px. On every level with two
  lanes, the lower lane is off-screen until you scroll, and scrolling
  pushes the unit and lane buttons off the top
  ([01](2026-12-12-phase7-safety-net-player/01-board-cut-off.png),
  [02](2026-12-12-phase7-safety-net-player/02-board-scrolled-buttons-gone.png)).
  On Two Roads I chose a lane before I'd seen the South road at all.
- **No unit health on screen.** I couldn't tell how hurt a ram was, so
  I couldn't tell why Kill Zone failed. Units seem to turn darker red as
  they're hurt
  ([09](2026-12-12-phase7-safety-net-player/09-lookout-down-still-lost.png)),
  but it's too subtle to read. The keep and gates show HP in the HUD;
  units show nothing.
- **Unit speeds aren't stated, but they decide fights.** Footmen outran
  rams on Kill Zone
  ([04](2026-12-12-phase7-safety-net-player/04-kill-zone-footmen-outrun-rams.png))
  and outran catapults on Reinforcements
  ([13](2026-12-12-phase7-safety-net-player/13-reinforcements-footmen-outrun-catapults.png)),
  so my "escort" died alone. Only the descriptions hint at it ("Quick",
  "Slow and tough", "Fast and fragile").
- **The order queue is invisible.** The HUD says "20 ordered" and
  nothing else
  ([07](2026-12-12-phase7-safety-net-player/07-order-queue-not-shown.png)).
  Order is the whole lesson of Drawing Fire and Shield Wall, yet I
  couldn't check mine or undo one mis-click except with Restart.
- **Reinforcements' budget.** The briefing says "keep some budget", but
  not that wave 2 adds money. My budget went from 85 to 205 at the break
  (+120)
  ([12](2026-12-12-phase7-safety-net-player/12-reinforcements-budget-jump.png)).
  Without knowing that, I couldn't plan the split.
- **The lookout's 25% is invisible during play.** The lookout sitting
  there and the lookout as rubble look the same from the archers' side.
  The hover line explains it well ("speeding up 3 towers, outlined in
  white",
  [10](2026-12-12-phase7-safety-net-player/10-lookout-hover-explains.png)),
  but I only found it because tools/README.md mentions hovering. Nothing
  on screen says you can hover. "Within 2 m" also means nothing on a
  board of tiles; "within 2 tiles" would.
- **Gate and ram look alike.** Both are brown boxes
  ([06](2026-12-12-phase7-safety-net-player/06-gate-looks-like-a-ram.png)).
- **Lane names don't match the briefing.** The Gatehouse briefing says
  "the south road", but the buttons say "Open" and "Gated".
- **Healing has no visible effect.** On The Gauntlet the priests (white
  boxes) work, but I couldn't see anything happen
  ([11](2026-12-12-phase7-safety-net-player/11-gauntlet-healing-invisible.png)).
- A blue badge with a climbing number sits at the bottom right in every
  screenshot. I assume it's a dev-server overlay, but a player would
  wonder what it counts.

## 3. Obvious

- The level list: each level's one-line briefing names the new idea,
  and locked levels say why they're locked.
- Planning, then assault: "pick a unit, send it to a lane, then start
  the assault" is clear, and the buttons are labelled with costs and
  limits ("Ram (cost 30, 4 left)").
- The HUD's descriptions of units and defenders are short and useful.
  The ballista's "shoots the unit with the most HP; each hit takes half
  its max HP" told me exactly what to do.
- Win, loss and wave-break messages are plain: "Victory! The keep has
  fallen.", "Defeat: the assault is spent and the keep still stands.",
  "Wave 1 is over and new towers stand. Send units for wave 2, then
  start it."
- Rubble where a tower fell. I could read a sapper or catapult run at a
  glance.
- Pause and 2× speed are where you'd expect them.

## 4. Dull

- **The Approach** has no decision. That's fine for a tutorial, but it's
  over in about 9 seconds.
- **Two Roads**: both lanes won with the same army, so "choose where to
  strike" was not a real choice.
- **Shield Wall**: the shieldbearer wasn't needed. Rams and footmen won.
- **Tar Road** and **The Lookout** both played as Sappers' Road again:
  send sappers first, then footmen. The tar and the lookout didn't
  change what I did.
- **Heavy Bolts** was the easiest win (9 units left). It made its point,
  but with no tension.
- Assaults are short (5–15 s at 1×) and I mostly just watched. After
  pressing Start there's nothing to do but Pause or Restart. Losing meant
  re-entering the whole army by hand, one click per unit.

## 5. Stuck

**Kill Zone (lost 4 of 4).** 240 budget, at most 5 rams, both roads
merge into six archers.

1. 5 rams then 9 footmen, North: keep at 30. My best try.
2. 9 footmen then 5 rams: keep untouched. The footmen ran ahead and died,
   then the rams walked in alone.
3. Rams North and footmen South (the longer road), hoping they'd arrive
   together: keep untouched. The footmen still got there first
   ([04](2026-12-12-phase7-safety-net-player/04-kill-zone-footmen-outrun-rams.png)).
4. Rams and footmen interleaved: keep untouched
   ([05](2026-12-12-phase7-safety-net-player/05-kill-zone-defeat.png)).

I never learned what "something that can take a beating" was supposed
to be, beyond the rams I'd already used. Without unit HP on screen I
couldn't tell whether the rams nearly made it or died early. A real
player stops here, because The Gatehouse and everything after it stay
locked. This is the most important finding in this review: level 4 is
far harder than levels 1–3 and 5–10 felt.

**Reinforcements (lost 4 of 4).** 160 budget, then +120 at the wave
break.

1. Wave 1: 3 sappers (two towers fell). Wave 2: 2 sappers, 2 catapults,
   6 footmen. Keep at 80. The footmen overtook the catapults and walked
   into the new towers
   ([13](2026-12-12-phase7-safety-net-player/13-reinforcements-footmen-outrun-catapults.png)).
2. Wave 1: 4 sappers (all four road towers fell, keep 115). Wave 2:
   3 catapults then 4 footmen. Keep at 55. One new tower fell; the two
   by the keep survived
   ([15](2026-12-12-phase7-safety-net-player/15-reinforcements-two-towers-left.png)).
3. Same wave 1. Wave 2: 4 catapults. Keep at 35, my best. The same two
   towers by the keep survived
   ([14](2026-12-12-phase7-safety-net-player/14-reinforcements-all-catapults.png)).
4. Same wave 1. Wave 2: 3 catapults and 2 shieldbearers behind them.
   Keep at 45.

I couldn't work out how to deal with the two new towers near the keep.
With four sappers in wave 1, wave 2 has 180, enough for four catapults
and nothing else. I never tried keeping more money back by sending fewer
sappers in wave 1, because the screen gave me no reason to think the
wave 2 top-up depends on what I spend. If it doesn't, the plan can't be
worked out from the screen.

## Screenshots

| File | Shows |
|------|-------|
| [01-board-cut-off.png](2026-12-12-phase7-safety-net-player/01-board-cut-off.png) | Two Roads at the top of the page: South lane off-screen |
| [02-board-scrolled-buttons-gone.png](2026-12-12-phase7-safety-net-player/02-board-scrolled-buttons-gone.png) | Scrolled to see the board: unit and lane buttons gone |
| [03-two-roads-south-also-wins.png](2026-12-12-phase7-safety-net-player/03-two-roads-south-also-wins.png) | Two Roads won on the other lane too |
| [04-kill-zone-footmen-outrun-rams.png](2026-12-12-phase7-safety-net-player/04-kill-zone-footmen-outrun-rams.png) | Kill Zone: footmen from the far road still ahead of the rams |
| [05-kill-zone-defeat.png](2026-12-12-phase7-safety-net-player/05-kill-zone-defeat.png) | Kill Zone, fourth defeat |
| [06-gate-looks-like-a-ram.png](2026-12-12-phase7-safety-net-player/06-gate-looks-like-a-ram.png) | The Gatehouse: the gate is a brown box like a ram |
| [07-order-queue-not-shown.png](2026-12-12-phase7-safety-net-player/07-order-queue-not-shown.png) | Drawing Fire planning: "20 ordered", order not shown |
| [08-shield-wall-won-without-shieldbearers.png](2026-12-12-phase7-safety-net-player/08-shield-wall-won-without-shieldbearers.png) | Shield Wall won with rams and footmen only |
| [09-lookout-down-still-lost.png](2026-12-12-phase7-safety-net-player/09-lookout-down-still-lost.png) | Lookout is rubble; this attack still lost |
| [10-lookout-hover-explains.png](2026-12-12-phase7-safety-net-player/10-lookout-hover-explains.png) | The hover line that explains the lookout |
| [11-gauntlet-healing-invisible.png](2026-12-12-phase7-safety-net-player/11-gauntlet-healing-invisible.png) | The Gauntlet: priests at work, no visible healing |
| [12-reinforcements-budget-jump.png](2026-12-12-phase7-safety-net-player/12-reinforcements-budget-jump.png) | Wave break: budget jumped to 205 |
| [13-reinforcements-footmen-outrun-catapults.png](2026-12-12-phase7-safety-net-player/13-reinforcements-footmen-outrun-catapults.png) | Footmen ahead of the catapults |
| [14-reinforcements-all-catapults.png](2026-12-12-phase7-safety-net-player/14-reinforcements-all-catapults.png) | Four catapults; two towers near the keep left |
| [15-reinforcements-two-towers-left.png](2026-12-12-phase7-safety-net-player/15-reinforcements-two-towers-left.png) | Three catapults and footmen; same two towers left |

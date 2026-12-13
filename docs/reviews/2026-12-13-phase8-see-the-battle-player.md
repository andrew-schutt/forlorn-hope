# Player review: Phase 8, see the battle (2026-12-13)

I played the game cold, through the screen only. I didn't read any source, docs,
tests or git history. I drove headless Chrome (GPU rendering, a 1280×713
window) over the DevTools protocol. I clicked the HUD's real buttons, and once
clicked a lane on the board. I read the HUD text and looked at screenshots
taken during play. I started at the level select with a fresh profile, so
every level after The Approach began locked, and I unlocked each one by
winning the level before it.

Screenshots are in `2026-12-13-phase8-see-the-battle-player/`.

## 1. Per level

"Tries" counts the attempts before the first win. After most wins I also
played one or two **control** armies, to see whether the level's lesson was
needed. Those don't count as tries.

| # | Level | Result | Tries | What I think it wanted me to learn | Control armies |
|---|-------|--------|-------|------------------------------------|----------------|
| 1 | The Approach | Won | 1 | How to deploy and start. | none |
| 2 | Two Roads | Won | 1 | "Choose where to strike". What it actually teaches is to put everything on one lane. | All on South also won. Split 10/10 footmen lost. |
| 3 | The Long Way | Won | 1 | The long road with fewer towers beats the short road. | The same army on Short lost. |
| 4 | Kill Zone | Won | 1 | Tough units (rams) go in front. | Footmen first, then rams, lost with the keep untouched. |
| 5 | The Gatehouse | Won | 1 | Rams break gates. Take the gated road with fewer towers. | The same army on Open lost. 20 footmen on Gated lost (gate at 160/500). |
| 6 | Drawing Fire | Won | 1 | Scouts sent after footmen soak up arrows. | 15 footmen lost. |
| 7 | Shield Wall | Won | 1 | Shieldbearers behind rams take the arrows at the gate. | **4 rams and 12 footmen, with no shieldbearers, also won.** |
| 8 | Sappers' Road | Won | 1 | Sappers tear down towers that stand beside the road. | 20 footmen lost. |
| 9 | Out of Reach | Won | 1 | Catapults outrange towers that stand back from the road. | none |
| 10 | Heavy Bolts | Won | 1 | Against ballistas, bring many cheap units, not rams. | 6 rams and 2 footmen lost. 20 footmen won easily, with 9 left. |
| 11 | Boiling Oil | Won | 1 | Let rams break the gate, then send footmen in small groups. | Rams and 12 footmen all at once lost (keep at 10). |
| 12 | Tar Road | Won | 1 | Sappers first, so nobody gets slowed under live towers. | 20 footmen lost. |
| 13 | The Lookout | Won | 1 | Knock out the lookout first. | 20 footmen lost without touching the keep. |
| 14 | The Gauntlet | Won | 1 | Shieldbearer and war priest pairs. | 12 shieldbearers lost. 24 footmen lost. |
| 15 | Reinforcements | Won | 2 | Clear the road in wave 1, keep budget, then use catapults in wave 2. | see below |

**Armies that won:**

- **The Approach:** 10 footmen.
- **Two Roads:** 4 rams, then 8 footmen, all on North.
- **The Long Way:** 4 rams and 8 footmen on Long.
- **Kill Zone:** 5 rams, then 9 footmen.
- **The Gatehouse:** 4 rams and 8 footmen on Gated.
- **Drawing Fire:** 10 footmen, then 10 scouts.
- **Shield Wall:** 4 rams, 4 shieldbearers, then 4 footmen.
- **Sappers' Road:** 4 sappers and 10 footmen.
- **Out of Reach:** 3 catapults, 11 footmen and 1 scout.
- **Heavy Bolts:** 20 footmen.
- **Boiling Oil:** 4 rams, then 12 footmen sent in the middle of the assault, after the rams were spent.
- **Tar Road:** 4 sappers and 10 footmen.
- **The Lookout:** 2 sappers and 15 footmen.
- **The Gauntlet:** 4 pairs of shieldbearer then priest, then 4 footmen.
- **Reinforcements:** wave 1 was 4 sappers. In wave 2 I started 2 catapults alone, then sent 9 footmen about 18 s later.

**Reinforcements, try 1 (lost):** wave 1 was 4 sappers. The wave ended
about 12 s after it began, with the budget going from 60 to 180. Wave 2 was
2 catapults, then 9 footmen. It lost with the keep at 40. The footmen walked
past the slow catapults and reached the new towers first (screenshot 08).

**Try 2 (won):** I started wave 2 with only the catapults. Once they had
nearly cleared the three new towers, I sent the footmen in the middle of the
wave (screenshot 09).

**Overall:** I won all 15 levels. Only one needed a second try. Every level's
lesson except Shield Wall's held up: the obvious wrong army lost.

## 2. Confusing

- **You can deploy during the assault, but nothing says so.** The planning
  line says "pick a unit, send it to a lane ..., then start the assault". The
  first level's briefing says the same. Both read as if deploying stops once
  the assault begins. I found otherwise by accident on Boiling Oil:
  - With Ram selected, Deploy stayed greyed out because no rams were left.
  - When I selected Footman, Deploy came back mid-assault.

  Two of the last levels effectively need this:
  - On Boiling Oil, "keep the crowd small" has no other control. Everything at
    once lost (screenshot 07).
  - On Reinforcements, "send catapults first" didn't keep the footmen behind
    them (screenshots 08 and 09).

  A player who never finds this will think Boiling Oil's advice can't be
  followed.
- **"Send catapults first" doesn't mean what it says.** On Reinforcements,
  footmen queued after the catapults overtook them and walked into the towers
  first (screenshot 08). On Out of Reach the same order worked, so I can't
  tell when it holds.
- **The order of the queue is invisible.** Kill Zone, Drawing Fire, Shield
  Wall, the Gauntlet and others all depend on the order you deploy in. Kill
  Zone with the order reversed lost with the keep untouched (screenshot 03).
  But the HUD only says "14 ordered". If you mis-click, you can't see it or
  undo one unit. The only fix is Restart.
- **Restart keeps the last unit you selected.** On Drawing Fire I restarted
  and clicked Deploy 15 times expecting footmen, and got 15 scouts.
  - This ended in the stalled state: "Your units are spent and the keep still
    stands. Send more, or restart.", with budget 75 (screenshot 05).
  - The highlight was there, but every level opens with Footman selected, so
    I expected Restart to do the same.
- **Lanes don't match their briefings.** On The Gatehouse the briefing says
  "a gate bars the south road", but the buttons say "Open lane" and "Gated
  lane". Once I saw the board that was fine.
  - On Two Roads, nothing on the board says which road is "North" and which
    is "South".
  - Hovering a road tile highlights it but doesn't name the lane.
- **"Within 2 m" (Lookout tower).** Nothing on the board shows a metre. The
  yellow ring around the lookout answers the question, so the text could
  point to the ring instead (screenshot 14).
- **Cauldrons' oil isn't visible.** On Boiling Oil, units at the gate died,
  10 on the field dropping to 6 in about a second, with nothing to see. There
  was no pour, splash or flash (screenshot 06). The gate and cauldrons also
  hide the units fighting behind them, so "the crowd is getting boiled" is
  something I worked out from the field count, not something I saw.
- **"8 on the field" while I could see fewer.** Units on the same road square
  overlap, so the count and the picture often disagree (Out of Reach,
  screenshot 10).
- **Unit stats are absent.** Each unit has a one-line description. No hit
  points, speed or damage are given, so "how many rams break a 500 HP gate"
  was guesswork. The tower hover line gives tower HP ("Archer tower
  (100/100 HP)") but no unit equivalent.
- **No ending.** Winning the last level shows the same "Victory!" with no
  next step and no campaign-complete message (screenshot 13). The level list
  just says "Won" next to each name.
- **A blue badge with a growing number in the bottom-right corner**
  (screenshots throughout). I don't know what it is. It's probably a dev
  overlay, but a player would wonder.

## 3. Obvious

- The flow: pick a unit, deploy, Start assault, Victory or Defeat, then "Next
  level". I never had to guess what to click next.
- **Range rings while planning (new this phase).** They are the single most
  useful thing on screen. With them it was easy to count towers along each
  road on The Long Way, The Gatehouse and Kill Zone, and to see that Heavy
  Bolts' ballistas cover the whole road.
- **Hovering a tower in battle (new).** It shows just that tower's ring, a
  yellow outline, and an HP line in the HUD (screenshot 11). It's clear and
  quick.
- **Unit shapes (new).** I could tell these apart at a glance, even small:
  - rams: long brown boxes
  - shieldbearers: grey with a blue shield
  - war priests: white with a gold staff
  - sappers: green
  - catapults: wheeled frames
  - footmen: red
  - scouts: small grey

  That's how I checked the Gauntlet's shieldbearer-then-priest order in a
  screenshot.
- **Health bars (new).** They appear only on hurt units, towers and gates,
  which keeps the board clean. Arrows show as small yellow dots, enough to see
  who is shooting.
- **Rubble.** It marks where a tower stood, so after Reinforcements' wave 1 I
  could see what the sappers had done before planning wave 2.
- **Briefings.** They are short and each one names the counter. The Defenders
  list says what each new tower does. The unit description changes as you
  select each unit.
- Pause, Resume and "Speed up (2×)" do what they say. You can deploy while
  paused.

## 4. Dull

- **Shield Wall doesn't need shieldbearers.** 4 rams and 12 footmen won
  outright (screenshot 04). It's the one level where the new unit was
  optional, so the lesson in the briefing isn't enforced.
- **Two Roads' choice doesn't matter.** Both lanes win with the same army
  (screenshot 02). Only splitting loses (screenshot 01). The briefing promises
  a choice of where to strike. What it teaches is "don't split", which isn't
  said.
- **Kill Zone's two roads join before the towers,** so the lane buttons are a
  non-choice there.
- **Heavy Bolts was the easiest level in the back half.** 20 footmen (the
  first thing anyone would try after "bring numbers") won with 9 standing.
- **Most levels were won on the first army I built from the briefing.** The
  briefings name the answer ("send sappers first", "send catapults first",
  "send a war priest right behind each shieldbearer"). That made the campaign
  a reading exercise rather than a puzzle. Only Boiling Oil and Reinforcements
  made me think. Both needed the mid-assault deploy that nothing mentions.
- Each assault is 15–30 s of watching. With no decisions once it starts
  (unless you know about mid-assault deploys), 2× speed felt like the right
  default after the first few levels.

## 5. Stuck

- **Boiling Oil (not quite stuck).** "Keep the crowd small" looked
  impossible: you can't set spacing or timing, and everything at once lost
  with the keep at 10 (screenshot 07). I only found the answer because Deploy
  lit up mid-assault after I changed the selected unit. Until then I was
  going to try fewer footmen, or scouts as a thinner crowd.
- **Reinforcements, try 1.** I followed the briefing:
  - wave 1 was sappers, and I kept budget
  - wave 2 was catapults first, then footmen

  I lost because the footmen overtook the catapults (screenshot 08). The fix
  was to start the wave with only catapults and add footmen once the towers
  were nearly down (screenshot 09). That uses the same undocumented
  mid-assault deploy.

## 6. Smaller visual notes

- **Health bars float above and behind what they belong to.** A hurt tower's
  bar on Out of Reach sits two road squares above the tower (screenshot 10).
  Unit bars sit a row above the road. They read fine once you know, but at a
  glance they look detached.
- **Range rings spill over the board's edge** on levels with towers near it,
  for example The Long Way's bottom tower and Heavy Bolts' ballistas
  (screenshot 12). It's cosmetic only.
- **Hovering a tower in battle adds a line to the HUD** and pushes the Pause,
  Speed and Restart buttons down by a line (compare screenshot 11 with any
  other battle shot). If you go to click Pause right after hovering a tower,
  the button has moved.

## Screenshots

1. [01-two-roads-split-loses.png](2026-12-13-phase8-see-the-battle-player/01-two-roads-split-loses.png): Two Roads, 10 footmen on each lane, defeat.
2. [02-two-roads-south-also-wins.png](2026-12-13-phase8-see-the-battle-player/02-two-roads-south-also-wins.png): Two Roads won on South with the army that also won on North.
3. [03-kill-zone-order-not-shown.png](2026-12-13-phase8-see-the-battle-player/03-kill-zone-order-not-shown.png): Kill Zone lost with footmen queued before rams. The HUD never showed the order.
4. [04-shield-wall-won-without-shieldbearers.png](2026-12-13-phase8-see-the-battle-player/04-shield-wall-won-without-shieldbearers.png): Shield Wall won with rams and footmen only.
5. [05-restart-keeps-last-unit.png](2026-12-13-phase8-see-the-battle-player/05-restart-keeps-last-unit.png): after Restart, Scout was still selected, so 15 "footmen" were scouts. Stalled with budget 75.
6. [06-boiling-oil-no-pour-visible.png](2026-12-13-phase8-see-the-battle-player/06-boiling-oil-no-pour-visible.png): units dying at the gate with no oil visible. Units are hidden behind the gate.
7. [07-boiling-oil-all-at-once-loses.png](2026-12-13-phase8-see-the-battle-player/07-boiling-oil-all-at-once-loses.png): everything deployed before the start, keep at 10.
8. [08-reinforcements-footmen-pass-catapults.png](2026-12-13-phase8-see-the-battle-player/08-reinforcements-footmen-pass-catapults.png): footmen ahead of the catapults they were queued behind.
9. [09-reinforcements-catapults-alone-then-footmen.png](2026-12-13-phase8-see-the-battle-player/09-reinforcements-catapults-alone-then-footmen.png): catapults alone in wave 2, budget held back for footmen.
10. [10-health-bar-floats-off-tower.png](2026-12-13-phase8-see-the-battle-player/10-health-bar-floats-off-tower.png): a tower's health bar well above the tower, and fewer units visible than "8 on the field".
11. [11-hover-tower-in-battle.png](2026-12-13-phase8-see-the-battle-player/11-hover-tower-in-battle.png): the hovered tower's ring and HP line during battle. The HUD line pushes the buttons down.
12. [12-range-ring-off-board.png](2026-12-13-phase8-see-the-battle-player/12-range-ring-off-board.png): The Long Way, a range ring past the board's edge.
13. [13-last-level-won-no-ending.png](2026-12-13-phase8-see-the-battle-player/13-last-level-won-no-ending.png): the final level won, with no campaign ending.
14. [14-lookout-2m.png](2026-12-13-phase8-see-the-battle-player/14-lookout-2m.png): "within 2 m" in the text, and the yellow ring that actually explains it.

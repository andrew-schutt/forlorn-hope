# Player review: Phase 12 part 2 (Hold and Charge)

Played 2026-12-27 in headless Chrome at 1280 × 800, starting from an empty
save, using only the screen. I read `tools/README.md` and some of the browser
scripts to learn how to click. The README gives away the winning army for The
Approach (10 footmen); I saw no other solutions.

**Result: all 19 levels won, 16 of them on the first try.** My first
wins earned 47 of the 57 renown, and replays brought it to 50.

The three things I would act on first:

1. **Armory training makes the last levels too easy.** With 8 renown in
   footmen, 18 footmen and nothing else beat The Last Keep in wave 1. The
   second wave and the reserve never appeared.
2. **Hold is very good in a few levels and makes no difference in most.** It
   turned a loss into a win on Kill Zone. On the later levels I replayed, the
   same army won without it.
3. **"Charge … send them in together" isn't what happens.** Units walk in
   one at a time, in the same single file as units I never held.

## 1. Level by level

A "try" is one assault up to victory, defeat or "Your units are spent".
Replays after a win are not counted. ◆ is the renown from my first win.

| # | Level | Result | Tries | ◆ | What I thought it wanted to teach |
|---|---|---|---|---|---|
| 1 | The Approach | Won | 1 | 2 | How to order, start and win. |
| 2 | Two Roads | Won | 1 | 3 | Count the circles over each road and take the quieter one. |
| 3 | The Long Way | Won | 1 | 3 | Longer can be safer. The short road really does lose (20 footmen, keep at 80). |
| 4 | Kill Zone | Won | 1 | 3 | Rams in front soak up arrows. The best Hold level. |
| 5 | The Gatehouse | Won | 1 | 3 | Rams for the gate, footmen for the keep. |
| 6 | Drawing Fire | Won | 2 | 3 | Order matters: footmen first, scouts catch up and take the arrows. |
| 7 | Shield Wall | Won | 3 | 1 | Shieldbearers must be at the gate at the same time as the rams. |
| 8 | Sappers' Road | Won | 1 | 3 | Sappers remove towers beside the road. |
| 9 | Out of Reach | Won | 1 | 3 | Catapults remove towers sappers can't touch. |
| 10 | Heavy Bolts | Won | 1 | 2 | Many cheap units beat a few tough ones. |
| 11 | Boiling Oil | Won | 1 | 3 | Don't crowd at the gate. |
| 12 | Tar Road | Won | 1 | 2 | Clear the archers before crossing the tar. |
| 13 | The Lookout | Won | 2 | 2 | Kill the lookout first. A rush of footmen and scouts fell 19 HP short. |
| 14 | The Gauntlet | Won | 1 | 2 | Priests keep shieldbearers alive. |
| 15 | Reinforcements | Won | 1 | 3 | Clear towers in wave 1, finish in wave 2. |
| 16 | Crossroads | Won | 1 | 3 | Choose between two mixed defences. I never needed the West road. |
| 17 | The Reserve | Won | 1 | 2 | Meant to be a feint. I won in wave 1, so I never met the reserve. |
| 18 | The Watch | Won | 1 | 2 | Choose a road and take out its lookout. |
| 19 | The Last Keep | Won | 1 | 2 | Meant to be everything at once. Won in wave 1 with two unit types. |

### Did Hold matter?

I replayed some levels with the same army and no Hold. "Same training" means
the units in that army were trained the same way in both runs.

| Level | With Hold | Without Hold | Same training? |
|---|---|---|---|
| Kill Zone (rams North, footmen South) | Won, 15 survived | **Lost**, keep at 31 | Yes |
| Boiling Oil | Won, 10 survived | Won, 5 survived | Yes |
| Sappers' Road | Won, 9 survived | Won, 8 survived | No: sappers better trained without Hold |
| Out of Reach | Won, 12 survived | Won, 10 survived | No: catapults better trained without Hold |
| The Lookout | Won, 8 survived | Won, 9 survived | No: shieldbearer better trained without Hold |
| Crossroads | Won, 15 survived | Won, 15 survived | Yes |
| The Reserve | Won, 13 survived | Won, 13 survived | Yes |
| The Watch | Won, 13 survived | Won, **21** survived | Yes |
| The Last Keep | Won, 14 survived | Won, 14 survived | Yes |

Each row is one run each way, so don't read much into small differences. On Kill Zone,
sending rams and then footmen down one road also won without Hold (13
survived), so Hold is one good answer there, not the only one.

## 2. Confusing

- **"Charge" doesn't send units in together.** How to play says it sends them
  "in together". They leave the crowd one by one in the usual single file.
  I expected a clump.
  [Charge on The Approach](2026-12-27-phase12-part2-player/approach-charge-single-file.png)
- **Hold is a switch, but looks like an action.** After Charge it stays on, so
  the next units I order are held too. It also stays on into wave 2: I pressed
  "Start wave 2" and nobody moved.
  [Hold still lit at the wave break](2026-12-27-phase12-part2-player/reinforcements-hold-still-on.png),
  [wave 2 started, all held](2026-12-27-phase12-part2-player/reinforcements-wave2-held.png).
  The yellow line then explains it, but only after the start.
- **Turning Hold off also releases the crowd**, just like Charge. Nothing says
  so. Pressing it to mean "stop holding new units" sends everyone in.
- **Hold catches units already queued.** I ordered 8, started, and pressed
  Hold a second later: 3 walked on and 5 stayed. Useful, but I found it by
  accident.
- **To hold only the second group on a road, you must wait.** The first group
  has to finish entering before you press Hold. During planning I couldn't say
  "rams go now, footmen wait" on one road, which is what every one-road gate
  level needs.
- **The flag at each entry turns red when held.** It is never explained, and I
  took it for decoration.
- **"200 budget left" after spending everything.** On The Reserve and The Last
  Keep I spent all of wave 1's money, won in wave 1, and was told I had 200
  left. That is wave 2's money, and it earned me the budget goal.
  [The Reserve](2026-12-27-phase12-part2-player/reserve-won-in-wave-1.png)
- **The catapult's reach isn't on its card.** It says "from afar". The number
  (3.5 m) appears only in the armory, on the "Long arm" upgrade.
- **Rams at a gate stand on top of each other**, so I couldn't see how many
  were alive or how hurt they were.
  [The Gatehouse](2026-12-27-phase12-part2-player/gatehouse-rams-stacked.png)

## 3. Obvious

- Range circles during planning. They made most road choices readable at a
  glance.
- The held crowd at the entry, the count in "Charge (14)", and "held" in the
  queue. I always knew what was waiting and where.
  [Kill Zone](2026-12-27-phase12-part2-player/kill-zone-holding.png)
- "Your units are holding. Charge when you are ready." It is clear, and the
  game rightly doesn't call it a defeat or end the wave.
- Taking back a held unit with "−" returns its cost, even mid-assault.
- Charge works while paused, so timing isn't a test of reflexes.
- The scout's card. "Sent after footmen, scouts catch up" told me exactly how
  to fix my first loss on Drawing Fire.
  [The winning order](2026-12-27-phase12-part2-player/drawing-fire-order.png)
- Rubble where a tower fell, and the armory's before → after numbers.

## 4. Dull

- **One plan won most levels from 8 on.** Send 2 to 4 sappers, hold the
  footmen until the sappers are done, walk in past whatever is left. It worked on Sappers' Road, Tar Road, The
  Lookout, Reinforcements, Crossroads, The Reserve, The
  Watch and The Last Keep. Catapults did the same job on Out of Reach.
  [Crossroads, cleared](2026-12-27-phase12-part2-player/crossroads-cleared.png),
  [Out of Reach, cleared](2026-12-27-phase12-part2-player/out-of-reach-cleared.png),
  [Tar Road, half cleared](2026-12-27-phase12-part2-player/tar-road-holding-after-sappers.png)
- **Late in the game, even that plan was more than I needed.** With Padded
  coats and Sharp swords, footmen alone won Crossroads (23), The Watch (28)
  and The Last Keep (18). Footmen alone did lose The Gauntlet (24) and The
  Gatehouse's Open lane (20), so those levels hold up.
- **The finale fell flat.** The Last Keep took one try and one road.
  [Won in wave 1](2026-12-27-phase12-part2-player/last-keep-won-in-wave-1.png).
  I went back with a weaker wave 1 to see it, and wave 2 looks like a great fight:
  [the wave 2 I never saw](2026-12-27-phase12-part2-player/last-keep-wave-2-never-seen.png).
  With all training given up, the same 18 footmen left the keep at 10 HP and
  wave 2 came. So the level works untrained; the training is what skips it.
- **Waiting with everything held.** Once the towers are down nothing threatens
  the crowd, so there is no cost to waiting and no tension in when to charge.
- **Renown ran out of uses.** I finished with 18 unspent and hadn't missed it.
  [The armory late on](2026-12-27-phase12-part2-player/armory-late.png).
  Because swaps are free, the best play is to retrain before each level, which
  is a chore more than a choice.
- **I never used Rally.** No level made me want it. 15 budget was always
  better spent on units, or saved for the budget goal.

## 5. Stuck

Only Shield Wall held me up. All three tries used 3 rams.

1. 2 shieldbearers ordered straight after the rams, 9 footmen held. The
   shieldbearers are faster, so I think they got there first and died early.
   The gate fell, but the keep survived on 21 HP.
2. Shieldbearers held back with the footmen. The rams died alone with the gate
   at 275, and the second group stopped at the closed gate and died there.
   [Second group arriving](2026-12-27-phase12-part2-player/shield-wall-shields-overtaken.png)
3. 2 shieldbearers about 3 seconds after the rams, then a third with 11
   footmen, charged as the gate began to break. Won with 0 budget left and 7
   survivors.

The lesson (arrive together) is good, but I had to work out the walking times
myself. The screen gives speeds, not when a group will arrive. Later the
same army, sent in one go with no Hold, did better (12 survived). By then my
shieldbearers were trained and my rams weren't, so it isn't a fair comparison,
but it suggests training can stand in for timing.

Smaller stumbles: on Drawing Fire I sent scouts first and they died alone. On
The Lookout I tried to rush past and lost.

## 6. Screen problems

- **At 1280 × 720 the side panel overflows on The Last Keep** once a few unit
  types are queued on three roads. The end of the defender list is cut off
  and has to be scrolled to. (My Chrome hides scrollbars, so I can't say
  whether a player would see one.) The queue takes one line per unit type
  per road, and Hold and Charge add to the button rows.
  [Panel cut off](2026-12-27-phase12-part2-player/last-keep-720-panel-cut.png)
- **A big held crowd is hard to read.** 19 held units on The Watch look like
  about ten, because the rear rows overlap.
  [19 held](2026-12-27-phase12-part2-player/watch-19-held.png)

## Suggestions

- Make the last levels account for training, so wave 1 can't take the whole
  keep on The Reserve and The Last Keep. At the least, don't count money from
  a wave that never came as "left".
- Make Charge do something Deploy can't, such as sending the crowd in packed
  close together. That would also make cauldrons a real answer to it.
- Give holding a cost or a clock on some levels, so when to charge matters.
- Let me mark a group as held while planning, not a whole road.
- Say on the Hold button that it is on, and what turning it off does.

## What I didn't check

Sound, touch, phones, Safari or Firefox. I mostly played at 2× speed. I
didn't try every renown goal; I left seven of them unearned.

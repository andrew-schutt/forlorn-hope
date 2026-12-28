# Player review: Phase 12, part three (the new towers)

2026-12-27. One player, in the browser at 1440×900, mostly at 2× speed, starting from
an empty save. I won all 23 levels and earned 61 of 69 renown.

How I played: real page, real buttons, driven by a script, with screenshots. I didn't
open the source, design docs, tests or history. I wasn't completely
fresh, though: the project's instruction file was in front of me, and it names
the new towers and says sappers can now be told what to attack. So take "I
found the sapper control easily" with a pinch of salt. "Tries" counts attempts up to the
first win. Extra runs, made to compare armies, are listed separately.

## The three things I'd fix first

1. **The two-wave finales end in wave 1.** The Reserve and The Last Keep both
   fell to one column of footmen down the East road, on my first try, in about
   seven seconds at 2×. I never saw their ballistas or the reserve. The
   victory line then said "200 budget left" when I had spent everything: it
   counted wave 2's money, and paid me the budget goal for it.
   ([The Reserve](2026-12-27-phase12-part3-player/reserve-won-in-wave-1.png),
   [The Last Keep](2026-12-27-phase12-part3-player/last-keep-won-in-wave-1.png))
2. **The Marksman doesn't need its own lesson.** 26 trained footmen and no
   sappers beat it with all three goals met. That was better than the sapper plan the
   briefing suggests. Choosing the cannon as the target also made no difference.
   ([footmen only](2026-12-27-phase12-part3-player/marksman-footmen-only.png))
3. **The sapper button's names are confusing.** It said "Cannon 2" on a
   level with one cannon.
   ([screenshot](2026-12-27-phase12-part3-player/cannon-2.png))

## 1. Level by level

| # | Level | Result | Tries | Renown | What I thought it wanted me to learn |
|---|---|---|---|---|---|
| 1 | The Approach | Won | 1 | 3 | Buy, send, start. A second run got the survivors goal. |
| 2 | Two Roads | Won | 1 | 3 | Count the towers on each road, then pick one. |
| 3 | The Long Way | Won | 1 | 3 | Longer can be safer. |
| 4 | Kill Zone | Won | 1 | 3 | Tough rams in front, footmen behind. Hold and Charge made this a pleasure. |
| 5 | The Gatehouse | Won | 2 | 3 | Rams open the gate; time the footmen to arrive as it falls. |
| 6 | Drawing Fire | Won | 1 | 2 | Scouts soak up arrows. |
| 7 | Shield Wall | Won | 1 | 2 | Shieldbearers protect the rams at the gate. |
| 8 | Sappers' Road | Won | 1 | 2 | Sappers clear the road, then everyone else walks. |
| 9 | Out of Reach | Won | 1 | 3 | Catapults reach what sappers can't. |
| 10 | Heavy Bolts | Won | 1 | 3 | Many cheap units, not a few tough ones. |
| 11 | Boiling Oil | Won | 1 | 3 | Break the gate with few units; don't crowd it. |
| 12 | Tar Road | Won | 1 | 2 | Clear the towers over the tar first. |
| 13 | The Lookout | Won | 1 | 2 | Kill the lookout first. I ignored it and won with 15 footmen. |
| 14 | The Gauntlet | Won | 1 | 3 | Priests keep a small column alive. |
| 15 | Reinforcements | Won | 2 | 3 | Spend wave 1 on clearing towers, not on the keep. |
| 16 | **Down the Barrel** | Won | 1 | 2 | Kill the cannon before sending a column at it. |
| 17 | **Falling Fire** | Won | 1 | 3 | Get through the gate quickly; don't stand there. |
| 18 | **The Storm** | Won | 1 | 2 | Don't bunch up in the tar; remove the spire first. |
| 19 | **The Marksman** | Won | 1 | 3 | Send sappers past the decoys to the cannon, behind shields. The third renown came from a later run, footmen only. |
| 20 | Crossroads | Won | 2 | 3 | Rams are wrong under a ballista; use the other road. |
| 21 | The Reserve | Won | 1 | 3 | Presumably: spread out, or mislead the reserve. I never found out. |
| 22 | The Watch | Won | 1 | 3 | Take out the lookout and its towers on one road. |
| 23 | The Last Keep | Won | 1 | 2 | Presumably everything at once. In practice: footmen, East. |

Half my wins from level 8 on (8, 12, 15, 16, 18, 19, 20 and 22) used one recipe: a shieldbearer, three
sappers, then a held group of footmen (sometimes with scouts).

### The four new levels

**Down the Barrel** is the best of them. The picture explains the
threat before any text does: a cannon looking straight down the road. My
sappers walked past two archers to the cannon because I had told them to, and
it was the most satisfying moment of the campaign. The cannon matters:
21 footmen alone lost, leaving the keep on 54 of 80.

**Falling Fire** is clear, and the orange burst is easy to read
([screenshot](2026-12-27-phase12-part3-player/mortar-burst.png)). With both ram
trainings, though, three rams broke the gate in about three seconds, so the mortar barely
had time to fire. I never needed the catapult.

**The Storm** punishes the lazy plan hardest: 21 footmen alone didn't
scratch the keep. But the sapper recipe from Down the Barrel won it unchanged,
and I didn't need to pick a target, because sappers clear the whole
road by themselves.

**The Marksman** has the best idea and the weakest result. My runs, with
trained troops unless it says otherwise:

| Army | Sappers' target | Result |
|---|---|---|
| 2 shieldbearers, 3 sappers, 14 footmen | the cannon | Won, 8 survivors (twice) |
| The same | none chosen | Won, 8 survivors |
| 26 footmen | – | Won, 13 survivors, all goals |
| 26 footmen, Padded coats only | – | Lost, keep on 10 of 80 |
| 26 footmen, no training | – | Lost, keep on 40 of 80 |
| 4 sappers alone | the cannon | All died; the cannon was damaged but stood |

With no target chosen, the sappers tore down all four decoys and *then* the
cannon ([screenshot](2026-12-27-phase12-part3-player/marksman-untargeted-sappers.png)).
The decoys cost me nothing. My sappers had both trainings (Steel picks and
Light tools); untrained ones may do worse, which I didn't test.

## 2. Confusing

- **"Cannon 2", "Cannon 4", "Archer tower 3".** The number seems to be the
  tower's place in a list, not a count of cannons. Nothing on the board
  carries a number. The order isn't the road's either: on Down the Barrel, "Archer
  tower 1" is the first tower, the next press jumps to the cannon at the far
  bend, and the next goes back to the second archer
  ([towers 1 and 3](2026-12-27-phase12-part3-player/target-order.png)).
  Follow the road, and drop the number when there is only one of a kind.
- **"Sappers: first tower".** It looks like a label, not a button that steps
  through targets. The text right under it is about Rally ("Units
  within 2.5 m…"), so it reads as if it explains the sapper button
  ([screenshot](2026-12-27-phase12-part3-player/sappers-target-control.png)).
  No text on the panel says what the button does. The hint to click a
  tower shows only in How to play and when you hover over one.
- **Towers sappers can't reach.** Hovering over the archer, spire or sniper on
  The Marksman just leaves out "Click to send your sappers for it", and clicking does
  nothing. Say "too far from the road for sappers".
- **Who does the sniper shoot?** Its text says "sappers, catapults and priests
  first". The shieldbearer's says towers "must shoot a shieldbearer before
  anything else". Both can't be true. By what I saw the shieldbearer wins: it lost
  health before any sapper did
  ([screenshot](2026-12-27-phase12-part3-player/sniper-hits-shieldbearer.png)).
  That is the key to the level, so the sniper's text should say it.
- **"200 budget left" after spending everything** (see the top of this review).
- **"Your units are spent… Send more, or restart."** I saw this on The
  Gatehouse with 20 budget left and every tower still up. It isn't called a defeat, but it
  felt like one ([screenshot](2026-12-27-phase12-part3-player/spent-but-not-lost.png)).
- **Hold stays on into wave 2.** I started Reinforcements' second wave and nobody
  moved. The message "Your units are holding. Charge when you are ready." put
  me right at once.

## 3. Obvious

- What every new tower does, from one line of text and its shape. The cannon,
  mortar, spire and sniper can't be mistaken for each other or for the old towers.
- The mortar's inner ring: it can't hit close to itself.
- The red marker over the sappers' target, once set. Clicking the tower on
  the board is much better than the button.
- Rubble where a tower stood.
- Which road to take, from the range rings.
- Hold and Charge, with the flag turning red and the group waiting by it.
- What "Next" is, on the level list and after a win.

## 4. Dull

- **The end of the campaign.** The last level should be the hardest. It took
  one unit type, one road and one try. Both finales hold with completely
  untrained footmen (the keep survived wave 1 with 20 and 30 HP), but Padded
  coats alone, the cheapest training at 3 renown, is enough to end both in wave 1.
- **Footman training was the only training I felt.** I had both
  steps by level 6 and they carried me to the end. I finished with 25 renown
  unspent and nothing I wanted
  ([the armory after I took the footman steps back out](2026-12-27-phase12-part3-player/armory-end.png)).
- **The Lookout.** Trained footmen ignore the lookout and win
  ([screenshot](2026-12-27-phase12-part3-player/lookout-footmen-only.png)).
  Untrained, the same 15 don't touch the keep.
- **Rally.** I never needed it. I tried it once to see it; the blue rings are
  clear.
- **One recipe for everything.** See the note under the table. The Storm coming right after
  two levels where sappers also shine makes it stand out.
- **The cannon's shot is easy to miss.** For a tower whose point is one ball
  going through everyone, I saw a small dark ball for an instant, with no flash or
  trail ([screenshot](2026-12-27-phase12-part3-player/cannonball.png)). Several
  health bars drop and you have to guess why. The spire's lightning is
  thin but does show who was hit
  ([screenshot](2026-12-27-phase12-part3-player/lightning.png)).

## 5. Stuck

I was never stuck for long. No level took more than two tries.

- **The Gatehouse, try 1.** Lost. I pressed the wrong road's Hold,
  so the footmen left long after the rams had died. Try 2, charging
  as the rams neared the gate, met every goal.
- **Reinforcements, try 1.** I threw 16 footmen at the keep in wave 1 and left it on
  29 of 120. All seven archers were then standing for wave 2, and 8 more
  footmen died. Try 2 cleared the first four towers with sappers and won. A good lesson.
- **Crossroads, try 1.** Three rams and 14 footmen went West. The ballista
  killed the rams with the gate barely scratched and the footmen died
  against it. I went North with sappers and won
  ([the board](2026-12-27-phase12-part3-player/crossroads.png)).
- **Goals I missed:** the survivors goal on levels 6, 7, 8, 12, 13, 16, 18 and
  23. I didn't go back for them, because I had nothing to spend the renown on.

## 6. Screenshots

All are in [2026-12-27-phase12-part3-player/](2026-12-27-phase12-part3-player/)
and linked above. The blue counter in the corner belongs to the development
build, so I ignored it. I tested one window size only, with no phone or touch.

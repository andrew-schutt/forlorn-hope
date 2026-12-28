# Player review: Phase 12, part four (tower ranks, the retune)

2026-12-28. I played from an empty save, from the level list, in order, at
1440 × 900 and 2× speed, and won all 23 levels. I didn't read the source, the
docs, the tests, the git history or `par-armies.json`.

Three things to know when weighing this:

- I played through a script that presses the real buttons and takes
  screenshots. My timing is steadier than a person's, and I judged movement
  from stills.
- I wasn't quite a blank slate. `tools/README.md` gives away a few things
  (ten footmen win The Approach, for one), and the project notes I was
  started with describe the campaign in outline.
- I replayed six won levels for their other renown, so my army was better
  trained than that of a player who never looks back. I ended with 57 renown
  out of a possible 69.

## The short version

1. **Ranks are easy to see but never changed what I did.** I read the gold
   studs at once. But I planned no level differently because of them.
2. **One plan wins most of the second half.** Send a shieldbearer or two and
   two to four sappers, hold the footmen until the vanguard is gone, then
   charge down a road of rubble. It was the core of 9 of the 12 levels from
   Tar Road on, and it skips the lesson of several of them.
3. **The Reserve is the best level in the game and the hardest. The Last
   Keep, after it, fell on the first try** with 85 budget unspent.
4. **At 1280 × 720 the tower description is cut off** on the last level, and
   that is where a tower's rank and HP are given.

## 1. Level by level

"Tries" counts up to the first win. "Replayed" means I played again after
winning, for renown.

| # | Level | Result | Tries | What I thought it wanted me to learn |
|---|---|---|---|---|
| 1 | The Approach | Won | 1, replayed | Send units, start, watch. Enough footmen get through. |
| 2 | Two Roads | Won | 1 | Compare the roads. I took North because fewer rings cross it. |
| 3 | The Long Way | Won | 1 | Longer but quieter beats shorter. The briefing says so outright. |
| 4 | Kill Zone | Won | 1 | Tough units in front, cheap ones behind. Five rams up North, footmen held on South and charged as the rams came under fire. |
| 5 | The Gatehouse | Won | 1 | Rams for gates, and don't let footmen queue at one. |
| 6 | Drawing Fire | Won | 1 | Scouts sent late overtake the footmen and take the arrows. |
| 7 | Shield Wall | Won | 2 | Shieldbearers cover the rams at the gate. First try left the keep on 1 HP. |
| 8 | Sappers' Road | Won | 1, replayed | Sappers clear the road, then the rest walk in. |
| 9 | Out of Reach | Won | 1 | Catapults for what sappers can't touch. |
| 10 | Heavy Bolts | Won | 1, replayed | Many cheap units, not a few tough ones. |
| 11 | Boiling Oil | Won | 1 | Only rams at the gate; everyone else waits. |
| 12 | Tar Road | Won | 1, replayed | Meant: tar doubles the arrows. Played: Sappers' Road again. First ranks. |
| 13 | The Lookout | Won | 1 | Meant: take the lookout first. Played: one catapult and a shieldbearer brought down three of the five towers, the lookout among them, without my choosing. |
| 14 | The Gauntlet | Won | 2 | Priests between shieldbearers. No sappers here, so I had to think. |
| 15 | Reinforcements | Won | 1 | Spend wave 1 on clearing towers, wave 2 on the keep. |
| 16 | Down the Barrel | Won | 1, replayed | Meant: don't line up in front of a cannon. Played: the cannon was rubble before a footman set off. |
| 17 | Falling Fire | Won | 1 | Meant: don't stand at the gate. Played: two catapults broke the gate and all three archers and both reached the keep. |
| 18 | The Storm | Won | 1, replayed | Meant: don't bunch up in tar. Played: the spire was gone before the column came. |
| 19 | The Marksman | Won | 1 | Aim the sappers past the decoys, with shieldbearers for the sniper. Taught well. |
| 20 | Crossroads | Won | 2 | Choose a road by what your army can break. Every tower on North can be reached by sappers, so North. I gave up the first try with 11 footmen still held, to bring one more sapper. |
| 21 | The Reserve | Won | 4 | Feint down one road, win down the other. |
| 22 | The Watch | Won | 1 | Meant, I think: deal with the lookout. Played: two shieldbearers and three sappers cleared four of the five towers on South. |
| 23 | The Last Keep | Won | 1 | The Reserve's feint again, with three roads. |

## 2. Confusing

- **How much faster is "faster fire"?** The panel says "More HP and faster
  fire". Pointing at a tower gives the HP (100, 140 at rank II, 180 at rank
  III) and the damage, but never the rate, so half of what a rank does is
  hidden. The lookout does say "25% faster", so I expected a number here.
- **"Rank II and III: Gold studs."** Nothing says two studs is II and three
  is III. I worked it out by pointing. A plain tower has no studs, so the
  count goes 0, 2, 3.
- **Nobody introduces ranks.** They first appear on Tar Road, whose briefing
  is only about tar. The one mention is a grey line among the defenders
  ([Tar Road](2026-12-28-phase12-part4-player/12-first-ranks.png)).
- **Ranks come and go.** Levels 12 to 15 have them, 16 and 17 don't, 18
  does, 19 doesn't, 20 to 23 do. I expected them to build up.
- **Studs get hidden on crowded boards.** On The Last Keep's second wave the
  mortar covers most of the studs of the cauldron behind it
  ([close-up](2026-12-28-phase12-part4-player/23-hidden-studs.png)).
- **Wave 2 with a reserve is hard to read.** So many rings overlap on the
  reserve's side that I stopped looking at them
  ([The Reserve](2026-12-28-phase12-part4-player/21-wave-2-board.png)).
- **Unit limits aren't explained.** Tar Road offers "17 left" of footmen and
  "25 left" of scouts. I never learned why those numbers. On The Reserve it
  took me until wave 2 to see that the limit covers both waves.
- **Units that can't do their job are still offered.** Out of Reach sells
  sappers though no tower there can be reached.

**A display fault.** At 1280 × 720, with three groups in the queue on The
Last Keep's second wave, the tower description runs off the bottom of the
panel, with nothing to show there is more. The mouse has to stay on the
tower to keep the text there. For the sniper, the lost lines are
its damage and "Too far from the road for sappers"
([screenshot](2026-12-28-phase12-part4-player/23-tooltip-cut-off-1280x720.png);
the blue badge is a development tool, not the game).

## 3. Obvious

- Gold studs mean a stronger tower. No text needed.
- Hold and Charge. The red flag, the waiting group and "Charge (6)" are
  clear, and so is "Your units are holding. Charge when you are ready."
  ([Sappers' Road](2026-12-28-phase12-part4-player/08-holding.png)).
- Damaged towers sink and leave rubble, so progress shows at a glance.
- "Too far from the road for sappers" saved me from bad orders.
- The red marker on the sappers' target.
- "Reserve heads for: West" changes as you order, so the feint can be
  planned before spending anything. This is the best line in the panel.
- Training can be swapped for free. That invited me to retrain for The
  Reserve, and I did.

## 4. Dull

- **The sapper plan.** It was the core of my winning army on levels 12, 15,
  16, 18, 19, 20, 21, 22 and 23. After
  [Down the Barrel](2026-12-28-phase12-part4-player/16-road-cleared.png),
  [The Storm](2026-12-28-phase12-part4-player/18-storm-cleared.png) and
  [The Watch](2026-12-28-phase12-part4-player/22-road-cleared.png) I was
  looking at the same empty road, each supposedly a new problem. The cannon
  and the storm spire are good ideas that I hardly saw fire at a column.
- **Waiting is free.** With the footmen held, nothing presses me. Towers stay
  broken, and I can look at the result and buy exactly what is missing. That
  is what makes the plan so safe.
- **Ranks don't push back.** Trained sappers took down rank II towers nearly
  as they had plain ones. A rank asks for a little more of the same army, not
  a different one. I never had to face a rank III tower: they come with the
  reserve, which a feint sends to the wrong road.
- **Falling Fire.** Two catapults did everything
  ([screenshot](2026-12-28-phase12-part4-player/17-two-catapults.png)).
- **The Last Keep.** Ten scouts West, sappers East, then everyone East,
  against a sniper and one cauldron
  ([the win](2026-12-28-phase12-part4-player/23-campaign-won.png)). The
  ending is one yellow line in the panel. The last level deserves more.
- **Late renown.** From The Storm on I had more than I had uses for, and
  finished with 9 unspent. The units I relied on were fully trained.
- **War priests** mattered on The Gauntlet and nowhere else.

**What wasn't dull:** Kill Zone, Shield Wall, The Gauntlet, The Marksman and
The Reserve. In each, the sapper plan is not offered, needs aiming, or isn't
enough.

## 5. Stuck

**The Reserve (won on the 4th try).** In every try I sent ten scouts West as
a feint and cleared East with sappers. Then:

1. Three shieldbearers, a sapper and all 18 footmen East: 35 HP left. My last
   60 budget went on three more shieldbearers, who all died.
2. A catapult for the ballistas, with the footmen held back: worse, 66 left.
   With the vanguard dead, every bolt hit footmen.
3. Footmen retrained from Padded coats to Light packs, since a bolt takes
   half of any unit's HP, and two footmen sent in wave 1:
   [9 HP left](2026-12-28-phase12-part4-player/21-nine-hp-left.png).
4. One sapper fewer and five footmen in wave 1, after the archers fell; all
   five reached the keep. Then five shieldbearers, two sappers, 13 footmen
   and a rally in wave 2. Won, with 5 budget left.

This was the best stretch of the campaign: each loss told me something, and
I ended up using feints, training, timing and Rally together. It was also the
only time I used Rally. My one complaint is that Restart goes back to wave 1,
so each new idea for wave 2 meant replaying a wave I had solved.

**Shield Wall (2nd try).** The first try left the keep on
[1 HP](2026-12-28-phase12-part4-player/07-one-hp-left.png). I sent my last
four footmen and all four died. It hurt, but fairly. A fourth shieldbearer
fixed it.

**The Gauntlet (2nd try).** I held the footmen too long and they walked in
behind the shieldbearers' cover. Sending everyone together won it.

## What I would change first

1. Give the player a reason not to wait: a cost to holding, or defenders who
   repair. Otherwise every level with sappers has the same answer.
2. Put some of the towers a level is about out of the sappers' reach. The
   Marksman's sniper and spire already do this, and it works.
3. Let a rank do something a player must answer, not only more HP and speed,
   and put a rank III tower where a feint can't dodge it.
4. Say how much faster a ranked tower fires, and introduce ranks in Tar
   Road's briefing.
5. Make The Last Keep at least as hard as The Reserve.
6. Keep the tower description on screen at 1280 × 720.

The final [level list](2026-12-28-phase12-part4-player/list-final.png) shows
every result.

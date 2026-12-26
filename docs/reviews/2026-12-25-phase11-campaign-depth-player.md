# Player review: Phase 11, campaign depth (2026-12-25)

A first-time player's view, written for the game's designer.

**How I played.** Headless Chrome at 1280 × 800, through the game's own
buttons, starting from an empty save. I mostly watched at 2×. "Tries"
counts assaults started from Restart; sending more units later in the same
assault is the same try.

**What to allow for:**

- I read no source, docs, tests or git history, apart from
  `tools/README.md` and some of the browser scripts. I did not open the
  file of winning armies. The project's `CLAUDE.md` was loaded for me
  automatically, so I had seen some design notes (for example that Kill
  Zone and Boiling Oil limit rams). I am not a perfectly fresh player.
- **I got stuck at level 14, The Gauntlet.** After one try and three
  retries I had to move on, but a player can't: level 15 stays locked. I
  opened levels 15–19 with the developer address `?level=…`. A real player
  with my results would have stopped at 13 of 19. Those wins were not
  saved, so I couldn't check the end-of-campaign list or the best results
  for levels 15–19.
- I ordered with a script, so I never felt the clicking or the time
  pressure. I timed some second pushes to a fraction of a second.

## 1. Level by level

| # | Level | Result | Tries | What I sent | What I thought it wanted to teach |
|---|---|---|---|---|---|
| 1 | The Approach | Won | 1 | 6 footmen, then 4 more | Send enough, and you can send more later |
| 2 | Two Roads | Won | 1 | North: 3 rams, 15 footmen | Pick the less guarded road; tough units in front |
| 3 | The Long Way | Won | 1 | Long: 1 ram, 17 footmen | Count towers, not distance |
| 4 | Kill Zone | Won | 1 | North: 5 rams, 18 footmen | What walks in front takes the arrows |
| 5 | The Gatehouse | Won | 1 | Gated: 3 rams, 11 footmen | Rams open gates |
| 6 | Drawing Fire | Won | 2 | 11 footmen, 8 scouts | Scouts as decoys. 9 footmen and 12 scouts left the keep on 1 HP |
| 7 | Shield Wall | Won | 1 | 3 rams, 4 shieldbearers, 7 footmen | Shieldbearers protect the rams at the gate |
| 8 | Sappers' Road | Won | 1 | 5 sappers, then 7 footmen | Destroy the towers, then walk in |
| 9 | Out of Reach | Won | 1 | 4 catapults, nothing else | Catapults reach what sappers can't |
| 10 | Heavy Bolts | Won | 1 | 20 footmen | Many cheap units beat a few tough ones |
| 11 | Boiling Oil | Won | 1 | 4 rams, then 12 footmen | Don't crowd the gate |
| 12 | Tar Road | Won | 1 | 5 sappers, then 7 footmen | Clear the towers over the tar first |
| 13 | The Lookout | Won | 2 | 2 shieldbearers, 2 sappers, 11 footmen together | Kill the lookout first. Sappers alone, then footmen, lost with the keep on 40 |
| 14 | The Gauntlet | **Lost** | 4 | See "Stuck" | Keep a healed group together |
| 15 | Reinforcements* | Won | 2 | 4 sappers, 6 footmen; then 1 shieldbearer, 10 footmen | Hurt the keep in wave 1, finish in wave 2 |
| 16 | Crossroads* | Won | 1 | West: 4 rams, then 16 footmen | Weigh two very different roads |
| 17 | The Reserve* | Won | 2 | East: 2 sappers, 12 footmen; then West: 4 catapults, 1 shieldbearer | The defender answers you, so switch roads |
| 18 | The Watch* | Won | 1 | South: 5 sappers, then 15 footmen | Lookouts come first |
| 19 | The Last Keep* | Won | 2 | East: 3 sappers, 10 footmen; then South: 2 shieldbearers, 2 catapults, then 7 footmen | Everything together |

\* Opened by the developer address, not unlocked.

**Best levels: The Reserve and The Last Keep.** The defender reacts, and you
can see it coming: "Reserve heads for: East" changes as you order. After
wave 1, East was full of oil and ballistas and I had to rethink. These were
the only levels where I planned two moves ahead.

![East after wave 1 in The Reserve](2026-12-25-phase11-campaign-depth-player/reserve-east-after-wave-1.png)

## 2. Confusing

1. **An empty field ends wave 1, and nothing says so.** On single-wave
   levels I had learned to send sappers, wait, then spend the rest. In
   Reinforcements the same habit ended the wave with 60 budget unspent, and
   the new towers went up before my footmen marched. The unspent money did
   carry over, which isn't stated either. "How to play" doesn't mention
   waves. In the last wave, an empty field waits for you again, so the rule
   changes within one level.

   ![New towers up before the footmen went](2026-12-25-phase11-campaign-depth-player/reinforcements-wave-2-new-towers.png)

2. **Units have no numbers.** The panel gives cost and one sentence, but not
   HP, speed or damage to the keep. By watching the keep I worked out about
   10 for a footman, 3 for a scout and 20 for a catapult. That is what
   decides whether an army can win at all. Two descriptions mislead:
   - The ram "does little to the keep", but the one that got through in
     Boiling Oil took 10, the same as a footman.
   - The catapult's text doesn't mention the keep, yet it hits hardest.

3. **"Alive" in the best results doesn't match the battle.** Two Roads ended
   with "2 on the field"; the list says "14 alive". It seems to count units
   that reached the keep, which vanish on screen as if they had died. I
   checked on The Approach: 3 on the field at the end, 5 hits on the keep,
   "8 alive".

   ![Best results on the list](2026-12-25-phase11-campaign-depth-player/list-stuck-and-best-results.png)

4. **I couldn't tell what "best" means.** Is it more budget left or more
   alive? Out of Reach shows "70 budget left, 3 alive", and I don't know if
   that is good. The victory screen doesn't show the result either, so I
   only found it by going back to the list.

   ![Victory without a result](2026-12-25-phase11-campaign-depth-player/victory-screen-no-result.png)

5. **Pointing at the top of a tower does nothing.** It lights the grass tile
   behind it, and no description appears. Only the base works. "How to play"
   says to hover over a tower, and the top is the part you naturally aim at.

   ![Hovering a tower's top](2026-12-25-phase11-campaign-depth-player/hover-tower-top-shows-nothing.png)

6. **Wave 2 of the last levels is hard to read.** With the reserve up, range
   rings overlap and towers hide each other. I couldn't tell which ring
   covered which stretch of road.

   ![The Last Keep, wave 2](2026-12-25-phase11-campaign-depth-player/last-keep-wave-2.png)

## 3. Obvious

- Pick a unit, pick a road, start. I needed no help on level 1.
- Range rings while planning. I chose most roads by counting them.
- The briefings of levels 2–13 each point at one idea, and it was usually
  the right one.
- Gates, tar, oil and the lookout's yellow ring all look like what they are.
- Rubble. Five sappers flattening all six towers was the most satisfying
  moment in the game.

  ![All six towers down](2026-12-25-phase11-campaign-depth-player/sappers-cleared-the-road.png)

- "18 left" and "from wave 2" explained themselves.
- Rally, once I tried it. The blue circle shows who will be caught and the
  blue rings show who was.

  ![Rally on Drawing Fire](2026-12-25-phase11-campaign-depth-player/rally-marked-units.png)

## 4. Dull

1. **One plan wins too much: breakers first, wait, then footmen.** On
   single-wave levels nothing pushes you to hurry: towers aren't rebuilt and
   the game waits while you have money. That plan won Sappers' Road, Boiling
   Oil, Tar Road, Crossroads and The Watch, all first try. Only The Lookout
   punished it.
2. **Crossroads and The Watch didn't need their second road.** Crossroads
   offers seven units and two roads. I used rams and footmen down West and
   never dealt with the tar, the archers or the lookout. In The Watch I
   ignored East. Both look like big decisions, and neither was.

   ![Crossroads, won down one road](2026-12-25-phase11-campaign-depth-player/crossroads-one-road-only.png)

3. **Catapults alone win Out of Reach**, with 70 of 250 unspent. I bought
   footmen for the finish in my head and never needed them.

   ![Out of Reach with only catapults](2026-12-25-phase11-campaign-depth-player/out-of-reach-catapults-only.png)

4. **Rally never came up.** I won 18 levels without it and used it only in a
   replay, to see what it did. Its 15 always looked better spent on units.
5. **Levels 2–5 felt alike:** a few rams, then all the footmen, on the
   better road. All four fell first try.
6. **Winning is flat.** The keep stands there undamaged under "Victory! The
   keep has fallen." The Last Keep adds one line, "That was the last level:
   you have won every level." It deserves more.

## 5. Stuck

### The Gauntlet (level 14): never beaten

Keep HP 60, budget 240. In marching order:

| Try | Army | Keep HP left |
|---|---|---|
| 1 | 2 shieldbearers, 1 priest, 2 shieldbearers, 2 priests, 7 footmen | 5 |
| 2 | 4 shieldbearers, 2 priests, 10 footmen | 10 |
| 3 | Two groups: 3 shieldbearers, 1 priest, 4 footmen; then 2, 1, 4 | 30 |
| 4 | 4 shieldbearers, 3 priests, 7 footmen | 5 |

![The march](2026-12-25-phase11-campaign-depth-player/gauntlet-march.png)
![Lost with 5 HP left](2026-12-25-phase11-campaign-depth-player/gauntlet-lost-by-5.png)

I learned that one tight group beats two. Beyond that I was guessing:

- Nothing says how far a priest heals, how much, or whether two priests
  heal more than one. No ring shows it.
- The defeat line is the same every time. It doesn't say who died where, or
  that I was one footman short.
- I didn't try Rally here, or an army with no priests. Either may be the
  answer, but nothing I saw suggested it.

**This one level blocks the last five, including the three best things in
the game: waves, the reserve and the finale.** Consider opening the next
level after a few losses, or showing a hint.

### Smaller snags

- **Drawing Fire, try 1:** keep left on 1 HP. The text says to send scouts
  after footmen, but most of my 12 scouts were still far behind when the
  footmen reached the towers. Fewer scouts fixed it.

  ![Lost by 1 HP](2026-12-25-phase11-campaign-depth-player/drawing-fire-lost-by-1.png)

- **Reinforcements, try 1:** lost with the keep on 35. The wave rule in
  "Confusing" 1 caught me, and my script then made it worse: it started
  wave 2 with only the 6 footmen meant for wave 1. A player would have had
  the break to rethink.
- **The Reserve, try 1:** 4 rams, 6 footmen and 4 scouts left the West gate
  on 18 of 300. Catapults solved it: they break the gate and need only two
  survivors to do 40 to the keep.
- **The Last Keep, try 1:** sappers on South died in the tar after one
  tower. Keep left on 30. Catapults behind shieldbearers did better.

  ![The Last Keep, just before the final push](2026-12-25-phase11-campaign-depth-player/last-keep-field-empty.png)

## If I could change five things

1. Give a stuck player a way past, or a hint on, The Gauntlet.
2. Say on screen that a wave ends when the field is empty, and that unspent
   budget carries over.
3. Show HP, speed and keep damage for each unit, and the priest's range.
4. Show the result on the victory screen, say what "best" ranks by, and
   replace "alive" with something like "survived or reached the keep".
5. Put some pressure on waiting in single-wave levels, so that breakers
   first, then footmen, isn't nearly always right.

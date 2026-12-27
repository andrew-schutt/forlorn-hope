# Player review: Phase 12, part one (renown and the armory)

Played 2026-12-26 on the dev server, at 1280 × 800 in headless Chrome, mostly at 2× speed.

**In short:** I won all 19 levels and all 57 renown, and never needed a third try to win. The first 14 levels teach well, and the armory is easy to use. The main problem is that training breaks the hard levels at the end. With one 3-renown training, 18 footmen on one road take The Last Keep in its first wave. I won Reinforcements, The Reserve and The Last Keep on my first try at each, without ever seeing their second wave.

**What to allow for:**

- I clicked through a script, so my timing was better than a person's.
- I didn't read source, tests, git history, design docs or the winning armies. But the project notes I was given name the units and levels, and `tools/README.md` says ten footmen win level 1. I wasn't a completely blank player.
- After winning, I replayed some levels with training given up, to see what training changed. Those runs are marked "experiment" and aren't counted as tries.
- **The game's code was being edited while I played.** Files changed at 22:05 (between my two Tar Road wins) and at 22:11 (after I had won every level), so my first playthrough covers more than one version. Afterwards I replayed my winning plans for all 19 levels in a fresh browser, from 22:15 to 22:24, while the game's code stayed still. Every level was won again, and the three one-wave wins and all the experiments below were repeated. The tries in section 1 and the screenshots are from the first playthrough.
- Results vary a little from run to run with the same orders. For example, The Gatehouse gave 9 survivors once and 7 the next time.

## 1. Level by level

"First win" is the try that first won. "All goals" is how many tries it took to have all three renown.

| # | Level | First win | All goals | What won | What I thought it was teaching |
|---|---|---|---|---|---|
| 1 | The Approach | 1 | 2 | 8 footmen, then 10 | Order units, start, watch |
| 2 | Two Roads | 1 | 1 | 21 footmen, North | Count the towers on each road |
| 3 | The Long Way | 1 | 1 | 19 footmen, Long | Longer can be safer. It is: 19 on the Short road lost |
| 4 | Kill Zone | 1 | 1 | 4 rams North, then 17 footmen South | Tough units in front soak up arrows. 18 footmen alone lost |
| 5 | The Gatehouse | 1 | 2 | 3 rams, footmen as the gate falls | Rams for gates; hold the rest back |
| 6 | Drawing Fire | 2 | 3 | 5 footmen, 10–16 scouts, 2 footmen | Scouts overtake and take the arrows |
| 7 | Shield Wall | 2 | 4 | Rams and shieldbearers, footmen close behind | Shieldbearers protect whoever is at the gate |
| 8 | Sappers' Road | 1 | 2 | 2 shieldbearers, 2 sappers, then footmen | Remove towers instead of running past. 20 footmen alone lost |
| 9 | Out of Reach | 1 | 1 | 2 catapults, then 14 footmen | Catapults reach what sappers can't |
| 10 | Heavy Bolts | 1 | 1 | 9 footmen, 14 scouts | Many cheap units beat ballistas |
| 11 | Boiling Oil | 1 | 2 | 3 rams, footmen after the gate falls | Don't crowd the gate |
| 12 | Tar Road | 1 | 2 | 2 sappers and a shieldbearer; then 2 catapults | Clear the archers before crossing tar |
| 13 | The Lookout | 1 | 1 | 2 catapults, then 13 scouts | Kill the lookout first (I didn't need to think about it) |
| 14 | The Gauntlet | 2 | 2 | Shieldbearer, priest, shieldbearer, priest, 9 footmen | Priests keep shieldbearers alive |
| 15 | Reinforcements | 1 | 2 | 2 catapults, 7 footmen, in one wave | Meant to be: plan across two waves |
| 16 | Crossroads | 2 | 2 | 2 shieldbearers and 2 sappers North, then 14 footmen | Read both roads and pick the one your units suit |
| 17 | The Reserve | 1 | 3 | 2 catapults, 8 footmen, in one wave | Meant to be: your first wave decides where the reserve goes |
| 18 | The Watch | 1 | 1 | The Crossroads army, plus scouts | Same as Crossroads |
| 19 | The Last Keep | 1 | 2 | 18 footmen, in one wave | Meant to be: everything together |

My losing tries:

- **Drawing Fire:** I sent the scouts first, and they died well ahead of the footmen.
- **Shield Wall and The Gauntlet:** I sent the footmen too late, after the shieldbearers were dead or gone.
- **Crossroads:** the ballista killed my rams at the West gate.
- **The Reserve (second try):** I played both waves, and the second wave beat me.

Every loss made sense from watching it.

## 2. Problems, most important first

### Training lets you skip the hardest levels

This is the one I would fix first.

- **The Last Keep** fell to 18 footmen on the East road in about six seconds at 2×. I hadn't touched its gate, oil, reserve or second wave. [Screenshot](2026-12-26-phase12-part1-armory-player/last-keep-one-wave.png)
- **The Reserve** fell in wave 1 to 2 catapults and 8 footmen, and again to 17 footmen. I got all three renown without its reserve ever appearing. [Screenshot](2026-12-26-phase12-part1-armory-player/reserve-one-wave.png)
- **Reinforcements** says "Wave 1's budget can't take the keep alone." It did, so the briefing is untrue for a trained army. [Screenshot](2026-12-26-phase12-part1-armory-player/reinforcements-one-wave.png)

Experiments, same orders with different training, each run twice:

| Level and army | Untrained | Padded coats only (3 renown) | Trained as I was |
|---|---|---|---|
| The Last Keep, 18 footmen East | Not won in wave 1; keep at 20, then 10 | **Won in wave 1, both times** | Won in wave 1, both times |
| The Reserve, 17 footmen East | Not won in wave 1; keep at 30, then 20 | Once not won (keep at 10), once won in wave 1 | Won in wave 1, both times |
| Reinforcements, 2 catapults and 7 footmen | Not won in wave 1; keep at 100 both times | not tried | Won in wave 1, both times |
| The Watch, 2 shieldbearers, 2 sappers, 13 footmen | All units lost, keep at 60, both times | not tried | Won both times (with 10 footmen and 6 scouts) |

The finale is close to this even untrained: the rush leaves the keep at 20 or 10 of 150.

An early win also pays the unspent second-wave money as "200 budget left", so the budget goal comes free. Skipping the second wave is rewarded.

### The two extra goals often mean playing the same level twice

"Budget left" wants a small army and "survivors" wants a big one. On levels 1, 5, 6, 8 and 11 I won once cheaply, then sent the same plan again with every coin spent. The second run was a chore, not a new problem. The best levels were those where one clever army got both (Kill Zone, Out of Reach, The Gauntlet, Crossroads).

### The armory stops being a choice

- Footman first (Padded coats, then Sharp swords) was obvious. Footmen are on every level, and nothing else came close.
- All the renown in the game is 57, and one option on every step costs 56. By the end I had bought everything. [Screenshot](2026-12-26-phase12-part1-armory-player/armory-all-bought.png)
- Swapping is free, so picking wrong never matters. That is friendly, but nothing I picked felt like a commitment.

## 3. Confusing

- **Two different "budget left" figures on the victory screen.** One win said "10 budget left" above "Budget: 0". It seems to refund units still waiting to enter. Winning a two-wave level early shows "200 budget left" above "Budget: 0". [Screenshot](2026-12-26-phase12-part1-armory-player/budget-left-mismatch.png)
- **Ticks from an earlier win look like this run's progress.** While replaying, I saw "✓ 20 budget left" beside "Budget: 0". The ticks mean "already earned", but nothing says so. [Screenshot](2026-12-26-phase12-part1-armory-player/ticks-during-run.png)
- **The first win doesn't mention renown earned or the armory.** I had 2 renown and saw no armory button. It appeared only once I had 3, enough to buy something. [Screenshot](2026-12-26-phase12-part1-armory-player/first-win-no-armory.png)
- **Some training has no starting number.** "+15 damage to gates", "+10 damage to towers", "+10 damage a shell" and "Strikes 0.25 s sooner" don't say what the unit does now, and its description doesn't change when you buy them. I couldn't tell if +4 to gates was big or tiny. [Screenshot](2026-12-26-phase12-part1-armory-player/armory-seven-units.png)
- **Giving up step 1 also gives up step 2**, with no warning. The renown does come back.
- **Towers have no damage numbers.** Hovering an archer gives its HP and "quick, light shots", so I couldn't judge whether +10 HP buys one more arrow or three. [Screenshot](2026-12-26-phase12-part1-armory-player/hover-tower.png)
- **The sapper's text undersells it.** "Stops at the first tower beside its road and tears it down, then walks on" sounded like one tower each. Two sappers took down four or more.
- **The catapult's text oversells it.** "From beyond an archer's reach" sounded safe, but on Out of Reach both walked on into arrow range and died. [Screenshot](2026-12-26-phase12-part1-armory-player/catapult-in-range.png)

## 4. Obvious

- How to order units, start, and send more during the assault.
- Which road is dangerous: the range rings do this at a glance.
- What each new unit is for. Levels 4 to 9 each introduce one idea. Plain footmen lost on both Kill Zone and Sappers' Road, so there the new idea really is needed.
- How the armory works. Two buttons a step, the chosen one lit, "Give up" beside it, and the unit's HP, speed and keep damage updating at once.
- The diamonds and "Best" line on the level list.
- What happened when a tower fell: the rubble is clear and satisfying.
- The reserve, once I met it. "Reserve heads for" and "The reserve went up beside West" were plain.

**Best moment:** on my second run of The Last Keep I sent 10 scouts West as bait and 2 catapults East. The reserve went up in the West, and 24 footmen walked in from the East. [Screenshot](2026-12-26-phase12-part1-armory-player/last-keep-lure.png) That is the finale the level deserves, and I only found it because I went back for the survivors goal.

## 5. Dull

- **Clear the road, then stroll in.** Two shieldbearers and two sappers, wait, then a crowd of footmen won Sappers' Road, Crossroads and The Watch. On The Watch the sappers flattened everything on the South road. [Screenshot](2026-12-26-phase12-part1-armory-player/sappers-clear-road.png)
- **Two catapults alone** cleared all of Tar Road and took the keep from 45 to 5 without a loss. They left it at 5 untrained too, so that isn't the armory's doing.
- **Waiting is free.** On levels with no rebuilt gate or second wave, nothing punishes sending the slow units alone and holding the rest back. That is why both recipes above work.
- **Drawing Fire no longer needs scouts.** 12 footmen trained in both steps won it alone. 15 untrained footmen lost, both times, so training removed the lesson.
- **Rally.** I never needed it. I tried it once to see it: it reached two of my ten marching footmen, and the 15 budget would have bought more units.

## 6. Stuck

I was never stuck for long. The nearest I came:

- **Shield Wall, for the survivors goal (4 tries).** I tried footmen after the gate fell, footmen earlier, then extra footmen sent at the last moment to pad the count. Two rams, four shieldbearers and 12 footmen did it. Late padding does partly work, because a unit that has only just stepped on the board counts as a survivor.
- **The Reserve, second wave.** Two shieldbearers and three sappers died after destroying one tower, and 16 footmen didn't scratch the keep. I didn't solve it. I went back and won in one wave instead, which shows that the easy way round is easier than the level.
- **Watching a fight at a gate.** Units stack on one spot and towers hide them, so I couldn't count who was alive. [At the gate](2026-12-26-phase12-part1-armory-player/units-hidden-at-gate.png), [three rams that look like one](2026-12-26-phase12-part1-armory-player/rams-stacked.png)

## What I would change first

1. Rebalance The Last Keep, The Reserve and Reinforcements against a trained army, so wave 1 can't win. Until then, reword the Reinforcements briefing.
2. Decide whether winning before the second wave should pay its budget towards the goal.
3. Say what renown a win just earned, and mark old ticks as "already earned".
4. Show one budget figure on the victory screen.
5. Give gate damage, tower damage and strike time in the unit descriptions.

Not checked: phones and touch, sound, reloading the page to see that training is kept, and every armory option (I bought one side of each step and only looked at the other, apart from Light packs, which I tried and swapped back).

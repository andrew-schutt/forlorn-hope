# Player review: Phase 9 (ship it), 2026-12-13

I played Forlorn Hope as a new player, using only the screen. I didn't read
any source, docs, tests or git history. I drove headless Chrome (GPU, a
1280 × 800 window) with `tools/browser/drive.mjs` and scenario scripts I
wrote, which click the HUD's real buttons. After each order I read the HUD
text, and I took screenshots of the board.

**How I played, and its limits**

- Each `drive.mjs` run starts a fresh browser profile, so saved progress
  doesn't carry over from one run to the next. I opened each level directly
  with `?level=<name>` and played them in campaign order. I checked the real
  unlock flow once on its own: win The Approach from the list, go back, and
  the list shows "1 of 15 won", The Approach "Won" and Two Roads "Next"
  ([11](2026-12-13-phase9-ship-it-player/11-list-after-first-win.png)).
- I pressed "Speed up (2×)" as soon as each assault started.
- A script can't react to what it sees in the middle of a run, so I planned
  each army up front, with one exception: my script could hold back orders
  until the HUD showed a given line (for example "Gates: all broken").
- After most wins I also played one or two **control games**. These are not
  counted as tries. They check whether the lesson was needed (for example,
  would the level fall without the new unit). They are what the "Dull"
  section is based on.

## 1. Per level

| # | Level | Result | Tries | What I think it wanted me to learn |
|---|---|---|---|---|
| 1 | The Approach | Won | 1 | The basic loop: pick a unit, deploy, start. 10 footmen won. |
| 2 | Two Roads | Won | 2 | Rams hit the keep hard. 20 footmen on North lost (keep at 80/120). 4 rams and 8 footmen won. |
| 3 | The Long Way | Won | 1 | A longer road past fewer towers beats a short road past more. Control: the same army on Short lost. |
| 4 | Kill Zone | Won | 1 | Order matters: tough units go in front. 5 rams then 9 footmen won. Control: footmen first, then rams, lost with the keep untouched. |
| 5 | The Gatehouse | Won | 1 | Gates stop footmen, and rams break them. Rams and footmen on the Gated lane won. Controls: the same army on Open lost, and 20 footmen at the gate lost (gate at 214/500). |
| 6 | Drawing Fire | Won | 1 | Scouts sent after footmen soak arrows. Controls: footmen alone lost, and scouts sent first lost. |
| 7 | Shield Wall | Won | 1 | Shieldbearers pull the towers' fire at the gate. 4 rams and 6 shieldbearers won. But see Dull: rams and footmen also won. |
| 8 | Sappers' Road | Won | 1 | Sappers tear down towers beside the road. Controls: footmen alone lost, and footmen plus scouts lost. |
| 9 | Out of Reach | Won | 1 | Catapults outrange archers. Controls: footmen and scouts lost, and shieldbearers and footmen lost. |
| 10 | Heavy Bolts | Won | 1 | Ballistas punish big units, so bring many small ones. 20 footmen won. Control: 6 rams and 2 footmen lost. |
| 11 | Boiling Oil | Won | 2 | Don't crowd the gate: send rams alone, then footmen once the gate is down. Sending everything at once lost (keep at 10/60). Holding the footmen until "Gates: all broken" won. |
| 12 | Tar Road | Won | 1 | Clear the towers that stand over the tar before walking through. 4 sappers then 10 footmen won. Controls without sappers lost. |
| 13 | The Lookout | Won | 2 | Kill the support tower first. 2 sappers and 15 footmen lost (keep at 10). 2 sappers, 10 footmen and 10 scouts won. Control without sappers lost. |
| 14 | The Gauntlet | Won | 1 | Healers paired with tanks. Four shieldbearer + war priest pairs and 4 footmen won. Controls without priests lost. |
| 15 | Reinforcements | **Lost** | 3 | Plan budget across two waves. I couldn't finish it. See Stuck. |

**14 of 15 won. 11 were won on the first try.**

## 2. Confusing

- **Reinforcements: what wave 2 brings.** The briefing says to "keep some
  budget", but not how much budget wave 2 adds. Only at the break did I see
  Budget go from 60 to 180. I couldn't plan wave 1 against wave 2 because I
  didn't know the numbers.
- **Catapults are slower than footmen, and nothing on screen says so.** Out
  of Reach says "send catapults first". In Reinforcements I sent catapults
  first in wave 2, and the footmen overtook them and walked alone into the
  two new towers by the keep
  ([09](2026-12-13-phase9-ship-it-player/09-reinforcements-footmen-outrun-catapults.png)).
  "Send X first" seems to mean "deploy X first". It doesn't mean X arrives
  first. Kill Zone also depends on order, and there rams did lead.
- **The keep ended at exactly 55 HP in all three Reinforcements tries,**
  with three quite different wave-2 armies. I can't tell from the screen
  what limits the damage. It may be a coincidence, or the keep may take a
  fixed amount from each unit that reaches it. The HUD doesn't say how much
  damage each unit does to the keep.
- **"Beside its road" (sapper).** I couldn't tell which towers count as
  beside the road. On The Lookout the lookout sits one row off the road and
  the sapper did tear it down
  ([07](2026-12-13-phase9-ship-it-player/07-lookout-mid-assault-no-rings.png)).
  On Out of Reach, though, the towers are "back from the road". Telling those
  apart on the board means judging distance in perspective.
- **Range rings disappear once the assault starts**
  ([07](2026-12-13-phase9-ship-it-player/07-lookout-mid-assault-no-rings.png)).
  Mid-assault I couldn't see which towers were covering where my units were.
  I didn't try hovering during an assault.
- **Kill Zone's two lanes.** They seem to merge into one road before the
  towers ([03](2026-12-13-phase9-ship-it-player/03-kill-zone-lanes-merge.png)).
  If they do, the lane choice doesn't matter, but the HUD still offers two
  deploy buttons.
- **A unit's description only shows once it's selected.** To compare units
  I had to click each one in turn. The defenders, by contrast, are all
  described at once.
- **Unit limits vary from level to level with no explanation:** "Ram (cost
  30, 4 left)" on most levels, no ram limit on Heavy Bolts, and "Footman
  (cost 10, 20 left)" only on Kill Zone. They're readable, but it isn't
  clear why some levels cap them.
- **A blue badge with a counting number** sits in the bottom-right corner on
  every screen ([01](2026-12-13-phase9-ship-it-player/01-level-list-1000px-desktop-note.png)).
  It looks like a developer tool. I expect it's only in the dev server, but a
  player can see it.

## 3. Obvious

- The level list is clear. It has chapters ("Learning the siege", "Your new
  troops", "Their new defences", "The hard road"), a "Next" banner with the
  briefing, and Won/Next/Locked tags. "How to play" says everything needed
  in five lines.
- The briefings are very direct. Most say outright what to send and in what
  order. Combined with the unit descriptions, the answer was usually in the
  text.
- Gates show their HP in the HUD ("Gates: 500 / 500 HP", then "all
  broken"). Budget, Keep HP, "N on the field, M waiting to enter" and
  "Wave 1 of 2" are all easy to read.
- The ending messages are clear. "Victory! The keep has fallen.", "Defeat:
  the assault is spent and the keep still stands." and the stalled state
  "Your units are spent and the keep still stands. Send more, or restart."
  (which appeared with 10 budget left) all say what happened. "Next level:
  Two Roads" appears after a win.
- On the board, destroyed towers become rubble, damaged towers and units
  show health bars, and unit colours are told apart easily (yellow scouts,
  red footmen, teal sapper).
- Holding units back and deploying mid-assault works, as "How to play"
  promised. Boiling Oil is the level that needs it.

## 4. Dull

- **Two Roads: the lane choice didn't matter.** The briefing says "Choose
  where to strike", but the same army won on North and on South, both in
  about 11 s. The lanes look symmetric
  ([02](2026-12-13-phase9-ship-it-player/02-two-roads-symmetric-lanes.png)).
- **Shield Wall: shieldbearers weren't needed.** 4 rams and 12 footmen won
  just as well as 4 rams and 6 shieldbearers. The level is meant to show
  shieldbearers, but it doesn't require them.
- **The answer is given before the puzzle.** Eleven levels fell on the first
  try, mostly because the briefing names the counter ("send sappers first",
  "send catapults first", "bring numbers, not rams"). From level 6 to
  level 14 each new level was a single-unit lesson. The choice was the
  unit's name, not how many or when. The Lookout and Boiling Oil were the
  only two where my first reading of the briefing wasn't enough.
- **Assaults are short.** At 2× most were over in 7–13 s of real time, so
  once the army was set there was little to watch or decide. Boiling Oil
  and Reinforcements were the exceptions, because they asked for a choice
  during the assault.
- **The Gauntlet's pairs are tedious to enter.** "A war priest right behind
  each shieldbearer" means switching units eight times for four pairs.

## 5. Stuck

**Reinforcements (level 15): lost all three tries.**

| Try | Wave 1 (budget 160) | Wave 2 (budget 180 at the break) | Result |
|---|---|---|---|
| 1 | 4 sappers (kept 60) | 1 catapult, then shieldbearers and footmen until the money ran out | Defeat, keep 55/120 ([08](2026-12-13-phase9-ship-it-player/08-reinforcements-try1-defeat.png)): two of the three new towers still standing |
| 2 | 4 sappers | 3 catapults, then 4 footmen | Defeat, keep 55: every tower destroyed, but nobody left to hit the keep ([10](2026-12-13-phase9-ship-it-player/10-reinforcements-try2-towers-gone-keep-stands.png)) |
| 3 | 4 sappers | 2 catapults, then 8 footmen (10 left over) | Stalled, keep 55: the footmen overtook the catapults and died at the two towers by the keep ([09](2026-12-13-phase9-ship-it-player/09-reinforcements-footmen-outrun-catapults.png)) |

Wave 1 did what the briefing said. The 4 sappers cleared all four first
towers, and the keep dropped only to 115. The trouble was wave 2. Catapults
take the new towers down but don't seem to hurt the keep much, while footmen
run ahead of the catapults and die. What I'd try next: in wave 2, send the
catapults and hold the footmen until the new towers are rubble (as on
Boiling Oil). Or spend less on sappers in wave 1 to have more for wave 2.
Nothing on screen said which of these was right, and I ran out of tries.

On Boiling Oil, try 1 lost only because I sent everything at once. That's
the point of the level, and try 2 fixed it.

## Screenshots

1. [Level list at Chrome's default 1000 px width: desktop-only note and the blue badge](2026-12-13-phase9-ship-it-player/01-level-list-1000px-desktop-note.png)
2. [Two Roads: lanes look symmetric](2026-12-13-phase9-ship-it-player/02-two-roads-symmetric-lanes.png)
3. [Kill Zone: the two lanes seem to merge](2026-12-13-phase9-ship-it-player/03-kill-zone-lanes-merge.png)
4. [The Gatehouse, planning](2026-12-13-phase9-ship-it-player/04-gatehouse-planning.png)
5. [Boiling Oil, planning](2026-12-13-phase9-ship-it-player/05-boiling-oil-planning.png)
6. [Boiling Oil, try 1 lost (everything at once)](2026-12-13-phase9-ship-it-player/06-boiling-oil-try1-defeat.png)
7. [The Lookout mid-assault: no range rings; the lookout is already rubble](2026-12-13-phase9-ship-it-player/07-lookout-mid-assault-no-rings.png)
8. [Reinforcements, try 1 lost](2026-12-13-phase9-ship-it-player/08-reinforcements-try1-defeat.png)
9. [Reinforcements, wave 2: footmen ahead of the catapults](2026-12-13-phase9-ship-it-player/09-reinforcements-footmen-outrun-catapults.png)
10. [Reinforcements, try 2: every tower down, keep at 55](2026-12-13-phase9-ship-it-player/10-reinforcements-try2-towers-gone-keep-stands.png)
11. [Level list after winning The Approach from the list](2026-12-13-phase9-ship-it-player/11-list-after-first-win.png)

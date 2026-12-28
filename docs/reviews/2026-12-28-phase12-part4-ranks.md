# Review: Phase 12, part four (tower ranks and the retune)

- Date: 2026-12-28. Branch `phase-12-ranks` at `ff9da94`, compared with
  `d71b962`, where the last review ended. That range also holds the answers
  to part three's reviews (`621fd6d`, `45fafdd`, `203056c`).
- For a reader who knows TypeScript, not Elm. No code was changed. Every
  experiment ran in a throwaway copy, since deleted.

## In short

Ranks themselves are small, clean and well tested, the simulation and the
drawing are still apart, and no check configuration was touched. The problems
are in what the retune claims:

1. **The Last Keep, the final level, falls to footmen alone after one
   3-renown upgrade**, 20 seeds of 20 (7.1). DECISIONS says no single kind
   wins from Tar Road on, "however it is trained". `SpamTest` misses it
   because it always spends all of wave 1's money in wave 1.
2. **The test that The Last Keep's reserve punishes using one road twice lost
   its control, and the claim no longer holds** (3.2). Five of the six plans
   it lists as losing also lose with no reserve at all.
3. **The tests that justify the unit limits ask much less than the ones they
   replaced**: one win in 20, where it was usually 18 (3.3).
4. **`STATE.md` has five mismatches**, all small (section 1).

## What I ran

| Check | Result |
| --- | --- |
| `elm-test`, everything | 1699 passed, 0 failed (4 min 14 s) |
| Compile `--optimize`, elm-review, elm-format, review-rule tests (21) | clean |
| The Last Keep and The Reserve in Chrome on the GPU, 1280 x 720 at 2x, planning only | load; on The Last Keep's picture the studs are clear and the panel fits |
| Extra armies on levels 12 to 23, 5 to 20 seeds each | sections 3 and 7 |
| Seven deliberate breaks, against every test file but the seven slow ones | section 3.4 |

Not run: `vite build`, `tools/check.sh` (the balance report), `levels.mjs`,
`layout.mjs`, `touch.mjs`, `stress.sh` and the weekly fuzz run.

## 1. STATE.md against the code

`Model`, every `Msg` type and what each `update` does match the tables. `Rank`,
`savings`, `markTower`, the touch rule and `shotLifetime` are described
correctly. Mismatches:

1. **Keep HP "from 40 to 150"** (`keepHp`, under `Battle`). The Reserve has
   185 and The Last Keep 160.
2. **"for example 180, then 200 more"** (`budget`). No level does that now:
   Reinforcements is 160 then 120, The Reserve 170 then 300, The Last Keep
   180 then 340.
3. **"about 100" draw calls on The Last Keep** with every road answered. Studs
   add 56, which makes it about 135 by my count (section 6).
4. **"Reading a level" leaves out `ranks`**, the new function the panel uses.
5. **The panel's new behaviour isn't there.** `Hud.viewDefenders` names the
   towers instead of describing them once the list would pass
   `mostDefenderLines` (7). Only DECISIONS says so.

Stale text elsewhere: `check:quick` is "about 5 s" in `CLAUDE.md` and
`README.md` (twice) and "about 10 seconds" in `CONTRIBUTING.md`, while
OPEN-QUESTIONS says about a minute (7.5).

## 2. Modeling

`Rank` is a three-case union carried by `TowerSite`, `ReserveTower` and
`Battle.Tower`, so a tower can't be without one or have rank 0 or 4. Its
numbers come from one function (`stepsUp`) that the compiler checks for every
case. No record with several `Maybe`s or booleans stands in for a state.

Smaller points, all low:

1. **`Level.ranks` writes the three ranks out by hand.** A fourth rank would
   compile and be missing from the panel. `Tower.all` avoids this for tower
   kinds with its `after` function; ranks have no such list.
2. **Two things are called `maxHp`.** `(Tower.stats kind).maxHp` is only a
   rank I tower's, and `Tower.maxHp rank kind` is the real one. The wrong one
   compiles; only a comment warns. A name such as `rankOneHp` would help.
3. **`Render.Rings.Meshes` now holds a function, and sits in the model.** The
   reason is good and documented (Elm's debugger). But comparing two values
   that hold functions with `==` crashes at run time in Elm. Nothing compares
   whole sessions today; the comment should say not to.
4. Still open from last time, and recorded: a `Burst` shot has two ends that
   must be the same point.

## 3. Changes to tests, fuzzers and checks

`review/`, `package.json`, `.github/`, `elm.json`, `tools/check.sh`,
`tools/quick-tests.sh`, `tools/ci/` and `tools/fuzz/` are **unchanged**. No test
is skipped, no suppression was added and no fuzz run count was lowered.

### 3.1 Every change to an existing test

| File | Change | Verdict |
| --- | --- | --- |
| `Support/Invariants` | The count of mustered units is checked again beside road and kind; a tower's HP is compared with its rank's | Stronger |
| `EnginesTest`, `MarkTest`, `MarkHudTest`, `MainTest`, `StructuresTest`, `touch.mjs` | Tests added; labels follow the new ones; the road click now names its message | Stronger |
| `EnginesTest`, marching distance | "on a straight" added to the name, with a new test for the bend | Neutral |
| `RingsTest` | Ring sizes added. The rim is now read from `Render.Board`, not written out as 0.5 | Stronger, and neutral |
| `CombatTest`, `FixtureTest` | Name the arrow's lifetime | Neutral |
| `ArmoryTest`, `CatapultTest`, `CrossingTest`, `HoldTest`, `LevelTest`, `LookoutTest`, `ReserveTest`, `SapperTest`, `GameFuzzTest`, `LongGames` waves | Give their towers a rank | Neutral |
| `LongGames`, "a siege fills the field" | 400 orders, was 300 | Follows the design |
| `WaveTest`, savings | A coming wave's money no longer counts | Follows the design (owner agreed) |
| `BriefingTest` | New phrases for two levels | Follows the design |
| `GoalTest` | New armies and goals. Tar Road's budget goal went down from 45 to 30; most others went up or stayed | Follows the design |
| `CombinationTest` | Four more roads, training allowed but capped at what plain wins pay; "easier without its key tower" armies replaced on three levels | Stronger |
| `SpamTest` | Every kind at every full training from Tar Road on; a test for each limit | Stronger, but see 3.3 and 7.1 |
| `ParArmyTest`, Tar Road and The Lookout | Four tests became two, each with two armies and the same with/without comparison | About equal. The Lookout's "at most 1" and "at most 2" wins became 0 |
| `ParArmyTest`, Crossroads | Seven armies on two roads became six on the West; the North's are in `CombinationTest`, trained. "Waiting costs" now runs without the mortar | Follows the design, recorded |
| `ParArmyTest`, The Watch | "The lookouts matter" went from one army and "at most 8" to four and 0 | Stronger |
| `ParArmyTest`, The Reserve | Eight plans became seven; the same-road and one-decoy tests keep their no-reserve control | About equal |
| `ParArmyTest`, The Last Keep | Nine plans became seven; two tests narrowed | **Weaker, see 3.2** |
| `ParArmyTest`, four "why ... are limited" tests | Deleted | **Weaker, see 3.3** |

### 3.2 The Last Keep's reserve is no longer shown to matter there (high)

The old test took three plans and checked three things: turning wins, staying
on one road wins 0 of 20, and **staying wins at least 18 when the reserve is
taken away**. The third shows that the reserve is the cause. The new test,
"those that turn win on none of 20 seeds down the road they came by", drops
it. It calls the shared helper `turningAgainstStaying` with The Last Keep
itself as the "without a reserve" level, and then throws that answer away.

I ran the missing part, on 20 seeds:

| Plan (in the test's order) | Staying, as shipped | Staying, no reserve |
| --- | --- | --- |
| 1, 2, 3, 5 and 7 | 0 | **0** |
| 4 (sappers, East) | 20 | 20 |
| 6 (rams, West) | 0 | 19 |

So for five of the seven the reserve makes no difference: those second waves
don't suit that road anyway. Only plan 6 shows what the level is said to teach
("a reserve that can answer only one"). The par army's "loses" entry is plan
2, so it has the same flaw. The Reserve's own version of the test is sound.

The commit message says one of the seven also wins by staying, but not that
the control is gone. It also says the "saving everything" test is "no longer
tried down the South road". That test also stopped trying *nobody* in wave 1.
I tried that: down West, two armies win 0 as shipped and 20 with no reserve,
so the case could go straight back in.

### 3.3 The limits' tests ask for less than those they replaced (medium)

The commit says `SpamTest`'s "every unit limit from Tar Road on is needed"
does what the four deleted tests did "for all 22 limits". It covers more
limits, but asks less of each. Three of the old four wanted at least 18 wins of
20 without the limit, and the fourth exactly 20. The new one passes with
**one**. What the armies really score without the limits:

- 18 of the 22 win 20 of 20;
- Tar Road's footmen win **6**, its scouts 12, The Lookout's footmen 11, and
  Down the Barrel's footmen **5**.

OPEN-QUESTIONS calls 5 of 20 "a gamble, not a plan" on The Marksman, yet the
same rate is the whole case for a limit on Down the Barrel. Put a floor in the
test, or say in DECISIONS why a gamble is enough.

The test also lifts all of a level's limits at once. The Reserve's priest army
uses 21 footmen where 18 are allowed, so the test can't tell which limit
stopped it. I lifted each limit alone and all 22 counts stayed the same, so
the limits are right; the test just doesn't prove it.

Hard rule 6 wants the owner's approval for deleted or loosened tests, recorded
in DECISIONS. I found no such record for 3.2 or 3.3.

### 3.4 Breaking the new code on purpose

I ran these without the seven slow test files (spam, combination, par-army,
goal, long-game and the two fuzz files).

| Break | Caught? |
| --- | --- |
| A reserve tower loses its rank when it joins | Yes |
| A lookout's speed-up multiplies with the rank's | Yes |
| The panel ignores later waves' ranks | Yes |
| **No studs are ever drawn** | **No.** The test checks `studCount`, not that anything uses it |
| Towers are described up to 8 lines, not 7 | No. The Watch has 8; perhaps `layout.mjs` notices |
| A sapper that walks to another tower also keeps its wait | No |
| A destroyed tower's text loses its rank | No |

The studs are how the player sees a rank on the board, so the first gap is
worth closing (medium). The rest are low.

## 4. Simulation and rendering

**Clean.** No `Game.*` module imports `Scene3d`, `WebGL`, `Browser` or `Html`.
A rank's HP and speed are in `Game.Tower` and `Game.Battle`; `Render.Structures`
only turns a rank into studs, and `Hud` only words it. The rule that a tap
doesn't mark a tower is in `BoardView`, which is right: it is about input, not
about the game. The board's rim is now one constant.

## 5. Game-loop safety

**Unchanged and sound.** `Game.Clock` clamps a frame to 250 ms and runs at most
5 ticks, or 10 at 2x speed. Hiding the tab pauses during an assault. All are
tested (`ClockTest`, `MainTest`). The needless search when no tower is marked,
raised last time, is gone.

## 6. Draw count

- Board tiles are merged by colour. Range rings are built once per level,
  outside `view`: the list of meshes is computed when the level starts, and the
  function kept in the model only picks from it.
- Shots are still capped at 32, and `assaultUnderWay` clamps each by its own
  look's lifetime. A cannon's ball is now two draw calls and stays for 20
  ticks, so it holds one of the 32 places longer. The cannon reloads far more
  slowly than that, so it doesn't add up.
- **Studs are 2 or 3 draw calls a tower, every frame** (low). By the file's
  own count of 3 parts a tower, The Last Keep with all 23 towers goes from
  about 80 calls to about 135. They never move, so one mesh a rank would do.
  Nothing in DECISIONS says `stress.sh ... last-keep` was run again after studs
  were added. It should be.

## 7. Anything else

### 7.1 Footmen alone win The Last Keep (high)

DECISIONS: "From Tar Road on, no army of a single kind wins, however it is
trained." The level's comment says the player needs "an army for each" road.
This plan wins 20 of 20:

- footmen with the first upgrade of step one ("Padded coats", 3 renown);
- wave 1: 10 footmen down the South road, keeping 80 of the 180;
- wave 2: every footman the money buys (42) down the East road.

| Footmen's training | In wave 1, South | Wins of 20 |
| --- | --- | --- |
| None | 8, 10, 12, 14, 16 or 18 | 0 |
| Padded coats only (3 renown) | 10 | 20 |
| Both steps, former and former (8 renown) | 10, 12 or 14 | 20 |
| Both steps, former and latter (8 renown) | 10 | 20 |

With both steps, 40 footmen in wave 2 are enough and 36 are not. Ten is exactly
`fewestToRead`, so ten cheap units pull the whole reserve to the South road.

`SpamTest.winsAlone` can't see it. It orders as many as the money buys in
*every* wave, so wave 1's money is always gone before wave 2. Only one split of
the money is tried, and it isn't the best one. Limiting footmen there (as on
The Reserve; the par army uses 35) or changing the East road would fix the level; the test should
also try sending about ten units, and about half the money, in wave 1.

I tried the other kinds the same way on The Last Keep, and every kind on The
Reserve and Reinforcements, with full training and several splits: none wins.
One kind split evenly over the roads is not a problem either. Two
single-kind cases won 1 of 20, on Falling Fire and The Marksman, where
`SpamTest` plays 5 seeds.

### 7.2 A trained army still takes Reinforcements in wave 1 (medium)

The roadmap (Phase 12, item 6) asks that "no trained army should take
Reinforcements, The Reserve or The Last Keep in wave 1". On Reinforcements, 2
sappers and 11 footmen, the whole first budget, win in wave 1 on 18 of 20 seeds
with both steps on both kinds (16 renown). Plain wins have paid 14 by then, so
it takes two extra goals. OPEN-QUESTIONS admits this only for The Last Keep.
Add Reinforcements there, or correct the roadmap.

### 7.3 On a touch screen the panel gives the wrong instruction (low)

`Hud.sapperText` says "Click it (or press the Sappers button) to send your
sappers for it", and for the marked tower "click to let it be". Since `621fd6d`
a tap does neither. A phone player who follows the first half sees nothing
happen, and the second text doesn't mention the button at all.

### 7.4 A tower's number can change when wave 2 comes (low)

`Game.markable` numbers the towers that stand now, in the order an army meets
them. A fallen tower keeps its number, as documented, but a new wave's towers
are put in the same order. So a marked "Archer tower 2" can become "Archer tower
3" at the break, and a lone "Storm spire" can become "Storm spire 1". The mark itself stays on the
right tower.

### 7.5 The quick check is slower still (low)

`SpamTest` and `CombinationTest` together took 70 s here on ten cores (330 s of
processor time). Neither is in the slow list of `tools/quick-tests.sh`, nor
among CI's separate parts (`tools/ci/check-part.mjs`), so both land in "rest",
with a 30-minute limit. OPEN-QUESTIONS leaves the quick check to the owner,
which is right. Giving them a CI part of their own weakens nothing.

### 7.6 Part three's findings

All answered in code: the free blows from switching the mark, taps that gave
orders, "click to let it be" after the game, the renumbering when a tower
falls, the three copies of the rim, and the tests that missed what they
claimed. The Marksman's single-kind wins are gone too, by limits on footmen,
scouts and shieldbearers.

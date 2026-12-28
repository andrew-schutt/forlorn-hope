# Independent review: Phase 12, part two: Hold and Charge

- Date: 2026-12-27
- Branch: `phase-12-entries`, at commit `72ad97a`
- Range reviewed: `eb68e0e..72ad97a`: the fixes after part one's two
  reviews, the repair of the weekly fuzz run, the plan for the new towers,
  and Hold and Charge.
- What I read: `Game.elm`, `Session.elm`, `Clock`'s stepping code,
  `BoardView.elm`, `Render.Entries` and `docs/STATE.md` in full; most of
  `Main.elm`; and the whole diff of `src/`, `tests/`, `review/` and `tools/`.
  I did not re-read `Game.Battle`, whose code did not change in this range
  (one comment did).
- What I ran, in separate copies of the repo:
  - `elm-test`: 1,485 passed. The review-rule tests: 21 passed. `elm-review`,
    `elm-format --validate` and the `--optimize` compile: clean.
  - `touch.mjs`: passed. `layout.mjs` on Two Roads, Crossroads, The Last Keep
    and The Reserve: 36 of 36.
  - Nine deliberate breakages (3.2), a few throwaway tests, and screenshots
    with every road holding rams.
- What I did not run: `vite build`, `tools/check.sh`, `levels.mjs`,
  `stress.sh`, the balance report or the weekly fuzz run. I did not read the
  player review that appeared in `docs/reviews/` while I worked.

Severity: **High** (a bug players will hit, or a check weaker than it
claims), **Medium** (wrong in a rarer case, or a doc that misleads),
**Low** (tidy-up or design note).

## Summary

No High findings. The rules in `Game` are small, pure and easy to follow, the
random-game fuzzers use the three new actions, and no existing test was
deleted or skipped.

Worth fixing before merge:

1. **The status line says "Your units are spent" while units are held**, if
   a gate is being rebuilt (Medium, 7.1). Reproduced.
2. **Seven of nine deliberate breakages passed the quick tests** (Medium,
   3.2). Two of them, which I also ran against the slow tests, passed those
   too: held units not counting as budget left, and a charge jumping the queue.
3. **`STATE.md` leaves the two new fields out of `Game`'s record, and its
   rule for losing is now wrong** (Medium, section 1).
4. **`DECISIONS.md` states a scoring change that isn't in the code**
   (Medium, 7.2).

---

## 1. STATE.md against the code

The `Model`, `Screen`, `Session` and `Effect` types match, and so do all
`Msg` constructors, the new `HoldEntry`, `OpenEntry` and `ChargeEntry`
included. The mismatches:

**1.1 (Medium) `Game`'s record lacks `holding` and `musteredUnits`.** The
type block that ends at line 459 (`bought`) shows the whole record, but
`State` in `src/Game.elm` (lines 104–105) has two more fields. They are
mentioned only in prose, about 250 lines later.

**1.2 (Medium) Step 10 of the tick (line 821) ignores mustered units.** It
says a wave ends when no units are on the field and "none are waiting", and
that the game is lost when the field is clear and nothing can be bought. In
the code (`step` and `decide`), both also need nobody mustered. As written,
a player with only held units and no money has lost; in the game they are
stalled. "Waiting" is also ambiguous here: `Battle.waiting` leaves mustered
units out and `Game.waiting` includes them.

**1.3 (Low) `orders` in the planning phase and the break** (from line 504)
are described as the units paid for. Those sent to a road that holds are not
in them.

**1.4 (Low) Two rows of the message table are out of date.** `DeployToLane`
(line 332) doesn't say the unit is held if the road holds. `TakeBackOrder`
(line 340) doesn't say held runs come last and are marked ", held".

**1.5 (Low) `Render.Entries` isn't mentioned at all.** The part on what is
drawn says nothing of the banners or the held units, and its count of about
100 draw calls on The Last Keep (line 268) is from before both.

**1.6 (Low) The `Assault Stalled` row (line 670) is hard to follow.** "The
HUD then says 'Your units are spent…'" comes straight after a sentence about
waves before the last, where that text is never shown.

## 2. Modeling

**2.1 (Medium) "Units mustered at a road that is open" can be written.**
`State` holds two loose lists, `holding : List Lane` and
`musteredUnits : List Order`. Nothing in the types ties them together, so
these are representable: units mustered at an open road (they could never
charge, since the button is hidden), a road listed twice as holding, and an
order for a road the level doesn't have. `hold`, `open` and `release` avoid
all three today, and the fuzz invariants check the first.

A type that rules it out would be one entry per road, like
`{ kind: "open" } | { kind: "holding", mustered: Order[] }`. The cost is that
the order in which units were sent across different roads is lost; only the
queue display uses it.

**2.2 (Low) The place of a held order is worked out in two modules.**
`Game.waiting` is "marching, then mustered". `Game.takeBack`,
`Hud.viewQueue` and `Hud.viewBattleCounts` each split it again by counting
the marching ones. If the order of that list changed, the "−" button would
name the wrong place. A function in `Game` that returns the two parts would
remove the arithmetic from the HUD.

**2.3 (Low) Three new "can't happen" fallbacks,** which `CLAUDE.md` asks
new code not to add: `shellNumber` and `healNumber` in `Game.Armory` (they
would show the player "none"), and `heading` in `Render.Entries` (it would
face east).

`Phase`, `Break`, `Clock` and `Aim` are good uses of custom types and did
not get worse.

## 3. Checks and tests

**3.1 What changed since `eb68e0e`.** Nothing was removed, skipped or
ignored, and no fuzz run count went down. In full:

| Change | Verdict |
| --- | --- |
| `NoRenderingInGame` forbids four more modules, with a test | Stronger |
| `Support.Invariants`: random games hold, charge and open; four new rules | Stronger, but see 3.3 and 3.4 |
| `GameFuzzTest`: three new actions | Stronger |
| `layout.mjs` plays with a fully trained army and fails if it isn't | Stronger, but see 3.5 |
| `touch.mjs`: new Hold and Charge check | Added |
| New: `HoldTest`, `HoldHudTest`, `EntriesTest`, `LongGamesTest` | Added |
| New tests in `ArmoryTest`, `CampaignTest`, `ArmoryScreenTest`, `MainTest` | Added |
| `ArmoryScreenTest` (goals line) expects diamonds, not ticks | Design change, named in the commit |
| `TelemetryTest` (`level.won`) expects two more details | Stronger |
| `MainTest` (victory with an order queued) also checks "Budget: 35" | Stronger |
| `CatapultTest`, `PriestTest`, `UnitAbilityTest` | Follow a changed function signature only |
| Weekly sieges: gates of 1,000,000,000 HP (was 100,000), money for 300 average units (was 600 of the cheapest), 10,000 ticks (was 9,000), tar removed from dropped roads | Setup changed so the games work again; the number of games and the rules checked are the same. Recorded in `DECISIONS.md`, which doesn't say whether the owner approved it |

**3.2 (Medium) Seven of nine deliberate breakages passed the quick tests.**
I ran every test file except the six slowest (`GameFuzzTest`,
`AllLevelsFuzzTest`, `ParArmyTest`, `LongGamesTest`, `SpamTest`, `GoalTest`):

| Breakage | Caught? |
| --- | --- |
| A break between waves opens every entry | Yes (`HoldTest`) |
| A wave ends with units held | Yes (`HoldTest`) |
| `savings` leaves out held units | **No, nor by the six slow files** |
| A charge goes in ahead of those already walking in | **No, nor by the six slow files** |
| Held units don't count as `bought` | **No** (I stopped the slow run before it finished, so it may be caught there) |
| Held units are never drawn | **No** |
| Held units are still drawn after the game ends | **No** |
| Banner colours swapped | **No** |
| `Render.Entries` isn't in the scene at all | **No** |

The first two misses matter most. `savings` decides the "budget left" goal,
so it pays renown. The charge order is the feature's promise ("in the order
they were sent"): `HoldTest` only ever charges into an empty queue. `bought`
decides unit limits and where the reserve goes. For the drawing, a pure
function saying who is drawn where and which colour each banner has would be
testable, as `Render.Bars.bars` already is.

**3.3 (Low) The weekly siege's "field fills" check no longer measures the
games it plays.** `fills` in `Support.LongGames` deploys the campaign's first
army with no holding and an untrained army, but the games now hold up to two
roads for up to 600 ticks each. I replayed six random sieges on two levels
with the holds: The Gatehouse filled 6 of 6 either way, The Reserve 6 of 6
without the holds and 5 of 6 with them. The 30% threshold is still met
easily, so this is about the check saying what it means.

**3.4 (Low) One new invariant is weaker than its text.** "A mustered unit
entered the field without a charge" (`Support.Invariants`, line 484) only
compares counts: units after must be at most units before plus those
marching. A held unit slipping in while others are marching would pass.

**3.5 (Low) `layout.mjs` never presses Hold.** Holding adds a Charge button
per road and ", held" to every queue entry, so the panel at its fullest isn't
checked. I tried it by hand with every road holding: nothing was cut off
sideways, and at 1280×720 every button stayed in view. The Last Keep's panel
content grew by 22 px (765 to 787, in a 720 px panel).

**3.6 (Low) The quick check isn't quick any more.** `tools/quick-tests.sh`
took 61 s here, against "about 5 s" in `README.md` and `CLAUDE.md`.
`LongGamesTest` alone took 24 s (its docs say about 15) and isn't on the
script's list of slow files.

## 4. The simulation/rendering split

Clean. No module under `src/Game/`, nor `Game.elm`, imports `Scene3d`,
`WebGL`, `Browser` or `Html`, and the review rule enforces it.
`Render.Entries` only reads the game. `Session` passes the three new messages
straight to `Game.hold`, `Game.open` and `Game.charge`, and the HUD asks
`Game.canCharge` instead of deciding for itself. I found no game rule in
`Render.*` or `Main`.

## 5. Game-loop safety

Unchanged and sound:

- Frame deltas are clamped to 0–250 ms, and NaN counts as 0
  (`Clock.accumulate`).
- Ticks are capped at 5 a frame, or 10 at 2× speed.
- Hiding the tab pauses the clock during an assault, and the player resumes.
- Tests cover these (`ClockTest`, `MainTest`). As the project notes say, the
  browser subscription itself can't be simulated in a test.

Holding fits in well: with only held units left, the assault is `Stalled`, so
no frames are requested and no time passes. The fuzz rules cover this state.

## 6. Draw count

- Static board geometry is still merged into five meshes, built once per
  level in `LevelInPlay`, never in `view`.
- Bolts are capped at 32 and units on the field at 200.
- Banners and held units use shared shapes, so no mesh is built per frame.

**6.1 (Low) Held units come on top of the 200-unit cap, and the speed check
hasn't been run with them.** Up to 15 are drawn per road, each of 3 or 4
parts, plus 2 parts per banner. By count that is up to about 185 more draw
calls on The Last Keep. That is bounded and probably fine, but `stress.sh`
calls its `last-keep` mode "the most the game draws", and that is no longer
true.

## 7. Anything else

**7.1 (Medium) The wrong status text while a gate is rebuilt.** In
`Hud.runningStatusText` (line 649), an empty field with a broken gate shows
"Your units are spent and the defenders are rebuilding. Send more before the
gate closes, or restart." It checks the units on the field and those
marching, but not those held. I reproduced it on Crossroads: hold North with
a footman, send a shieldbearer and seven rams down West, and wait. The gate
is down, one footman is held, and the player is told their units are spent.
Breaking one gate and then charging is just what this feature is for, and
the text hides the Charge button's purpose at the moment it matters.

**7.2 (Medium) `DECISIONS.md` describes a rule the game doesn't have.**
"Phase 12, the new towers" says "An early win no longer counts the next
wave's unspent money" and that this reverses part one's choice.
`Game.savings` still adds the budget of every wave to come, and the goals
tooltip tells the player so. `OPEN-QUESTIONS.md` still lists it as a question
for the owner. Mark the decision as agreed but not built, and close the
question.

**7.3 (Low) Held units overlap, and big ones stand on the road.** The places
in `Render.Entries.places` are 18 cm apart front to back and 30 cm side to
side. A ram is 86 cm long and 36 cm wide. In a screenshot, five held rams
look like one wooden block. The front ram's nose reaches 40 cm into the
road's first tile, so it looks as if it has already entered, and one in the
back rank would stick out 32 cm past the ground. `EntriesTest` says "held
units stand outside the board", but it checks only their centre points.

**7.4 (Low) Hold stays enabled after the game is over.** Deploy and Charge
are disabled by then, but the Hold button in `Hud.viewEntry` has no disabled
state, so it can be clicked and does nothing.

**7.5 (Low) A screen reader doesn't hear how many are held.** The Charge
button shows "Charge (3)", but its `aria-label`, "Charge from North",
replaces that text. Adding the count to the label fixes it.

**7.6 (Low) A charge can't be stopped with one press.** While a road holds,
its Hold button sends "open". To stop the units of a charge still outside,
the player must press it twice, and the first press lets everyone in. With
the clock running, one or more may enter in between. `Game.hold` supports
stopping them directly, and `HoldTest` tests that, but no button reaches it.

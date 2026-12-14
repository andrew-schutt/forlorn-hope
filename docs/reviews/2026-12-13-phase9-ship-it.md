# Independent review: Phase 9, "Ship it"

- Date: 2026-12-13
- Branch: `phase-9`, at `22d566a`
- Range reviewed: `66a589c..22d566a` (23 commits: the Phase 8 review and
  player-review fixes, the Phase 9 design answers, the five groundwork
  commits, saved progress, the level select, hosting, page polish, the
  no-WebGL message, the desktop-only note, accessibility, and the Safari
  measurement)
- Written for a reader who knows TypeScript but not Elm.

## How this was checked

- Read the code before the docs: `src/Main.elm` in full, the new modules
  `src/UnitChoice.elm` and `src/SavedProgress.elm`, `src/Game/Campaign.elm`,
  `src/LevelInPlay.elm`, `src/Game/Clock.elm`, the changed parts of
  `src/Game/Level.elm`, `src/Game.elm` and `src/Render/*`, plus `main.js`,
  `index.html`, `public/style.css`, `.github/workflows/check.yml`,
  `tools/check.sh`, `tools/ci/deploy-guard.mjs` and the new browser scripts.
  Then compared `docs/STATE.md` line by line against them.
- For the checks: listed every test, fuzzer, tool and `review/` change in
  the range (`git diff 66a589c..HEAD`), read each commit's test diff with
  whitespace ignored (the fixture commit `9856d22` re-indents ~2,000 lines;
  `-w` shows the real changes), and counted tests per file before and after.
- Built the hosted version the way CI deploys it
  (`vite build --base /forlorn-hope/`, into a scratch folder) and confirmed
  the favicon, stylesheet and script links get the `/forlorn-hope/` prefix,
  and that `vite-plugin-elm` compiles with `--optimize` in a build.
- Ran the full `npm run check`: it passed (the details are at the end of
  section 7).
- Did not run the browser scripts (`levels.mjs`, `progress.mjs`,
  `focus.mjs` and so on) or the Safari run, so those results in the commit
  messages and `OPEN-QUESTIONS.md` are the author's, not verified here.
- No code was changed.

Severity: **High** = wrong behaviour, or a check that no longer guards what
it claims; **Medium** = a real gap worth fixing this phase; **Low** =
tidy-up or a note for later.

---

## 1. STATE.md vs reality

The `Model`, `Screen`, `LevelList`, `Session` and `Effect` types, the flags
and all 17 `Msg` constructors match the code. Every row of the message
table matches `updateLevelSelect` and `updatePlaying`, including the
subtle cases: `ResetProgress` does nothing unless the question was asked,
leaving the list forgets the question, a tab-hidden pause doesn't replace a
player's pause (`Clock.pause` keeps the first reason), and progress is saved
only when the list of won names changes (`updateWithEffect`). The
`Clock`, `UnitChoice`, `LevelInPlay` and `Level` sections are accurate.

Mismatches:

1.1 **Medium. "No commands (side effects) are ever produced."**
(STATE.md, end of the Subscriptions section.) No longer true. Since
`9a9c644`, `Main.update` turns `SaveProgress names` into a `Cmd` through
the `saveProgress` port (`Main.perform`). STATE explains the port
correctly in its own section a page earlier, so the two parts of the
document now contradict each other. A reader checking "does this app do
anything outside itself?" would read the wrong one first.

1.2 **Medium. "Progress is lost on reload (the owner's choice; saving it
would need a port)."** (STATE.md, the `Campaign` bullet.) No longer true:
progress is saved to `localStorage` and restored through the flags
(`Campaign.restore`). The bullet also doesn't list `restore`, `reset` or
`wonNames` among `Campaign`'s operations, though they're described in other
sections.

1.3 **Low. The TypeScript description of `screen` is out of date.**
STATE.md line 39 says `screen` is
`{ kind: "choosingLevel", seed: Seed } | { kind: "playing", session: Session }`.
`ChoosingLevel` now holds a `LevelList` record, `{ seed, confirmingReset }`
(`Main.elm` lines 80–83). The Elm block just above it is right.

1.4 **Low. The `ToggleFrameTimeReadout` row** says it is sent when "the
'Show/Hide frame time (F)' button is clicked" without saying that the
button exists only when `devControls` is true (the dev server). The
`Model` block mentions `devControls`, but the table is where a reader
looks up what each button does.

1.5 **Low. The `PointAtTile` row** says "The line keeps its space when
empty so the board doesn't move". Since Phase 8 the board is beside the
panel, not under it, so the line can't move the board. The real reason in
the code (`Main.viewHud`, the comment above `hover-line`) is that the line
is last in the panel, so a long description pushes nothing down. A small
point, but the reason given is wrong.

1.6 **Low. `Main.Flags` is described as a record readers could use.**
STATE says `Main.init` decodes "into a `Main.Flags` record". `Flags` is
private (`Main` doesn't expose it). That's fine, since tests pass raw JSON
now, but STATE could say it is internal.

---

## 2. Modeling

The groundwork step did what the roadmap asked:

- `Level` now stores units and lanes as "a first one and the rest"
  (`Game.Level.Checked`), so `Level.firstUnit` needs no fallback.
- `UnitChoice` (opaque: the units before it, the selected one, the units
  after it) makes "a selected unit the level doesn't offer"
  impossible to build.
- `Main.updateLevelSelect` and `Main.updatePlaying` list every message,
  with no catch-all.
- `Campaign` stores a count, so "level 3 won while level 2 is locked"
  can't be written.

What's left:

2.1 **Low. `Game.Status` is compared with `==` in five places in `Main`,
which avoids the exhaustiveness check the groundwork was aiming for.**
`updatePlaying` (`PauseGame`, `ChangeSpeed`), `wantsAnimationFrames`, and
`viewHud` (the Pause button and the speed button) all ask
`Game.status game == Assault`. In TS terms, that's an `if (status ===
"assault")` instead of a `switch` that must handle every case. If a status
is added (Phase 10 might add one), these five sites compile unchanged and
quietly treat it as "not the assault". `recordVictory`, `rangeRings` and
`battleEntities` do it the exhaustive way, so the two styles now sit side
by side.

2.2 **Low. `Status` carries no data, so the HUD has to re-derive facts and
fall back.** `Main.runningStatusText` (lines 981–985) looks up the coming
wave with `Level.laterWave next ... |> Maybe.withDefault False`. During
`BetweenWaves` the coming wave always exists, so the `Nothing` branch can't
happen. It's an old line (from Phase 6, edited in Phase 8), not a new
catch-all, but it's the kind the roadmap wants gone. `BetweenWaves` could
carry the coming wave, or `Game` could expose it, and then this fallback
would go away.

2.3 **Low. `LevelList.confirmingReset : Bool` can be true when there is
nothing to reset.** `AskToResetProgress` sets it with no check that
anything is won. The view hides the question when nothing is won, and
`ResetProgress` would only reset an empty campaign, so nothing breaks
today. A `ResetQuestion` type (`NotAsked | Asking`) wouldn't help much
here. The simpler fix is to ignore `AskToResetProgress` when nothing is
won, which matches the view.

2.4 **Low, already planned. Unit limits are still a
`List ( UnitKind, Int )`.** Duplicates are caught by `fromDefinition`
(`UnitLimitedTwice`), but the checked `Level` keeps the list, so "two
limits for rams" is still a value the type allows. DECISIONS ("Elm idioms,
gradually") schedules the record-per-kind change for Phase 11.

2.5 **Low, carried over. `Unit.abilityCooldown` exists on every unit**,
though only catapults and priests use it ("stays 0 for other units",
STATE). `Unit.action`'s `Attacking { gate : Tile }` names a gate that may
already have fallen. The step handles both, but neither is ruled out by
type. These are older notes, listed so the Phase 10 groundwork can pick
them up.

2.6 **Low. `Level.fromDefinition`'s error branch relies on a comment.**
`( _, _, found ) -> Err found` with "`found` is never empty here": true
only while `problems` keeps reporting `NoUnits` and `NoLanes`. If either
check were ever removed, an empty units list would give `Err []`, a
rejection with no reason. This is already guarded: LevelTest's
`rejects "a level with no units to deploy" NoUnits` and
`rejects "a level with no lanes" NoLanes` would fail first. So this is a
note on why the comment is true, not a gap.

---

## 3. Weakened checks

`review/` (the rule set, `review/elm.json` and the custom rule) is
unchanged in the range. `elm.json` is unchanged. No test file lost tests
(counted per file, before and after); no `Test.skip`, `Test.only` or
`todo` was added; no fuzz `runs` count or fuzzer range changed.

Every test change, by commit:

| Commit | Change | Verdict |
| --- | --- | --- |
| `fd4c307` | ParArmyTest's "footmen are limited to 20: 24 split ... won 12 of 50" renamed "footmen are limited to 20", with the history moved to a comment | Same check (`Level.unitLimit Footman Level.killZone == Just 20`). The old name promised something the test didn't check; the rename is honest. Not a weakening |
| `fd4c307` | New `fixturesAccepted` tests in 11 modules; PickingTest corner checks restored for each board shape; new framing fuzz test; layout check added to CI | Tightenings |
| `32c537a` | New WaveTest group (3 tests), new MainTest resize test; UnitsTest reads the lane and tar colours from `Render.Board` instead of copies | Tightenings. The colour test now can't drift from the drawing |
| `895ab01` | New MainTest "Restart selects the level's first unit again" | New test for a design change (owner's choice), stated in the message |
| `41936dc` | MainTest's init tests pass flags as JSON; four new bad-flag tests | Same expectations; new tests |
| `5071e27` | New LevelTest "a level's first unit is the first it lists" | New test; no other test changed |
| `3935ed3` | New UnitChoiceTest (4 tests incl. a fuzz test), new MainTest test; two tests read the selection through `UnitChoice.selected` | Same expectations |
| `9856d22` | Every fixture now goes through `Support.Levels.build/accept/describe`, which fails the test on a rejected definition; "fallback isn't used" tests renamed; `Support.LevelsTest` added | A real tightening: before, a rejected fixture silently became another level. I read the whitespace-free diffs of GateTest and GameFuzzTest: the assertions are unchanged, now wrapped in `build`. One remaining fallback (the three-level test campaign in `Support.Levels.named`) is guarded by a test that each kept its own name |
| `9a9c644` | New CampaignTest group, SavedProgressTest, LevelTest unique-names test, MainTest saved-progress group, MainProgramTest reset flow | New tests |
| `eb9048d` | New level-select tests; `tools/browser/levels.mjs` now reads level names from `li.level button` instead of "every button except Show/Hide" | The selector is narrower but more exact: the old one would have picked up "Reset progress" as a level name. Stated in the message. Not a weakening |
| `8a8c4e5` | MainProgramTest "the frame-time readout is hidden at first and toggled by its button" becomes "with developer controls (the dev server), ..." and turns `devControls` on first; new "not shown in the hosted game" test | A design change (owner's choice: hosted build hides the button), stated as such in the message. The old checks still run, now with the dev flag; the new test covers the hosted case |
| `c0409d7` | New MainTest live-region test; `focus.mjs` added to CI | Tightenings |

CI: `check.yml` gained five browser checks (layout, progress, no-WebGL,
desktop-only, focus) in the `levels` job and a `deploy` job. The `npm run
check` job is unchanged. `tools/check.sh` gained `deploy-guard.mjs`.
These are all additions.

**Nothing was removed, skipped, loosened, narrowed or ignored without
being stated.** The two changed expectations (the Restart test and the
frame-time test) are design changes the owner chose, and both commit
messages say so. The PickingTest loosening from Phase 8 (`3919657`, before
this range) is now marked approved in DECISIONS' table (`895ab01`). The
table doesn't record the frame-time test change. It isn't a loosening (the
same checks run with the flag on), so arguably it doesn't belong there,
but CLAUDE.md asks for any test whose expected behaviour changed to be
named in the report.

---

## 4. The simulation/rendering split

4.1 No `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, `Html` or
any `Render.*` module. The only non-`Game` imports in `src/Game*` are
geometry and units packages (`Length`, `Point2d`, `Polyline2d`, and so on)
and `Random`. `NoRenderingInGame` enforces this, and `review/` is
unchanged.

4.2 The new app modules are on the right side. `UnitChoice` and
`SavedProgress` are pure (`SavedProgress` imports only `Json`).
`LevelInPlay` imports `Render.Board`, which is correct for a wiring module
and is why it is on the rule's forbidden list for `Game.*`.

4.3 **Low. Some campaign and presentation decisions sit in `Main`.** None
of them is a simulation rule, but listed so the split stays deliberate:

- `Main.recordVictory`: "a won game records a win in the campaign". It's
  one line calling `Campaign.recordWin`, so the rule itself is in
  `Game.Campaign`.
- `Main.rangeRings`: which towers show rings in which phase. This is a
  display choice, and it's tested.
- `Main.hoverText`, `viewDefenders` and `runningStatusText` build HUD
  sentences from `Game` and `Level` queries (`Game.spedUpBy`,
  `Level.firstWaveOf`, `Level.laterWave`). Since `32c537a` the wave facts
  come from `Level`, not from `Main` indexing lists itself, which was the
  Phase 8 finding.
- `PauseGame` and `ChangeSpeed` only during the assault are UI rules about
  the clock, not the game. That's fine.

`Render.Bars` decides "hurt means HP below max", and `Render.Structures`
decides "draw shorter as HP falls". Both are display choices that read
game state, not rules. I found no game rule in `Render.*` or `Main`.

4.4 **Low. `Game.Level` now holds presentation text:** `chapters` (titles
such as "Learning the siege") and, since earlier phases,
`gateDescription` and `tarPitDescription`. It isn't rendering, so the rule
allows it, and keeping the chapter list beside `Level.all` lets a test
check that they agree (it does: LevelTest "the chapters hold every
built-in level once, in campaign order"). This is worth a line in
DECISIONS if the plan is to keep the player-facing text in `Game.*`.

---

## 5. Game-loop safety

All in place, all tested, unchanged in this range except for wiring:

- **Delta clamp.** `Clock.accumulate` clamps each frame's delta to
  0–250 ms. NaN and negative values count as 0 (`sanitize`).
- **Tick cap.** At most 5 ticks per frame (10 at 2× speed). Extra time
  is dropped, not caught up, and the leftover is always less than one
  tick. ClockTest checks this with fuzz tests over `Fuzz.float`, NaN and
  ±Infinity included, at both speeds.
- **Pause when hidden.** `TabVisibilityChanged Hidden` pauses the clock
  during the assault (`Main.updatePlaying`). A paused clock runs no ticks
  (ClockTest fuzz), and `wantsAnimationFrames` stops the animation-frame
  subscription while paused, while planning, between waves, while stalled
  and after the end (MainTest "when animation frames are subscribed to",
  including the hidden-tab case and a hidden tab while the player had
  already paused). Coming back doesn't resume by itself; the player
  presses Resume, which is documented.
- elm-program-test can't drive `Browser.Events`, so the subscription
  wiring itself is checked by playing, as CLAUDE.md says. The decision
  function is unit-tested.

One gap, already known: a hidden tab while *planning* doesn't pause, but
nothing moves while planning, so there is nothing to protect. If the
frame-time readout is on, frames keep arriving while planning; the
browser stops them in a hidden tab anyway.

---

## 6. Draw count

- **Static geometry is merged.** The board is one mesh per colour (ground,
  grass, lane, tar, spawn), built once in `LevelInPlay.start` when a level
  is chosen, never in `view`. LevelInPlayTest checks the board is built for
  the chosen level.
- **No meshes are built in `view`.** The range-ring mesh
  (`Render.Rings.unitRing`) is a top-level constant, so it's built once.
  Structures, units, bars and bolts use elm-3d-scene's shared primitives
  (`block`, `cylinder`, `sphere`, `quad`), which only place a shared mesh.
- **Caps.** Bolts are capped at `Game.maxShots` (32) and units at
  `maxUnitsOnField` (200). Health bars have no cap of their own but are
  at most one per unit, tower and gate. There are no other effects yet.
- Nothing about draw calls changed in Phase 9. The Phase 8 notes in
  OPEN-QUESTIONS still apply: the worst case is about 1,300 draw calls,
  and the camera fit is recomputed on every draw and every mouse move.
  The Safari measurement in `22d566a` (60 fps) is the author's; I didn't
  re-run it.

---

## 7. Anything else

7.1 **Medium. Saved progress is cut short, and then overwritten, if a
level is ever inserted or the campaign reordered.** DECISIONS says
"Names, not a count, so adding or reordering levels later doesn't shift
what a save means". The names do keep their meaning, but
`Campaign.restore` (`Game/Campaign.elm`) counts won levels *in campaign
order* and stops at the first level not named. Insert a new level 3 into
a campaign where the player has won levels 1–10, and `restore` gives 2
won: levels 3–10 show as locked. Then, on the next win,
`updateWithEffect` saves the new, shorter list, and the names of levels
4–10 are gone from storage for good. CampaignTest "names after a gap are
ignored" tests this on purpose, so it's designed, but the consequence
isn't written down, and Phase 11 ("campaign depth") is the phase most
likely to add levels mid-campaign. Options: keep the stored names that
`restore` didn't use and write them back, or treat a won level as
unlocking up to the furthest named level. At least, record the trade-off
in OPEN-QUESTIONS.

7.2 **Low. Two tabs can overwrite each other's progress.** Each tab reads
`localStorage` once at start (flags) and writes its whole list on every
change. A stale tab that wins a lower level writes a shorter list over
the other tab's longer one. The 7.1 fix (merging instead of replacing)
would cover this too; otherwise it's a line for OPEN-QUESTIONS next to
"Saved progress lives in one browser".

7.3 **Low. The deployed build isn't the one the browser checks test.** CI's
`levels` job runs `levels.mjs`, `layout.mjs`, `progress.mjs` and the rest
against the **dev server**. The `deploy` job then runs its own
`vite build --base /forlorn-hope/` and uploads that, without loading it
once. `npm run check` does build (`check:build`), but only at base `/`.
I built the Pages version by hand and it's correct today: links are
prefixed, Elm is compiled with `--optimize`, and there's no `Debug`. But
a future change that breaks only under the `/forlorn-hope/` base path,
such as a hard-coded `/` URL in `main.js` or the CSS, would deploy
unnoticed. A cheap guard would be for the deploy job (or `levels`) to run
`vite preview --base /forlorn-hope/` and point `progress.mjs` or one
level of `levels.mjs` at it before uploading.

7.4 **Low. `deploy-guard.mjs` checks lines anywhere in the job, not the
job's own keys.** It splits the YAML text at `deploy:` and accepts the job
if any trimmed line equals `needs: [check, levels]` and the `if:` text.
A step-level `if:` with the same text, on its own line, would satisfy it
even if the job-level `if:` were removed. It's unlikely to happen by
accident, and parsing YAML properly would mean a dependency, so this is
only a note on what the guard does and doesn't prove.

7.5 **Low. `concurrency: cancel-in-progress` also cancels deploys.** Two
quick merges to `main` cancel the first run, deploy included. That's fine
when the second run is green. If the second fails, neither commit is
deployed and the site stays on an older version until the next green
push. It's worth knowing; the usual fix is a separate concurrency group
for the deploy job with `cancel-in-progress: false`.

7.6 **Low. Actions are pinned by tag (`@v4`, `@v5`, `@v3`), not by commit
SHA,** in a public repo whose deploy job has `pages: write` and
`id-token: write`. It's a common practice, but it's the main
supply-chain exposure the new deploy job adds.

7.7 **Low. The WebGL probe in `main.js` creates a context and never
releases it.** `canDrawWebGL` calls `getContext("webgl")` on a throwaway
canvas. Browsers limit live contexts (often 16), so one extra is harmless
today, but `getExtension("WEBGL_lose_context")?.loseContext()` after the
probe would free it. A context lost mid-game is already in
OPEN-QUESTIONS.

7.8 **Low. Accessibility notes beyond what item 7 asked for:**

- A won level's briefing is only in a `title` tooltip
  (`Main.viewLevelChoice`). Keyboard and screen-reader users usually
  don't get tooltips.
- When a focused button disappears (for example "Start assault", replaced
  by nothing once the assault starts), keyboard focus falls back to the
  page body, and the next Tab starts from the top.

Neither is a regression; they're candidates for the next accessibility
pass.

7.9 **Low. `dev`-only "Next level" after winning a locked level.** With
`?level=` (dev server only), a locked level can be played and won.
`recordWin` correctly ignores it, but the HUD still offers "Next level:
X", and X may be locked, so the click does nothing (`chooseLevel` checks
`canPlay`). It doesn't affect players, only someone testing by hand.

7.10 **Low. Tidy-ups.**

- `public/style.css` sets `.layout { max-width }` twice (960px, then
  1100px further down).
- The doc comment on `Main.defaultFlags` lists the defaults for the
  first three flags only, not `savedProgress` (nothing won) or
  `devControls` (off).
- `Main.elm` is now 1,374 lines, about two thirds of them view code. A
  `Hud` module (and perhaps a `LevelSelect` module) would make `Main`
  the wiring module the seed describes. This fits a groundwork step.

7.11 **Things checked and found right**, since they're easy to get wrong:

- Flags: each field decodes on its own with a default, so a malformed
  `window` keeps a good `savedProgress`. `null` saved progress (nothing
  stored) decodes to nothing won. Saved progress of another version is
  refused, not misread.
- Saving happens only when the won names change. Init never writes, so
  loading the page with an unreadable save doesn't overwrite it until the
  first win or reset.
- `main.js` wraps every `localStorage` call in `try`, so private windows
  and blocked storage don't stop the game.
- The level select never shows a locked level's briefing, not even as a
  tooltip, and MainTest checks that.
- The deploy job needs both the `check` and `levels` jobs and runs only
  for pushes to `main`. The `levels` job's steps use
  `if: success() || failure()`, so any failed browser check still fails
  the job and blocks the deploy.
- The production bundle is built with `--optimize`, and there is no
  `Debug.` anywhere in `src/`.

**`npm run check`:** run in full at `22d566a` on 2026-12-13, and it
**passed** (exit code 0). That covers compile `--optimize`, elm-test,
elm-review, elm-format, the 8 review-rule tests, `vite build` and
`tools/check.sh` ("tools: ok"). I kept only the end of the output, so I
can't quote the main elm-test count.

---

## Summary

| # | Severity | Finding |
| --- | --- | --- |
| 1.1 | Medium | STATE says no commands are ever produced; the save port produces one |
| 1.2 | Medium | STATE says progress is lost on reload; it is saved |
| 1.3–1.6 | Low | STATE: stale TS shape of `screen`, the dev-only button, the hover line's reason, `Flags` is private |
| 2.1 | Low | Five `== Assault` checks in `Main` avoid exhaustiveness |
| 2.2–2.6 | Low | Modeling notes: wave fallback in the HUD, `confirmingReset`, unit limits list (planned), ability cooldown, `Err []` branch |
| 3 | None | No check was weakened. Two design-driven test changes, both disclosed |
| 4.3–4.4 | Low | Presentation decisions in `Main` and player text in `Game.Level`; no game rule outside `Game` |
| 7.1 | Medium | Inserting or reordering levels truncates saved progress, then overwrites the save |
| 7.2–7.10 | Low | Two tabs, deployed build untested at its base path, guard precision, deploy cancellation, action pinning, WebGL probe, accessibility, dev-only Next, tidy-ups |

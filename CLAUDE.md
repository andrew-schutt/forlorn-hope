# Forlorn Hope

A browser-based 3D low-poly reverse tower defense game in Elm 0.19.3 with
elm-3d-scene. The player commands the siege; the computer holds the towers.
The first vertical slice (Steps 0–6 of the seed) and roadmap Phases 1–4
(foundations, a five-level campaign, siege mechanics, and new attackers:
scout, shieldbearer, sapper, catapult with levels 6–9) are done, reviewed,
merged and pushed. Phase 5 (new defenders: ballista, oil cauldron, tar
pit, lookout tower, with levels 10–13) is done, reviewed, merged and
pushed, and so are two owner requests made after it: per-level unit
limits (which stop ram spam) and a parallel level runner for test runs.
Phase 6's first round (the ideas menu) is done, reviewed, merged and
pushed: the owner picked pause and 2×
speed, tower descriptions in the HUD, the war priest (level 14, The
Gauntlet) and waves (level 15, Reinforcements). The review
(`docs/reviews/2026-12-11-phase6-ideas.md`) also covered the ram limits
and the level runner. The rest of the Phase 6 menu is still open.
An audit on 2026-12-12 (`docs/audits/2026-12-12-state-of-the-game.md`)
led to Phases 7–11 and 13 in the roadmap (safety net, see the battle,
ship it, decisions in the assault, campaign depth, juice); Phase 12
(the attacker's campaign: renown, an armory, several ways in) comes
from the owner's playtest of 2026-12-16. Phase 7 (safety net:
all-levels fuzzing, CI, the weekly long fuzz run, a quick local check,
the player review and a playtest log, plus a Kill Zone retune after the
player review) is done, reviewed and merged. Phase 8 (see the battle:
the board fills the window beside a HUD side panel, a fitted camera,
high-DPI drawing, range rings, health bars, unit shapes with checked
colours, and the layout check) is done, reviewed and merged through
PR #2. Phase 9 (ship it) and Phase 10 (decisions in the assault:
rally, the queue with take-back, new briefings) are done, reviewed and
merged through PRs #4 and #5. Phones came next (a layout for either way
up, touch), merged through PR #8. Phase 11 (campaign depth: today's levels 20–23,
the reserve, best results, a gate-breaking ram, a random seed) is done,
reviewed and merged through PR #9. Phase 12 comes in four parts: part one
(renown, the armory) is done, reviewed and merged through PR #20; part
two (Hold and Charge at every way in) is done and reviewed on
`phase-12-entries`, waiting to be merged; part three (cannon, mortar, storm
spire, sniper, and sappers told what to attack, with new levels 16–19) is
done and reviewed on `phase-12-towers`, waiting to be merged; part four (tower ranks,
the retune of levels 12–23, a time limit on holding) is done and reviewed on `phase-12-ranks`, waiting to
be merged. Phase 13 is not
started. The repo is public, and `main` is protected: changes reach it
through a pull request whose CI is green.

## Read first

- `docs/SEED.md`: the owner's original brief. Its hard rules and
  architecture still apply. Don't edit it.
- `docs/DECISIONS.md`: what was decided since, and why, including every
  check change the owner approved. Add an entry for any choice that would
  surprise a reader of the seed.
- `docs/STATE.md`: the `Model`, `Msg` and game state in plain English, for
  a TypeScript reader. Update it in the same commit whenever those types
  change.
- `docs/OPEN-QUESTIONS.md`: design placeholders and deferred engineering
  items.
- `docs/ROADMAP.md`: the phased plan for what to build next.
- `README.md`: commands and layout. `tools/README.md`: verification scripts.

## About the owner

The owner is an experienced TypeScript/XP/TDD engineer who doesn't read Elm.
They judge progress by playing the game and by reading the docs and the
independent reviews. Write reports and docs in plain English, and say plainly
what was verified and how.

## Hard rules (from the seed)

1. Never hand-edit `elm.json` or `review/elm.json`. Use `elm install`, or
   `npx elm-test install` for test dependencies.
2. Don't guess package APIs. Read the docs and source in
   `~/.elm/0.19.3/packages/<author>/<package>/<version>/`.
3. Elm 0.19 syntax only. Custom types can't be `Dict` keys.
4. Done means `npm run check` passes. It runs compile `--optimize`,
   elm-test, elm-review, elm-format, the review-rule tests, `vite build`
   and `tools/check.sh`.
5. No ports without stopping to explain why first. No `Debug.*` in commits.
6. **Never weaken a check without the owner's approval.** That covers
   removing or narrowing review rules, ignore/suppression entries, deleting,
   skipping or loosening tests or fuzzers, and changing the check commands.
   If a test's expected behavior changes because the design changed, say so
   in the commit message and the report. Record approved check changes in
   `docs/DECISIONS.md`.
7. TDD: write the test, watch it fail, then implement. Use fuzz tests for
   invariants. elm-program-test is for HUD flows only.
8. Keep the split: `Game.*` is pure (enforced by the `NoRenderingInGame`
   review rule), `Render.*` has no game rules, and `Main` wires them
   together.
9. Commit after each green step. Commit messages end with the
   Co-Authored-By line.
10. Independent reviews: at the milestones the owner names, start a fresh
    sub-agent with the verbatim review prompt in `docs/SEED.md`. It writes
    `docs/reviews/<date>-<step>.md`. Address every finding, and don't edit
    the review file.

## Working notes

- Playtest every level fast with `node tools/browser/levels.mjs` (needs
  `npm run dev`): it plays all levels in parallel through the real HUD
  and writes JSON results (`tools/README.md`). Run it after changing a
  level, a par army or the HUD.
- Par armies live in two places that must agree: `tests/Game/ParArmyTest.elm`
  and `tools/browser/par-armies.json` (tests can't read files).
- A level that offers rams must pass `SpamTest` (rams alone, up to the
  level's limit, never win); set `unitLimits` if it doesn't. From Tar Road
  on that holds for every kind at every training, and each limit there needs
  an army in `SpamTest.forbidden`. Only Kill Zone and Boiling Oil still
  limit rams. It tries every training too.
- Each level's goals need an army for each in `tests/Game/GoalTest.elm`,
  with only the training plain wins would have paid for by then. HUD tests run on Two Roads as it
  ships; the owner chose that over a changed copy.

- Break the code on purpose to confirm important tests fail. This has
  already caught tests that passed for the wrong reason.
- `Fuzz.float` produces NaN and ±Infinity; `Fuzz.niceFloat` doesn't.
- elm-program-test can't simulate `Browser.Events` subscriptions (only
  ports), and `Test.Html` can't see the WebGL canvas. Test the pure decision
  (`Main.wantsAnimationFrames`) and check the wiring by playing.
- A failing event decoder is an error in elm-program-test, so clicks off
  the board are tested in `LevelTest` and `PickingTest` instead.
- Write phantom types as `type X = X Never`; `NoUnused` flags `type X = X`.
- A public function in `src/` that only tests call fails elm-review. If it
  is meant for tests, put `@test-helper` in its doc comment; otherwise make
  it private or delete it. The tag only silences the check: it doesn't stop
  game code from calling the function, so don't.
- elm-format reformats code, so scripted string replacements can silently
  miss afterwards. Prefer direct edits, and assert that each replacement
  matched.
- Headless Chrome for checking the real game: `tools/browser/` (needs
  `npm run dev`). `GL=--use-angle=metal` uses the real GPU; the default
  software renderer is slower. `tools/browser/stress.sh` runs the 200-unit
  performance check.
- Balance: `tools/balance/run.sh` (about 2 minutes, 50 seeds, every level).
- A par-army test that only checks win or lose can hide a level that
  doesn't teach its lesson (Phase 3: footmen broke a gate "they couldn't
  break" and lost only at the keep). When a level exists to show a
  mechanic, test the mechanic too.
- Commit messages must name every test that changed, including ones made
  stronger, and must not say a test "checks the same thing" unless it
  does. This slipped twice in Phase 3 and the review caught it.
- Phases start by putting the roadmap's design questions to the owner,
  and end with two reviews by fresh sub-agents. The independent review:
  the seed's prompt verbatim, plus only where to find things (folder,
  branch, date, step name, the commit the last review ended at). The
  player review (every phase since Phase 7): the prompt in
  `docs/DECISIONS.md` ("Phase 7: safety net") verbatim, with the dev
  server running and the phase name filled in; it must not read source
  or docs. Address both reviews' findings.
- `npm run check:quick` (about 45 s) while working; `npm run check` (about
  5 minutes) is still done. CI runs the full check on every push (split
  over several machines; a new part goes in `tools/ci/`), and
  plays every level for pull requests into `main`; both must pass before
  `main` accepts a change. A weekly long fuzz run (`tools/fuzz/run.sh`)
  explores long and crowded games. Human playtests go in
  `docs/PLAYTESTS.md`.
- Phases 9–13 each start with an "Elm groundwork" step (ROADMAP,
  "Bringing in Elm idioms"): the owner wants the code moved gradually
  towards idiomatic Elm and stronger types. Do it first, with no change
  in behaviour, and add no new catch-all `_ ->` branches on the game's
  custom types or "can't happen" `Maybe.withDefault`s.
- Rastro, the owner's analytics tool, comes later. Don't build it until
  asked. Keep HUD controls as real `<button>`s and `Msg` names
  intent-shaped.

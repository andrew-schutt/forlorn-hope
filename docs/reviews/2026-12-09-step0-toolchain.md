# Review: Step 0 (toolchain), 2026-12-09

Scope: the whole git history, which is one commit, `9160346 Step 0: prove the
Elm 0.19.3 toolchain`. Every file was read; the existing docs were not trusted.

Checks run during this review (no code was changed):

| Check | Result |
| --- | --- |
| `npm run check` (`elm make --optimize`, `elm-test`, `elm-review`, `elm-format --validate`) | All pass. 2 tests, 0 review errors, 0 format errors. |
| `npx vite build` (output sent to a temp directory) | Builds. 17 KB JS bundle (6.8 KB gzipped), so the production build is optimized. |

**Summary.** This step is a hello-world that proves the toolchain works, and it
does. The code is fine for a placeholder. The problems are in the docs: the
README describes things that are not in the repo, including `Game.*` and
`Render.*` modules, fuzz tests, and an installed `elm-3d-scene`. A test file
that checks nothing also pads the test count. No check was weakened, because
nothing existed before this commit. Most of sections 4 to 6 cover code that
does not exist yet, so for those I list what the next step needs to put in
place.

---

## 1. STATE.md vs reality

`docs/STATE.md` was checked against `src/Main.elm`.

| STATE.md says | Code (`src/Main.elm`) | Match? |
| --- | --- | --- |
| `Model` is a record with one field, `greeted : Bool` | `type alias Model = { greeted : Bool }` (line 8–9) | Yes |
| `Msg` has one case, `Greet`, sent when "Say hello" is clicked | `type Msg = Greet` (line 12–13); `Html.Events.onClick Greet` on the "Say hello" button (line 32) | Yes |
| `update` handles `Greet` by setting `greeted` to `True` | `Greet -> ( { model \| greeted = True }, Cmd.none )` (line 24–25) | Yes |

**No mismatches in what STATE.md covers.** It leaves out two small things:

- `init` starts with `greeted = False` and no startup command (`Cmd.none`).
  STATE.md never gives the initial state. Every future STATE.md should list
  the initial state.
- `update` never returns a command (`Cmd`), meaning a side effect for the
  runtime to perform. Today that is always `Cmd.none`. Once commands appear
  (random seeds, ports), STATE.md should say which messages produce which
  commands.

Note for TypeScript readers: Elm's `update` is a pure reducer,
`(msg, state) => [newState, effect]`. Here the effect is always "nothing".

## 2. Modeling

`Model` has a single `Bool`. In this app the flag means only "has the
button been clicked", so a custom type would add nothing yet. No invalid
states can be represented. `Msg` has one case with no data.

Issues to watch for, since the next step brings in the real game state:

- Do not grow `Model` as `{ greeted : Bool, playing : Bool, paused : Bool, wonLevel : Maybe Int, ... }`.
  Game phases (menu, in a level, paused, won, lost) should be a custom type,
  the Elm form of a TypeScript discriminated union. Each case then holds only
  the data that exists in that phase. For example, `Paused` should hold the
  in-level state it will resume, not sit beside it as a boolean.
- The pause reason (tab hidden versus player paused) should be part of that
  type, not two booleans. See section 5.

## 3. Weakened checks (whole history)

Since the history is one commit, every test and `review/` file is new. Nothing
was removed, skipped, loosened, narrowed, or ignored *relative to an earlier
state*. Each item is still listed below, as the brief asks, with the weak
points of this starting point flagged.

| File | Change | Flag |
| --- | --- | --- |
| `tests/SmokeTest.elm` | Added. One test: `Expect.equal 4 (2 + 2)`. | **Placeholder.** It only proves the test runner starts, and it accounts for half of the reported "2 tests". Remove it once a real unit test exists, or rename it so it does not count as coverage. |
| `tests/MainProgramTest.elm` | Added. An `elm-program-test` test (it drives the app the way Testing Library does) that clicks "Say hello" and expects "Hello, siege!". | Fine. One limitation: it builds the program with `ProgramTest.createElement` and no `subscriptions`. Once the game loop runs off `Browser.Events.onAnimationFrameDelta` and visibility changes, tests will need `ProgramTest.withSimulatedSubscriptions` (and `Main` will need a testable subscriptions function), or the loop will go untested. |
| Fuzz tests | **None exist.** | `README.md` "Layout" says `tests/` holds "unit, fuzz and program tests". It holds no fuzz tests. Fuzz tests are Elm's property-based tests, like fast-check in TypeScript. |
| `review/src/ReviewConfig.elm` | Added. Rules: `NoUnused.*` (8 rules), `NoMissingTypeAnnotation`, `NoExposingEverything`, `NoImportingEverything []`, `NoDebug.Log`, `NoDebug.TodoOrToString`, `Simplify.rule Simplify.defaults`. | No ignores, no `Rule.ignoreErrorsForFiles` or `ignoreErrorsForDirectories`, no suppression files, and `NoImportingEverything` has an empty exception list. This is a clean baseline. Gaps are listed below. |
| `review/elm.json` | Added. Pins `elm-review` 2.16.6, `elm-review-common` 1.3.5, `elm-review-debug` 1.0.8, `elm-review-simplify` 2.1.15, `elm-review-unused` 1.2.6. | Fine. |
| `package.json` `check` script | Added. `check:make && check:test && check:review && check:format`. | `elm-test` uses its default of 100 fuzz runs, and the seed changes on every run. That is fine for now. |

**Gaps in the frozen rule set.** Nothing here is a weakening, but the README
calls this set "frozen", so any gap is hard to close later:

- **No rule enforces the simulation/rendering split.** Nothing stops a
  `Game.*` module from importing `Scene3d`, `WebGL`, `Browser`, or `Html`. A
  small custom rule in `review/src/` can block those imports in `Game.*`. A
  `Game`-only `NoImportingEverything`-style allowlist is another option. It
  should go in **before** the first `Game.*` module exists. Today the split is
  only a convention in the README.
- Rules worth considering while the set can still change:
  `NoUnused.Dependencies` is present (good). `NoDeprecated`,
  `NoMissingTypeExpose`, `NoPrematureLetComputation`, and `NoSimpleLetBody`
  come from `elm-review-common`, which is already a dependency. From
  `jfmengels/elm-review-the-elm-architecture`: `NoMissingSubscriptionsCall`,
  `NoRecursiveUpdate`, and `NoUselessSubscriptions`.
- **"Frozen" is not enforced.** There is no CI (no `.github/`) and no git
  hook, so "don't change `review/`" depends on discipline alone. Future
  reviews should keep diffing `review/` and `tests/`. A CI job running
  `npm run check` would at least catch red builds.

## 4. Simulation/rendering split

- **No `Game.*` or `Render.*` modules exist.** `src/` contains only
  `Main.elm`. So no `Game.*` module imports `Scene3d`, `WebGL`, `Browser`, or
  `Html`, and no game rule lives in `Render.*`.
- `Main.elm` contains no game rules. The "greeted" logic is UI.
- **Docs mismatch:** `README.md` "Layout" says "`Game.*` is the pure
  simulation, `Render.*` turns game state into 3D entities, `Main` wires them
  together". It describes these as if they exist. Mark that as the planned
  layout.
- **Docs mismatch:** `README.md` says the game is "rendered with
  `ianmackenzie/elm-3d-scene`". The section "Note on `elm-3d-scene` and
  `elm-3d-camera`" says the packages "were still installed in the recommended
  order (scene first), and the solver resolved them without conflict". But
  **`elm.json` lists neither `elm-3d-scene`, `elm-3d-camera`, nor
  `elm-geometry`**. Its direct dependencies are only `elm/browser`, `elm/core`,
  and `elm/html`. The packages are in the local cache
  (`~/.elm/0.19.3/packages/ianmackenzie/elm-3d-scene/1.1.0`, `elm-3d-camera/4.0.1`,
  `elm-geometry/4.0.0`), so they were probably installed and later removed. The
  likely reason is that `NoUnused.Dependencies` flags unused packages. Either
  way, a fresh clone cannot confirm the claim that they resolve together. The
  README should say they were tested and removed until needed. Expect to
  confirm the solve again when the next step installs them.

## 5. Game-loop safety

**No game loop exists.** `Main.main` uses `subscriptions = \_ -> Sub.none`,
so there is no frame subscription, no delta, and no tick. That means:

| Requirement | Status |
| --- | --- |
| Frame deltas clamped | N/A: no loop yet |
| Ticks per frame capped | N/A |
| Pauses when tab hidden | N/A (no `Browser.Events.onVisibilityChange`) |
| Tested | N/A |

When the loop arrives, check these:

- Clamp the delta from `Browser.Events.onAnimationFrameDelta` (for example to
  100 ms or less). The first frame after a backgrounded tab can report
  seconds.
- If the simulation uses a fixed timestep with an accumulator, cap the number
  of steps per frame and drop the leftover time.
- Subscribe to `onVisibilityChange` and pause on `Hidden`. Model the pause as
  a state (see section 2), not a boolean next to the running state.
- Put clamp and accumulator in a pure `Game.*` function so a fuzz test can
  check them: "for any delta ≥ 0, ticks ≤ cap and accumulated time stays
  bounded". Add a program test with simulated subscriptions for the pause
  behaviour.

## 6. Draw count

**No 3D rendering exists**, so there is no geometry to merge, no meshes, and no
projectiles or effects. Nothing to flag in the code.

What the next step needs:

- In `elm-3d-scene`, `Scene3d.Mesh` values are uploaded to the GPU each
  time they are built. Build meshes once, in `init` or as top-level constants,
  and store them. Never build them inside `view`, which runs on every frame.
- Merge the static terrain and path geometry into a small number of meshes,
  rather than one entity per tile.
- Cap projectile and effect lists in the simulation (in `Game.*`, not
  `Render.*`) and test the cap.

## 7. Other findings

1. **README overstates the repo** (see sections 3 and 4): fuzz tests,
   `Game.*`/`Render.*`, and installed `elm-3d-scene` are all described but
   absent. In a project that relies on its docs for handoff, each of these
   will mislead the next reader. Fix the wording now.
2. **`npm run check` does not run the Vite build.** The "definition of done"
   compiles `src/Main.elm` directly with `elm make`. It does not exercise
   `vite build` or `vite-plugin-elm`, so a broken `vite.config.js`, `main.js`,
   or `index.html` would still pass "done". It builds today (checked). Add
   `vite build` to `check`, or note that it is out of scope.
3. **`Main` exposes `Model`, `Msg`, `init`, `update`, `view`** so that
   `tests/MainProgramTest.elm` can use them. That is normal, but it means
   `NoUnused.Exports` will not catch dead exports there. `Msg` is exposed
   without its constructors (`Msg`, not `Msg(..)`), so the type stays opaque
   to tests (an "opaque type" means outside code can name it but not build or
   inspect it). That is good, and worth keeping.
4. **Elm 0.19.3 is a less-travelled version.** Every tool accepted it and the
   README documents the fallback to 0.19.1, which is good. Expect some
   community packages or tools to lag. If one does, record it in
   `docs/OPEN-QUESTIONS.md`.
5. **`docs/OPEN-QUESTIONS.md` is empty**, which is accurate for a hello-world.
6. **Minor:** the built `dist/` is present in the working tree but correctly
   git-ignored. `public/style.css` and `index.html` are minimal and fine.

## Action items (priority order)

1. Correct `README.md`. Mark `Game.*`/`Render.*` as planned, remove the claim
   about fuzz tests, and say that the `elm-3d-*` packages were tested but are
   not currently in `elm.json`.
2. Before the first `Game.*` module, add an `elm-review` rule that blocks
   `Scene3d`, `WebGL`, `Browser`, and `Html` imports in `Game.*`. This needs
   owner approval, because the config is marked frozen, but adding a rule
   only tightens it.
3. Replace `tests/SmokeTest.elm` with a real unit test when the first `Game.*`
   function lands.
4. Add `vite build` to `npm run check`.
5. When the loop is added, add clamping, a tick cap, and pause-on-hidden,
   with fuzz and program tests (section 5).

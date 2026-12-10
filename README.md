# Forlorn Hope

A browser-based, low-poly 3D **reverse tower defense** game. You command the
siege force; the computer holds the towers. Get enough units through to the keep.

Written in Elm, rendered with `ianmackenzie/elm-3d-scene` (pure Elm on WebGL).

## Requirements

- Node.js (tested with v24) and npm. Everything else — the Elm compiler,
  `elm-format`, `elm-test`, `elm-review`, Vite — is installed locally by npm
  at exact pinned versions, so no global installs are needed.

## Commands

| What | Command |
| --- | --- |
| Install | `npm install` |
| Dev server (http://localhost:5173) | `npm run dev` |
| Production build (into `dist/`) | `npm run build` |
| All done-checks | `npm run check` |
| Compile (optimized, rejects `Debug.*`) | `npm run check:make` |
| Tests | `npm run check:test` (or `npx elm-test`) |
| Lint | `npm run check:review` (or `npx elm-review`) |
| Format check | `npm run check:format` (fix with `npx elm-format --yes src tests review/src`) |

`npm run check` is the definition of done for every step: compile with
`--optimize`, `elm-test`, `elm-review` with the pinned rule set, and
`elm-format --validate`.

## Compiler version: Elm 0.19.3

The project uses **Elm 0.19.3** (npm package `elm@0.19.3-0`). In Step 0 every
tool was checked against an `elm.json` with `"elm-version": "0.19.3"`: the
compiler (`--optimize`), `elm-format` 0.8.8, `elm-test` 0.19.3-0,
`elm-review` 2.13.5, `avh4/elm-program-test`, and the Vite dev server. None
rejected it, so there was no need to fall back to 0.19.1.

Packages are cached under `~/.elm/0.19.3/packages/`.

### Note on `elm-3d-scene` and `elm-3d-camera`

The project brief warned that `elm-3d-scene` needed a 3.x `elm-3d-camera`.
That is out of date: `elm-3d-scene` **1.1.0** declares
`ianmackenzie/elm-3d-camera 4.0.1 <= v < 5.0.0` and `elm-geometry 4.x`. The
packages were still installed in the recommended order (scene first), and the
solver resolved them without conflict.

## Dev server: Vite + `vite-plugin-elm`

`elm-watch` was the first choice (no bundler), but version 1.x only compiles —
it does not serve pages; a built-in server only exists in the 2.0 beta. Vite
with `vite-plugin-elm` gives compile-on-save and a dev server in one tool, and
the JavaScript side stays a one-line `Elm.Main.init` (see `main.js`).

## Layout

- `src/` — Elm source. Planned split: `Game.*` is the pure simulation,
  `Render.*` turns game state into 3D entities, `Main` wires them together.
  (Only `Main` exists after Step 0.)
- `tests/` — `elm-test` tests and `elm-program-test` tests (fuzz tests arrive
  with the simulation).
- `review/` — the pinned `elm-review` configuration (frozen; see below).
- `docs/STATE.md` — plain-English guide to the `Model` and `Msg` types.
- `docs/OPEN-QUESTIONS.md` — game-design decisions deferred or stubbed.
- `docs/reviews/` — independent reviews.

## Rules of the road

- Never hand-edit `elm.json` or `review/elm.json`; use `elm install`
  (or `npx elm-test install` for test dependencies).
- The `elm-review` rule set in `review/src/ReviewConfig.elm` is frozen. Rules
  are not removed, narrowed, or suppressed without the owner's approval.

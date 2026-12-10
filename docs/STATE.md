# Game state, in plain English

This file explains the `Model` (the app's state) and `Msg` (the events that
change it) in `src/Main.elm`, for a reader who knows TypeScript but not Elm.

## Step 0 (toolchain placeholder)

The app is a hello-world used to prove the toolchain.

- `Model` is a record (like a TS object type) with one field:
  `greeted : Bool`.
- `Msg` is a custom type (like a TS discriminated union) with one case,
  `Greet`, sent when the "Say hello" button is clicked.
- `update` handles `Greet` by setting `greeted` to `True`.

This will be replaced as soon as the game exists.

# Game state, in plain English

This file explains the `Model` (the app's state) and `Msg` (the events that
change it) in `src/Main.elm`, for a reader who knows TypeScript but not Elm.
In Elm, `update` is a pure reducer: `(msg, model) => [newModel, effect]`.

## Step 1 (scaffold)

The app draws an empty board and has no interactive state yet.

- `Model` is `{}`, an empty record. Initial state: `{}`.
- `Msg` is an alias for `Never`, a type with no values, like TypeScript's
  `never`. No event can happen, so `update` can never actually run. Its body
  is `never msg`, which is how Elm writes "unreachable".
- No commands (side effects) are ever produced, and there are no
  subscriptions.

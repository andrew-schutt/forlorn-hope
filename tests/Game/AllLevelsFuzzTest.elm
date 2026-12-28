module Game.AllLevelsFuzzTest exposing (suite)

{-| The game's invariants on every shipped level (`Levels.all`), not just
the fuzz level in `GameFuzzTest` (Phase 7, from the 2026-12-12 audit).
The games and the rules are in `Support.Invariants`; each wave runs 3000
ticks, long enough to finish.

Two tests per level: the invariants as a plain fuzz test (so the weekly
long run's `--fuzz 2000` raises its runs), and a distribution check with
its own fixed runs, so the invariants can't pass by never reaching
combat. (elm-test ignores `--fuzz` for a test that sets its own runs, and
only such a test can check a distribution.)

-}

import Expect
import Game.Level as Level
import Game.Levels as Levels
import Support.Invariants as Invariants
import Test exposing (Test)


suite : Test
suite =
    Test.describe "every shipped level, under random armies"
        [ Test.test "covers all twenty-three shipped levels" <|
            \_ ->
                List.length Levels.all
                    |> Expect.equal 23
        , Test.describe "invariants hold in every state"
            (List.map
                (\level ->
                    Test.fuzz (Invariants.campaignFuzzer 3000 level) (Level.name level) <|
                        \campaign ->
                            Invariants.firstProblem level campaign
                                |> Expect.equal Nothing
                )
                Levels.all
            )
        , Test.describe "games reach combat"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = 50, distribution = Invariants.reachesCombat level } (Invariants.campaignFuzzer 3000 level) (Level.name level) <|
                        \_ -> Expect.pass
                )
                Levels.all
            )
        ]

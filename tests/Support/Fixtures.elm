module Support.Fixtures exposing (accept, accepted, build, describe, first, second, third, threeLevels)

{-| Small campaigns for tests: copies of today's level under other names.
-}

import Expect exposing (Expectation)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Test exposing (Test)


{-| Run a test on the level a fixture definition makes. If
`Level.fromDefinition` rejects the definition, the test fails, naming the
fixture and its problems, instead of running on some other level (Phase 8
found gate tests passing on a fallback level with no gate).
-}
build : Level.Definition -> (Level -> Expectation) -> Expectation
build definition test =
    case accept definition of
        Ok level ->
            test level

        Err rejection ->
            Expect.fail rejection


{-| A group of tests that need a fixture level when they are made, not when
they run (fuzzers and distributions built from the level): made with the
level, or, if the definition is rejected, one failing test naming the
fixture and its problems.
-}
describe : String -> Level.Definition -> (Level -> List Test) -> Test
describe description definition tests =
    case accept definition of
        Ok level ->
            Test.describe description (tests level)

        Err rejection ->
            Test.test description (\_ -> Expect.fail rejection)


{-| The level a fixture definition makes, or why it was rejected, for
helpers that compute something from a level rather than run a test: their
tests expect `Ok`, so a rejection fails them and shows the reason.
-}
accept : Level.Definition -> Result String Level
accept definition =
    Level.fromDefinition definition
        |> Result.mapError
            (\problems ->
                "The fixture level \""
                    ++ definition.name
                    ++ "\" was rejected: "
                    ++ String.join " " (List.map Level.describeProblem problems)
            )


threeLevels : List Level
threeLevels =
    [ first, second, third ]


first : Level
first =
    named "First"


second : Level
second =
    named "Second"


third : Level
third =
    named "Third"


{-| Every one of these fixture definitions is accepted by
`Level.fromDefinition`; a test fails naming each one that isn't.
-}
accepted : List Level.Definition -> Expectation
accepted definitions =
    Expect.all (List.map (\definition () -> build definition (\_ -> Expect.pass)) definitions) ()


{-| Today's level under another name, with goals of 20 budget left and 3
survivors whatever today's are. These are plain values, used in
too many places to go through `build`, so they fall back to today's level
if the definition is rejected; `Support.FixturesTest` checks that each kept
its own name, so a rejection fails that test.
-}
named : String -> Level
named name =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    Level.fromDefinition { base | name = name, goals = { budgetLeft = 20, survivors = 3 } }
        |> Result.withDefault Levels.twoRoads

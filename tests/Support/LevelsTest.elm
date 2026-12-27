module Support.LevelsTest exposing (suite)

{-| The test fixtures' own tests: a fixture level that `Level.fromDefinition`
rejects must fail the test using it, not quietly become another level.
-}

import Expect
import Game.Level as Level
import Random
import Support.Levels as Levels
import Test exposing (Test)
import Test.Runner


suite : Test
suite =
    let
        base : Level.Definition
        base =
            Level.definition Level.twoRoads
    in
    Test.describe "Support.Levels"
        [ Test.test "build runs the test on the level the definition makes" <|
            \_ ->
                Levels.build { base | name = "Renamed" } (Level.name >> Expect.equal "Renamed")
        , Test.test "build fails the test when the definition is rejected, naming the fixture and its problems" <|
            \_ ->
                Levels.build { base | name = "Broken", keepHp = 0 } (\_ -> Expect.pass)
                    |> Test.Runner.getFailureReason
                    |> Maybe.map .description
                    |> Expect.equal (Just ("The fixture level \"Broken\" was rejected: " ++ Level.describeProblem Level.KeepHpBelowOne))
        , Test.test "build fails the test when the definition is rejected, even if the test would pass on any level" <|
            \_ ->
                Levels.build { base | keepHp = 0 } (\_ -> Expect.pass)
                    |> Test.Runner.getFailureReason
                    |> (/=) Nothing
                    |> Expect.equal True
        , Test.test "describe builds its tests with the level the definition makes" <|
            \_ ->
                Levels.describe "renamed" { base | name = "Renamed" } (\level -> [ Test.test "named" (\_ -> Level.name level |> Expect.equal "Renamed") ])
                    |> outcomes
                    |> Expect.equal [ ( [ "named", "renamed" ], Nothing ) ]
        , Test.test "describe is one failing test, naming the fixture and its problems, when the definition is rejected" <|
            \_ ->
                Levels.describe "broken" { base | name = "Broken", keepHp = 0 } (\_ -> [ Test.test "never built" (\_ -> Expect.pass) ])
                    |> outcomes
                    |> Expect.equal [ ( [ "broken" ], Just ("The fixture level \"Broken\" was rejected: " ++ Level.describeProblem Level.KeepHpBelowOne) ) ]
        , Test.test "the small campaign is three accepted levels, each different from Two Roads and from each other" <|
            \_ ->
                List.map Level.name (Level.twoRoads :: Levels.threeLevels)
                    |> Expect.equal [ "Two Roads", "First", "Second", "Third" ]
        ]


{-| Each test's labels (innermost first) and its failure, if it failed.
-}
outcomes : Test -> List ( List String, Maybe String )
outcomes test =
    case Test.Runner.fromTest 1 (Random.initialSeed 0) test of
        Test.Runner.Plain runners ->
            runners
                |> List.concatMap
                    (\runner ->
                        runner.run ()
                            |> List.map (\expectation -> ( runner.labels, Test.Runner.getFailureReason expectation |> Maybe.map .description ))
                    )

        Test.Runner.Only _ ->
            []

        Test.Runner.Skipping _ ->
            []

        Test.Runner.Invalid _ ->
            []

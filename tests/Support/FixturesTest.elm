module Support.FixturesTest exposing (suite)

{-| The test fixtures' own tests: a fixture level that `Level.fromDefinition`
rejects must fail the test using it, not quietly become another level.
-}

import Expect
import Game.Level as Level
import Game.Levels as Levels
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)
import Test.Runner


suite : Test
suite =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    Test.describe "Support.Fixtures"
        [ Test.test "build runs the test on the level the definition makes" <|
            \_ ->
                Fixtures.build { base | name = "Renamed" } (Level.name >> Expect.equal "Renamed")
        , Test.test "build fails the test when the definition is rejected, naming the fixture and its problems" <|
            \_ ->
                Fixtures.build { base | name = "Broken", keepHp = 0 } (\_ -> Expect.pass)
                    |> Test.Runner.getFailureReason
                    |> Maybe.map .description
                    |> Expect.equal (Just ("The fixture level \"Broken\" was rejected: " ++ Level.describeProblem Level.KeepHpBelowOne))
        , Test.test "build fails the test when the definition is rejected, even if the test would pass on any level" <|
            \_ ->
                Fixtures.build { base | keepHp = 0 } (\_ -> Expect.pass)
                    |> Test.Runner.getFailureReason
                    |> (/=) Nothing
                    |> Expect.equal True
        , Test.test "describe builds its tests with the level the definition makes" <|
            \_ ->
                Fixtures.describe "renamed" { base | name = "Renamed" } (\level -> [ Test.test "named" (\_ -> Level.name level |> Expect.equal "Renamed") ])
                    |> outcomes
                    |> Expect.equal [ ( [ "named", "renamed" ], Nothing ) ]
        , Test.test "describe is one failing test, naming the fixture and its problems, when the definition is rejected" <|
            \_ ->
                Fixtures.describe "broken" { base | name = "Broken", keepHp = 0 } (\_ -> [ Test.test "never built" (\_ -> Expect.pass) ])
                    |> outcomes
                    |> Expect.equal [ ( [ "broken" ], Just ("The fixture level \"Broken\" was rejected: " ++ Level.describeProblem Level.KeepHpBelowOne) ) ]
        , Test.test "the small campaign is three accepted levels, each different from Two Roads and from each other" <|
            \_ ->
                List.map Level.name (Levels.twoRoads :: Fixtures.threeLevels)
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

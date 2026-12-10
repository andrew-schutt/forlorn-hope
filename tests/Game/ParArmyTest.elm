module Game.ParArmyTest exposing (suite)

{-| Each level must be winnable but not trivial. A "par army" that should win
must win on most seeds, and a naive army must lose. When balance numbers
change on purpose, these expectations may change too; say so in the commit.
-}

import Expect
import Game exposing (Status(..))
import Game.Level as Level
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege
import Test exposing (Test)


suite : Test
suite =
    Test.describe "par armies"
        [ Test.describe "today's level"
            [ Test.test "6 rams and 2 footmen on the North lane win on at least 18 of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Level.level (List.repeat 6 ( Ram, "North" ) ++ List.repeat 2 ( Footman, "North" ))
                        |> Expect.atLeast 18
            , Test.test "20 footmen split across both lanes win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Level.level (List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]))
                        |> Expect.equal 0
            ]
        , Test.test "an army that spends the whole budget is always played to the end" <|
            \_ ->
                [ List.repeat 20 ( Footman, "North" ), List.repeat 6 ( Ram, "South" ) ++ List.repeat 2 ( Footman, "South" ) ]
                    |> List.map (\army -> Siege.playOut Level.level army (Random.initialSeed 3) |> Game.status)
                    |> List.all
                        (\status ->
                            case status of
                                Over _ ->
                                    True

                                _ ->
                                    False
                        )
                    |> Expect.equal True
        , Test.test "orders for a lane the level doesn't have are skipped, not paid for" <|
            \_ ->
                Siege.playOut Level.level [ ( Ram, "Nowhere" ) ] (Random.initialSeed 3)
                    |> Game.budget
                    |> Expect.equal (Level.budget Level.level)
        ]


seeds : List Int
seeds =
    List.range 1 20

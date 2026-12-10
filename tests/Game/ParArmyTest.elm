module Game.ParArmyTest exposing (suite)

{-| Each level must be winnable but not trivial. A "par army" that should win
must win on most seeds, and a naive army must lose. When balance numbers
change on purpose, these expectations may change too; say so in the commit.
-}

import Expect
import Game exposing (Status(..))
import Game.Level as Level exposing (Level)
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "par armies"
        [ parArmies "The Approach (one road; teaches deploying)"
            Level.approach
            { wins = ( "10 footmen, the whole budget", List.repeat 10 ( Footman, "Road" ) )
            , loses = ( "5 footmen, half the budget", List.repeat 5 ( Footman, "Road" ) )
            }
        , parArmies "Two Roads (teaches choosing a lane)"
            Level.level
            { wins = ( "6 rams and 2 footmen on the North lane", List.repeat 6 ( Ram, "North" ) ++ List.repeat 2 ( Footman, "North" ) )
            , loses = ( "20 footmen split across both lanes", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            }
        , parArmies "The Long Way (teaches that the short road isn't always best)"
            Level.longWay
            { wins = ( "20 footmen on the Long lane", List.repeat 20 ( Footman, "Long" ) )
            , loses = ( "20 footmen on the Short lane", List.repeat 20 ( Footman, "Short" ) )
            }
        , parArmies "Kill Zone (teaches sending rams to soak fire)"
            Level.killZone
            { wins = ( "8 rams split across both lanes", List.concat (List.repeat 4 [ ( Ram, "North" ), ( Ram, "South" ) ]) )
            , loses = ( "24 footmen split across both lanes", List.concat (List.repeat 12 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            }
        , Test.test "every built-in level has par armies above" <|
            \_ ->
                Level.all
                    |> Expect.equal [ Level.approach, Level.level, Level.longWay, Level.killZone ]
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


{-| The par army must win on at least 18 of 20 seeds; the naive army on
none.
-}
parArmies : String -> Level -> { wins : ( String, Army ), loses : ( String, Army ) } -> Test
parArmies description level { wins, loses } =
    Test.describe description
        [ Test.test (Tuple.first wins ++ " win on at least 18 of 20 seeds") <|
            \_ ->
                Siege.winsOver seeds level (Tuple.second wins)
                    |> Expect.atLeast 18
        , Test.test (Tuple.first loses ++ " win on none of 20 seeds") <|
            \_ ->
                Siege.winsOver seeds level (Tuple.second loses)
                    |> Expect.equal 0
        ]


seeds : List Int
seeds =
    List.range 1 20

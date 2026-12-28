module Game.GoalTest exposing (suite)

{-| Every level's goals can be reached, each by an army written down here, on
at least 18 of 20 seeds, with no more training than the renown of plain wins
on the levels before it pays for (1 a level). So no goal asks for a goal
reached earlier.
-}

import Expect
import Game exposing (Game, Outcome(..), Status(..))
import Game.Armory as Armory exposing (Choice(..), Training(..), Upgrades)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


type alias Way =
    { trained : List ( UnitKind, Training )
    , waves : List (List ( Int, UnitKind, String ))
    }


type alias Reached =
    { level : Level
    , budgetLeft : Way
    , survivors : Way
    }


suite : Test
suite =
    Test.describe "goals"
        [ Test.test "every level has a way written down, in campaign order" <|
            \_ -> List.map .level ways |> Expect.equal Levels.all
        , Test.describe "budget left"
            (List.map
                (\reached ->
                    reaches reached.level reached.budgetLeft Game.savings (Level.goals reached.level).budgetLeft
                )
                ways
            )
        , Test.describe "survivors"
            (List.map
                (\reached ->
                    reaches reached.level reached.survivors Game.survivors (Level.goals reached.level).survivors
                )
                ways
            )
        , Test.describe "the training is paid for by plain wins on the levels before"
            (List.indexedMap
                (\winsBefore reached ->
                    Test.test (Level.name reached.level) <|
                        \_ ->
                            [ reached.budgetLeft, reached.survivors ]
                                |> List.map (\way -> Armory.cost (upgradesOf way))
                                |> List.filter (\cost -> cost > winsBefore)
                                |> Expect.equal []
                )
                ways
            )
        ]


{-| The way's armies win with at least this much of the measure.
-}
reaches : Level -> Way -> (Game -> Int) -> Int -> Test
reaches level way measure goal =
    Test.test (Level.name level ++ ": " ++ String.fromInt goal) <|
        \_ ->
            List.range 1 20
                |> List.filter
                    (\seed ->
                        let
                            end : Game
                            end =
                                Siege.playOutTrained (upgradesOf way) level (List.map toArmy way.waves) (Random.initialSeed seed)
                        in
                        Game.status end == Over Victory && measure end >= goal
                    )
                |> List.length
                |> Expect.atLeast 18


upgradesOf : Way -> Upgrades
upgradesOf way =
    List.foldl (\( kind, training ) -> Armory.withTraining kind training) Armory.untrained way.trained


toArmy : List ( Int, UnitKind, String ) -> Army
toArmy =
    List.concatMap (\( count, kind, lane ) -> List.repeat count ( kind, lane ))


ways : List Reached
ways =
    [ { level = Levels.approach
      , budgetLeft = Way [] [ [ ( 8, Footman, "Road" ) ] ]
      , survivors = Way [] [ [ ( 10, Footman, "Road" ) ] ]
      }
    , { level = Levels.twoRoads
      , budgetLeft = Way [] [ [ ( 1, Ram, "North" ), ( 18, Footman, "North" ) ] ]
      , survivors = Way [] [ [ ( 24, Footman, "North" ) ] ]
      }
    , { level = Levels.longWay
      , budgetLeft = Way [] [ [ ( 19, Footman, "Long" ) ] ]
      , survivors = Way [] [ [ ( 20, Footman, "Long" ) ] ]
      }
    , { level = Levels.killZone
      , budgetLeft = Way [ ( Footman, OneStep Former ) ] [ [ ( 4, Ram, "South" ), ( 17, Footman, "South" ) ] ]
      , survivors = Way [ ( Footman, OneStep Former ) ] [ [ ( 5, Ram, "South" ), ( 17, Footman, "South" ) ] ]
      }
    , { level = Levels.gatehouse
      , budgetLeft = Way [] [ [ ( 2, Ram, "Gated" ), ( 12, Footman, "Gated" ) ] ]
      , survivors = Way [] [ [ ( 2, Ram, "Gated" ), ( 14, Footman, "Gated" ) ] ]
      }
    , { level = Levels.drawingFire
      , budgetLeft = Way [ ( Scout, OneStep Former ) ] [ [ ( 6, Footman, "Road" ), ( 9, Scout, "Road" ) ] ]
      , survivors = Way [ ( Scout, OneStep Former ) ] [ [ ( 7, Footman, "Road" ), ( 15, Scout, "Road" ) ] ]
      }
    , { level = Levels.shieldWall
      , budgetLeft = Way [] [ [ ( 3, Ram, "Gated" ), ( 2, Shieldbearer, "Gated" ), ( 8, Footman, "Gated" ) ] ]
      , survivors = Way [] [ [ ( 3, Ram, "Gated" ), ( 1, Shieldbearer, "Gated" ), ( 14, Footman, "Gated" ) ] ]
      }
    , { level = Levels.sappersRoad
      , budgetLeft = Way [] [ [ ( 3, Sapper, "Road" ), ( 10, Footman, "Road" ) ] ]
      , survivors = Way [] [ [ ( 4, Sapper, "Road" ), ( 10, Footman, "Road" ) ] ]
      }
    , { level = Levels.outOfReach
      , budgetLeft = Way [ ( Footman, TwoSteps Former Former ) ] [ [ ( 3, Catapult, "Road" ), ( 10, Footman, "Road" ) ] ]
      , survivors = Way [ ( Footman, TwoSteps Former Former ) ] [ [ ( 3, Catapult, "Road" ), ( 11, Footman, "Road" ) ] ]
      }
    , { level = Levels.heavyBolts
      , budgetLeft = Way [] [ [ ( 16, Footman, "Road" ) ] ]
      , survivors = Way [] [ [ ( 20, Footman, "Road" ) ] ]
      }
    , { level = Levels.boilingOil
      , budgetLeft = Way [ ( Ram, TwoSteps Former Former ) ] [ [ ( 3, Ram, "Gated" ), ( 4, Shieldbearer, "Gated" ), ( 4, Footman, "Gated" ) ] ]
      , survivors = Way [ ( Ram, TwoSteps Former Former ) ] [ [ ( 4, Ram, "Gated" ), ( 3, Shieldbearer, "Gated" ), ( 9, Footman, "Gated" ) ] ]
      }
    , { level = Levels.tarRoad
      , budgetLeft = Way [ ( Sapper, TwoSteps Latter Former ) ] [ [ ( 4, Sapper, "Road" ), ( 7, Footman, "Road" ) ] ]
      , survivors = Way [ ( Sapper, TwoSteps Latter Former ) ] [ [ ( 4, Sapper, "Road" ), ( 10, Footman, "Road" ) ] ]
      }
    , { level = Levels.lookout
      , budgetLeft = Way [ ( Sapper, TwoSteps Latter Former ) ] [ [ ( 3, Sapper, "Road" ), ( 8, Footman, "Road" ) ] ]
      , survivors = Way [ ( Sapper, TwoSteps Latter Former ) ] [ [ ( 3, Sapper, "Road" ), ( 12, Footman, "Road" ) ] ]
      }
    , { level = Levels.gauntlet
      , budgetLeft = Way [ ( Footman, OneStep Former ), ( Shieldbearer, TwoSteps Former Latter ) ] [ [ ( 6, Shieldbearer, "Road" ), ( 1, Priest, "Road" ), ( 4, Footman, "Road" ) ] ]
      , survivors = Way [ ( Footman, OneStep Latter ), ( Shieldbearer, TwoSteps Former Latter ) ] [ [ ( 6, Shieldbearer, "Road" ), ( 12, Footman, "Road" ) ] ]
      }
    , { level = Levels.reinforcements
      , budgetLeft = Way [ ( Footman, TwoSteps Former Former ), ( Sapper, OneStep Former ) ] [ [ ( 4, Sapper, "Road" ), ( 6, Footman, "Road" ) ], [ ( 2, Shieldbearer, "Road" ), ( 4, Footman, "Road" ) ] ]
      , survivors = Way [ ( Footman, TwoSteps Former Former ), ( Sapper, OneStep Former ) ] [ [ ( 4, Sapper, "Road" ), ( 6, Footman, "Road" ) ], [ ( 3, Shieldbearer, "Road" ), ( 6, Footman, "Road" ) ] ]
      }
    , { level = Levels.downTheBarrel
      , budgetLeft = Way [] [ [ ( 4, Sapper, "Road" ), ( 10, Footman, "Road" ) ] ]
      , survivors = Way [] [ [ ( 3, Sapper, "Road" ), ( 16, Footman, "Road" ) ] ]
      }
    , { level = Levels.fallingFire
      , budgetLeft = Way [] [ [ ( 3, Catapult, "Gated" ), ( 9, Footman, "Gated" ) ] ]
      , survivors = Way [] [ [ ( 3, Catapult, "Gated" ), ( 8, Footman, "Gated" ), ( 10, Scout, "Gated" ) ] ]
      }
    , { level = Levels.theStorm
      , budgetLeft = Way [ ( Sapper, TwoSteps Latter Former ), ( Footman, OneStep Latter ), ( Shieldbearer, OneStep Former ) ] [ [ ( 2, Sapper, "Road" ), ( 3, Shieldbearer, "Road" ), ( 8, Footman, "Road" ) ] ]
      , survivors = Way [ ( Sapper, TwoSteps Latter Former ), ( Footman, OneStep Latter ), ( Shieldbearer, OneStep Former ) ] [ [ ( 2, Sapper, "Road" ), ( 4, Shieldbearer, "Road" ), ( 12, Footman, "Road" ) ] ]
      }
    , { level = Levels.marksman
      , budgetLeft = Way [] [ [ ( 2, Shieldbearer, "Road" ), ( 3, Priest, "Road" ), ( 13, Footman, "Road" ) ] ]
      , survivors = Way [] [ [ ( 2, Shieldbearer, "Road" ), ( 3, Priest, "Road" ), ( 15, Footman, "Road" ) ] ]
      }
    , { level = Levels.crossroads
      , budgetLeft = Way [ ( Footman, TwoSteps Former Latter ) ] [ [ ( 2, Sapper, "West" ), ( 14, Footman, "West" ) ] ]
      , survivors = Way [] [ [ ( 3, Sapper, "West" ), ( 20, Footman, "West" ) ] ]
      }
    , { level = Levels.theReserve
      , budgetLeft = Way [ ( Footman, TwoSteps Former Former ), ( Sapper, TwoSteps Latter Former ) ] [ [ ( 3, Sapper, "East" ), ( 9, Footman, "East" ) ], [ ( 6, Shieldbearer, "West" ), ( 3, Priest, "West" ), ( 4, Footman, "West" ) ] ]
      , survivors = Way [] [ [ ( 3, Sapper, "East" ), ( 9, Footman, "East" ) ], [ ( 7, Shieldbearer, "West" ), ( 3, Priest, "West" ), ( 7, Footman, "West" ) ] ]
      }
    , { level = Levels.watch
      , budgetLeft = Way [ ( Sapper, TwoSteps Former Former ), ( Scout, TwoSteps Former Former ) ] [ [ ( 3, Sapper, "South" ), ( 10, Scout, "South" ), ( 9, Footman, "South" ) ] ]
      , survivors = Way [ ( Sapper, TwoSteps Former Former ), ( Scout, TwoSteps Former Former ) ] [ [ ( 3, Sapper, "South" ), ( 10, Scout, "South" ), ( 15, Footman, "South" ) ] ]
      }
    , { level = Levels.lastKeep
      , budgetLeft = Way [ ( Footman, TwoSteps Former Former ), ( Priest, OneStep Former ), ( Sapper, OneStep Latter ) ] [ [ ( 3, Priest, "East" ), ( 9, Footman, "East" ) ], [ ( 1, Ram, "West" ), ( 3, Priest, "West" ), ( 12, Footman, "West" ) ] ]
      , survivors = Way [ ( Footman, TwoSteps Former Former ), ( Priest, OneStep Former ), ( Sapper, OneStep Latter ) ] [ [ ( 10, Scout, "East" ) ], [ ( 5, Priest, "West" ), ( 2, Sapper, "West" ), ( 27, Footman, "West" ) ] ]
      }
    ]

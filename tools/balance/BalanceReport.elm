module BalanceReport exposing (suite)

{-| Balance report: plays fixed armies to the end on each level and prints
who wins. Not part of the test suite; `run.sh` copies this file into `tests/`
for one run and removes it again. It plays games with `Support.Siege`, the
same helper the par-army tests use.

The report is delivered as "failure" messages, because that is the only
way elm-test prints a computed string: one test per level, so elm-test
spreads the levels over the machine's cores.

To check a new level, add it to `levels` with the armies worth trying.

-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


type alias LevelReport =
    { name : String
    , level : Level
    , armies : List ( String, Army )
    }


{-| A level with waves: each army is one per wave.
-}
type alias WaveLevelReport =
    { name : String
    , level : Level
    , armies : List ( String, List Army )
    }


waveLevels : List WaveLevelReport
waveLevels =
    let
        r : Int -> UnitKind -> Army
        r n kind =
            List.repeat n ( kind, "Road" )

        w : Int -> UnitKind -> Army
        w n kind =
            List.repeat n ( kind, "West" )

        e : Int -> UnitKind -> Army
        e n kind =
            List.repeat n ( kind, "East" )

        s : Int -> UnitKind -> Army
        s n kind =
            List.repeat n ( kind, "South" )

        down : String -> List ( Int, UnitKind ) -> List Army
        down lane groups =
            [ List.concatMap (\( n, kind ) -> List.repeat n ( kind, lane )) groups ]
    in
    [ { name = "Down the Barrel"
      , level = Levels.downTheBarrel
      , armies = [ ( "3 sap 17 ftm", down "Road" [ ( 3, Sapper ), ( 17, Footman ) ] ), ( "6 shb 13 ftm", down "Road" [ ( 6, Shieldbearer ), ( 13, Footman ) ] ), ( "25 ftm", down "Road" [ ( 25, Footman ) ] ) ]
      }
    , { name = "Falling Fire"
      , level = Levels.fallingFire
      , armies = [ ( "5 ram 12 ftm", down "Gated" [ ( 5, Ram ), ( 12, Footman ) ] ), ( "4 ram 15 ftm", down "Gated" [ ( 4, Ram ), ( 15, Footman ) ] ), ( "3 cat 13 ftm", down "Gated" [ ( 3, Catapult ), ( 13, Footman ) ] ) ]
      }
    , { name = "The Storm"
      , level = Levels.theStorm
      , armies = [ ( "2 sap 6 shb 8 ftm", down "Road" [ ( 2, Sapper ), ( 6, Shieldbearer ), ( 8, Footman ) ] ), ( "2 sap 2 pri 14 ftm", down "Road" [ ( 2, Sapper ), ( 2, Priest ), ( 14, Footman ) ] ), ( "25 ftm", down "Road" [ ( 25, Footman ) ] ) ]
      }
    , { name = "The Marksman (nothing marked)"
      , level = Levels.marksman
      , armies = [ ( "3 cat 2 shb 10 ftm", down "Road" [ ( 3, Catapult ), ( 2, Shieldbearer ), ( 10, Footman ) ] ), ( "2 shb 3 pri 15 ftm", down "Road" [ ( 2, Shieldbearer ), ( 3, Priest ), ( 15, Footman ) ] ), ( "3 shb 3 sap 14 ftm", down "Road" [ ( 3, Shieldbearer ), ( 3, Sapper ), ( 14, Footman ) ] ) ]
      }
    , { name = "Reinforcements (wave 1 | wave 2)"
      , level = Levels.reinforcements
      , armies =
            [ ( "4 sap 6 ftm | 3 shb 6 ftm", [ r 4 Sapper ++ r 6 Footman, r 3 Shieldbearer ++ r 6 Footman ] )
            , ( "4 sap 6 ftm | 4 shb 4 ftm", [ r 4 Sapper ++ r 6 Footman, r 4 Shieldbearer ++ r 4 Footman ] )
            , ( "4 sap 6 ftm | 12 ftm", [ r 4 Sapper ++ r 6 Footman, r 12 Footman ] )
            , ( "4 sap 6 ftm | 2 cat 3 ftm", [ r 4 Sapper ++ r 6 Footman, r 2 Catapult ++ r 3 Footman ] )
            , ( "4 sap 6 ftm | 4 sap 2 ftm", [ r 4 Sapper ++ r 6 Footman, r 4 Sapper ++ r 2 Footman ] )
            , ( "4 sap 6 ftm | nothing", [ r 4 Sapper ++ r 6 Footman, [] ] )
            , ( "nothing | 4 sap 4 shb 10 ftm", [ [], r 4 Sapper ++ r 4 Shieldbearer ++ r 10 Footman ] )
            , ( "nothing | 4 sap 3 shb 6 ftm 6 ftm", [ [], r 4 Sapper ++ r 3 Shieldbearer ++ r 12 Footman ] )
            , ( "nothing | 3 shb 4 sap 12 ftm", [ [], r 3 Shieldbearer ++ r 4 Sapper ++ r 12 Footman ] )
            , ( "nothing | 4 sap 6 shb 6 ftm", [ [], r 4 Sapper ++ r 6 Shieldbearer ++ r 6 Footman ] )
            , ( "nothing | 28 ftm", [ [], r 28 Footman ] )
            , ( "16 ftm | 14 ftm", [ r 16 Footman, r 14 Footman ] )
            , ( "3 shb 9 ftm | 2 shb 6 ftm", [ r 3 Shieldbearer ++ r 9 Footman, r 2 Shieldbearer ++ r 6 Footman ] )
            ]
      }
    , { name = "The Reserve (wave 1 | wave 2, E and W the roads)"
      , level = Levels.theReserve
      , armies =
            [ ( "E 1 shb 13 ftm | W 2 ram 3 pri 5 ftm", [ e 1 Shieldbearer ++ e 13 Footman, w 2 Ram ++ w 3 Priest ++ w 5 Footman ] )
            , ( "E 1 shb 13 ftm | E 2 ram 3 pri 5 ftm", [ e 1 Shieldbearer ++ e 13 Footman, e 2 Ram ++ e 3 Priest ++ e 5 Footman ] )
            , ( "W 2 cat 8 ftm | E 1 ram 3 pri 6 ftm", [ w 2 Catapult ++ w 8 Footman, e 1 Ram ++ e 3 Priest ++ e 6 Footman ] )
            , ( "W 2 cat 8 ftm | W 1 ram 3 pri 6 ftm", [ w 2 Catapult ++ w 8 Footman, w 1 Ram ++ w 3 Priest ++ w 6 Footman ] )
            , ( "W 3 ram 8 ftm | E 3 pri 10 ftm", [ w 3 Ram ++ w 8 Footman, e 3 Priest ++ e 10 Footman ] )
            , ( "E 8 sct W 2 cat 4 ftm | W 3 pri 11 ftm", [ e 8 Scout ++ w 2 Catapult ++ w 4 Footman, w 3 Priest ++ w 11 Footman ] )
            , ( "E 10 sct | W 10 ftm 3 pri 8 ftm", [ e 10 Scout, w 10 Footman ++ w 3 Priest ++ w 8 Footman ] )
            , ( "E 1 sct | W 2 cat 3 pri 18 ftm", [ e 1 Scout, w 2 Catapult ++ w 3 Priest ++ w 18 Footman ] )
            ]
      }
    , { name = "The Last Keep (wave 1 | wave 2, E, W and S the roads)"
      , level = Levels.lastKeep
      , armies =
            [ ( "E 18 ftm | S 2 cat 2 sap 6 ftm", [ e 18 Footman, s 2 Catapult ++ s 2 Sapper ++ s 6 Footman ] )
            , ( "E 18 ftm | E 2 cat 2 sap 6 ftm", [ e 18 Footman, e 2 Catapult ++ e 2 Sapper ++ e 6 Footman ] )
            , ( "E 10 ftm | W 2 cat 16 ftm 1 ram", [ e 10 Footman, w 2 Catapult ++ w 16 Footman ++ w 1 Ram ] )
            , ( "S 2 cat 9 ftm | E 12 ftm 4 shb", [ s 2 Catapult ++ s 9 Footman, e 12 Footman ++ e 4 Shieldbearer ] )
            , ( "S 2 cat 9 ftm | S 12 ftm 4 shb", [ s 2 Catapult ++ s 9 Footman, s 12 Footman ++ s 4 Shieldbearer ] )
            , ( "S 2 cat 9 ftm | S 6 pri 2 ftm", [ s 2 Catapult ++ s 9 Footman, s 6 Priest ++ s 2 Footman ] )
            , ( "W 2 cat 14 sct | E 4 sap 12 ftm", [ w 2 Catapult ++ w 14 Scout, e 4 Sapper ++ e 12 Footman ] )
            , ( "E 10 sct | S 4 sap 23 ftm", [ e 10 Scout, s 4 Sapper ++ s 23 Footman ] )
            , ( "nothing | S 4 sap 28 ftm", [ [], s 4 Sapper ++ s 28 Footman ] )
            ]
      }
    ]


levels : List LevelReport
levels =
    [ { name = "Crossroads"
      , level = Levels.crossroads
      , armies =
            [ ( "4 rams 4 shb 8 ftm, West", List.repeat 4 ( Ram, "West" ) ++ List.repeat 4 ( Shieldbearer, "West" ) ++ List.repeat 8 ( Footman, "West" ) )
            , ( "4 rams 4 shb 8 ftm, North", List.repeat 4 ( Ram, "North" ) ++ List.repeat 4 ( Shieldbearer, "North" ) ++ List.repeat 8 ( Footman, "North" ) )
            , ( "4 sap 16 ftm, North", List.repeat 4 ( Sapper, "North" ) ++ List.repeat 16 ( Footman, "North" ) )
            , ( "4 sap 16 ftm, West", List.repeat 4 ( Sapper, "West" ) ++ List.repeat 16 ( Footman, "West" ) )
            , ( "28 footmen, West", List.repeat 28 ( Footman, "West" ) )
            , ( "28 footmen, North", List.repeat 28 ( Footman, "North" ) )
            ]
      }
    , { name = "The Watch"
      , level = Levels.watch
      , armies =
            [ ( "6 sap 13 ftm, South", List.repeat 6 ( Sapper, "South" ) ++ List.repeat 13 ( Footman, "South" ) )
            , ( "6 sap 13 ftm, East", List.repeat 6 ( Sapper, "East" ) ++ List.repeat 13 ( Footman, "East" ) )
            , ( "2 cat 1 sap 8 shb, East", List.repeat 2 ( Catapult, "East" ) ++ List.repeat 1 ( Sapper, "East" ) ++ List.repeat 8 ( Shieldbearer, "East" ) )
            , ( "2 cat 1 sap 8 shb, South", List.repeat 2 ( Catapult, "South" ) ++ List.repeat 1 ( Sapper, "South" ) ++ List.repeat 8 ( Shieldbearer, "South" ) )
            , ( "2 cat 19 ftm, South", List.repeat 2 ( Catapult, "South" ) ++ List.repeat 19 ( Footman, "South" ) )
            , ( "28 footmen, South", List.repeat 28 ( Footman, "South" ) )
            , ( "28 footmen, East", List.repeat 28 ( Footman, "East" ) )
            ]
      }
    , { name = "The Approach"
      , level = Levels.approach
      , armies =
            [ ( "10 footmen", List.repeat 10 ( Footman, "Road" ) )
            , ( "7 footmen", List.repeat 7 ( Footman, "Road" ) )
            , ( "5 footmen", List.repeat 5 ( Footman, "Road" ) )
            ]
      }
    , { name = "Two Roads"
      , level = Levels.twoRoads
      , armies =
            [ ( "24 footmen, North", List.repeat 24 ( Footman, "North" ) )
            , ( "24 footmen, South", List.repeat 24 ( Footman, "South" ) )
            , ( "24 footmen, split", List.concat (List.repeat 12 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            , ( "20 footmen, split", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            , ( "20 footmen, North", List.repeat 20 ( Footman, "North" ) )
            , ( "20 footmen, South", List.repeat 20 ( Footman, "South" ) )
            , ( "4 rams + 8 ftm, North", List.repeat 4 ( Ram, "North" ) ++ List.repeat 8 ( Footman, "North" ) )
            , ( "4 rams + 8 ftm, South", List.repeat 4 ( Ram, "South" ) ++ List.repeat 8 ( Footman, "South" ) )
            , ( "4 rams + 8 footmen, split", List.concat (List.repeat 2 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ List.concat (List.repeat 4 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            , ( "4 rams alone, North", List.repeat 4 ( Ram, "North" ) )
            , ( "3 rams + 11 footmen, South", List.repeat 3 ( Ram, "South" ) ++ List.repeat 11 ( Footman, "South" ) )
            , ( "3 rams + 11 footmen, North", List.repeat 3 ( Ram, "North" ) ++ List.repeat 11 ( Footman, "North" ) )
            ]
      }
    , { name = "The Long Way"
      , level = Levels.longWay
      , armies =
            [ ( "20 footmen, Long", List.repeat 20 ( Footman, "Long" ) )
            , ( "10 footmen, Long", List.repeat 10 ( Footman, "Long" ) )
            , ( "20 footmen, Short", List.repeat 20 ( Footman, "Short" ) )
            , ( "20 footmen, split", List.concat (List.repeat 10 [ ( Footman, "Long" ), ( Footman, "Short" ) ]) )
            , ( "4 rams + 8 ftm, Long", List.repeat 4 ( Ram, "Long" ) ++ List.repeat 8 ( Footman, "Long" ) )
            , ( "4 rams + 8 ftm, Short", List.repeat 4 ( Ram, "Short" ) ++ List.repeat 8 ( Footman, "Short" ) )
            , ( "4 rams alone, Long", List.repeat 4 ( Ram, "Long" ) )
            ]
      }
    , { name = "Kill Zone"
      , level = Levels.killZone
      , armies =
            [ ( "5 rams + 18 ftm, North", List.repeat 5 ( Ram, "North" ) ++ List.repeat 18 ( Footman, "North" ) )
            , ( "5 rams + 18 ftm, South", List.repeat 5 ( Ram, "South" ) ++ List.repeat 18 ( Footman, "South" ) )
            , ( "18 footmen (limit), split", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            , ( "18 footmen (limit), North", List.repeat 20 ( Footman, "North" ) )
            , ( "9 ftm then 5 rams, North", List.repeat 9 ( Footman, "North" ) ++ List.repeat 5 ( Ram, "North" ) )
            , ( "5 rams (limit) + 9 ftm, South", List.repeat 5 ( Ram, "South" ) ++ List.repeat 9 ( Footman, "South" ) )
            , ( "5 rams (limit) + 9 ftm, North", List.repeat 5 ( Ram, "North" ) ++ List.repeat 9 ( Footman, "North" ) )
            , ( "4 rams + 12 footmen, North", List.repeat 4 ( Ram, "North" ) ++ List.repeat 12 ( Footman, "North" ) )
            , ( "5 rams alone, split", List.concat (List.repeat 2 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ [ ( Ram, "North" ) ] )
            , ( "4 rams + 12 footmen, split", List.concat (List.repeat 2 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ List.concat (List.repeat 6 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            ]
      }
    , { name = "The Gatehouse"
      , level = Levels.gatehouse
      , armies =
            [ ( "20 footmen, Gated", List.repeat 20 ( Footman, "Gated" ) )
            , ( "20 footmen, Open", List.repeat 20 ( Footman, "Open" ) )
            , ( "20 footmen, split", List.concat (List.repeat 10 [ ( Footman, "Gated" ), ( Footman, "Open" ) ]) )
            , ( "4 rams + 8 ftm, Gated", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 8 ( Footman, "Gated" ) )
            , ( "4 rams + 8 ftm, Open", List.repeat 4 ( Ram, "Open" ) ++ List.repeat 8 ( Footman, "Open" ) )
            , ( "4 rams alone, Gated", List.repeat 4 ( Ram, "Gated" ) )
            , ( "2 rams + 14 footmen, Gated", List.repeat 2 ( Ram, "Gated" ) ++ List.repeat 14 ( Footman, "Gated" ) )
            , ( "14 footmen + 2 rams, Gated", List.repeat 14 ( Footman, "Gated" ) ++ List.repeat 2 ( Ram, "Gated" ) )
            , ( "1 ram + 17 footmen, Gated", List.repeat 1 ( Ram, "Gated" ) ++ List.repeat 17 ( Footman, "Gated" ) )
            ]
      }
    , { name = "Drawing Fire"
      , level = Levels.drawingFire
      , armies =
            [ ( "10 footmen, then 10 scouts", List.repeat 10 ( Footman, "Road" ) ++ List.repeat 10 ( Scout, "Road" ) )
            , ( "10 scouts, then 10 footmen", List.repeat 10 ( Scout, "Road" ) ++ List.repeat 10 ( Footman, "Road" ) )
            , ( "8 footmen, then 14 scouts", List.repeat 8 ( Footman, "Road" ) ++ List.repeat 14 ( Scout, "Road" ) )
            , ( "12 footmen, then 6 scouts", List.repeat 12 ( Footman, "Road" ) ++ List.repeat 6 ( Scout, "Road" ) )
            , ( "footman, scout, x10", List.concat (List.repeat 10 [ ( Footman, "Road" ), ( Scout, "Road" ) ]) )
            , ( "15 footmen", List.repeat 15 ( Footman, "Road" ) )
            , ( "30 scouts", List.repeat 30 ( Scout, "Road" ) )
            ]
      }
    , { name = "Shield Wall"
      , level = Levels.shieldWall
      , armies =
            [ ( "4 rams/4 shields/6 footmen", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 4 ( Shieldbearer, "Gated" ) ++ List.repeat 6 ( Footman, "Gated" ) )
            , ( "3 rams/4 shields/9 footmen", List.repeat 3 ( Ram, "Gated" ) ++ List.repeat 4 ( Shieldbearer, "Gated" ) ++ List.repeat 9 ( Footman, "Gated" ) )
            , ( "3 rams/1 shield/14 footmen", List.repeat 3 ( Ram, "Gated" ) ++ List.repeat 1 ( Shieldbearer, "Gated" ) ++ List.repeat 14 ( Footman, "Gated" ) )
            , ( "4 shields/4 rams/6 footmen", List.repeat 4 ( Shieldbearer, "Gated" ) ++ List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 6 ( Footman, "Gated" ) )
            , ( "8 rams alone", List.repeat 8 ( Ram, "Gated" ) )
            , ( "4 rams alone", List.repeat 4 ( Ram, "Gated" ) )
            , ( "4 rams + 14 footmen", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 14 ( Footman, "Gated" ) )
            , ( "13 shieldbearers", List.repeat 13 ( Shieldbearer, "Gated" ) )
            , ( "26 footmen", List.repeat 26 ( Footman, "Gated" ) )
            ]
      }
    , { name = "Sappers' Road"
      , level = Levels.sappersRoad
      , armies =
            [ ( "4 sappers, then 10 footmen", List.repeat 4 ( Sapper, "Road" ) ++ List.repeat 10 ( Footman, "Road" ) )
            , ( "3 sappers, then 12 footmen", List.repeat 3 ( Sapper, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "5 sappers, then 7 footmen", List.repeat 5 ( Sapper, "Road" ) ++ List.repeat 7 ( Footman, "Road" ) )
            , ( "1 shield, 3 sappers, 9 ftm", [ ( Shieldbearer, "Road" ) ] ++ List.repeat 3 ( Sapper, "Road" ) ++ List.repeat 9 ( Footman, "Road" ) )
            , ( "10 footmen, then 4 sappers", List.repeat 10 ( Footman, "Road" ) ++ List.repeat 4 ( Sapper, "Road" ) )
            , ( "8 sappers", List.repeat 8 ( Sapper, "Road" ) )
            , ( "2 shields, then 16 footmen", List.repeat 2 ( Shieldbearer, "Road" ) ++ List.repeat 16 ( Footman, "Road" ) )
            , ( "10 footmen, then 20 scouts", List.repeat 10 ( Footman, "Road" ) ++ List.repeat 20 ( Scout, "Road" ) )
            , ( "20 footmen", List.repeat 20 ( Footman, "Road" ) )
            ]
      }
    , { name = "Out of Reach"
      , level = Levels.outOfReach
      , armies =
            [ ( "3 catapults, 11 footmen", List.repeat 3 ( Catapult, "Road" ) ++ List.repeat 11 ( Footman, "Road" ) )
            , ( "2 catapults, 16 footmen", List.repeat 2 ( Catapult, "Road" ) ++ List.repeat 16 ( Footman, "Road" ) )
            , ( "4 catapults, 7 footmen", List.repeat 4 ( Catapult, "Road" ) ++ List.repeat 7 ( Footman, "Road" ) )
            , ( "5 catapults", List.repeat 5 ( Catapult, "Road" ) )
            , ( "3 catapults, shield, 9 ftm", List.repeat 3 ( Catapult, "Road" ) ++ [ ( Shieldbearer, "Road" ) ] ++ List.repeat 9 ( Footman, "Road" ) )
            , ( "9 ftm, shield, 3 catapults", List.repeat 9 ( Footman, "Road" ) ++ [ ( Shieldbearer, "Road" ) ] ++ List.repeat 3 ( Catapult, "Road" ) )
            , ( "4 sappers, then 15 footmen", List.repeat 4 ( Sapper, "Road" ) ++ List.repeat 15 ( Footman, "Road" ) )
            , ( "2 shields, then 21 footmen", List.repeat 2 ( Shieldbearer, "Road" ) ++ List.repeat 21 ( Footman, "Road" ) )
            , ( "12 footmen, then 26 scouts", List.repeat 12 ( Footman, "Road" ) ++ List.repeat 26 ( Scout, "Road" ) )
            , ( "25 footmen", List.repeat 25 ( Footman, "Road" ) )
            ]
      }
    , { name = "Heavy Bolts"
      , level = Levels.heavyBolts
      , armies =
            [ ( "20 footmen", List.repeat 20 ( Footman, "Road" ) )
            , ( "16 footmen", List.repeat 16 ( Footman, "Road" ) )
            , ( "40 scouts", List.repeat 40 ( Scout, "Road" ) )
            , ( "2 rams, then 14 footmen", List.repeat 2 ( Ram, "Road" ) ++ List.repeat 14 ( Footman, "Road" ) )
            , ( "2 catapults, 11 footmen", List.repeat 2 ( Catapult, "Road" ) ++ List.repeat 11 ( Footman, "Road" ) )
            , ( "4 rams, then 8 footmen", List.repeat 4 ( Ram, "Road" ) ++ List.repeat 8 ( Footman, "Road" ) )
            , ( "6 rams, then 2 footmen", List.repeat 6 ( Ram, "Road" ) ++ List.repeat 2 ( Footman, "Road" ) )
            , ( "10 shieldbearers", List.repeat 10 ( Shieldbearer, "Road" ) )
            , ( "3 catapults, 6 footmen", List.repeat 3 ( Catapult, "Road" ) ++ List.repeat 6 ( Footman, "Road" ) )
            , ( "8 sappers", List.repeat 8 ( Sapper, "Road" ) )
            ]
      }
    , { name = "Boiling Oil"
      , level = Levels.boilingOil
      , armies =
            [ ( "4 rams/5 shields/6 ftm", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ List.repeat 6 ( Footman, "Gated" ) )
            , ( "4 rams alone (the limit)", List.repeat 4 ( Ram, "Gated" ) )
            , ( "4 rams, then 8 shields", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 8 ( Shieldbearer, "Gated" ) )
            , ( "4 rams/4 shields/8 ftm", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 4 ( Shieldbearer, "Gated" ) ++ List.repeat 8 ( Footman, "Gated" ) )
            , ( "4 rams, then 16 footmen", List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 16 ( Footman, "Gated" ) )
            , ( "3 rams, then 19 footmen", List.repeat 3 ( Ram, "Gated" ) ++ List.repeat 19 ( Footman, "Gated" ) )
            , ( "3 rams/5 shields/9 ftm", List.repeat 3 ( Ram, "Gated" ) ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ List.repeat 9 ( Footman, "Gated" ) )
            , ( "28 footmen", List.repeat 28 ( Footman, "Gated" ) )
            , ( "56 scouts", List.repeat 56 ( Scout, "Gated" ) )
            , ( "14 shieldbearers", List.repeat 14 ( Shieldbearer, "Gated" ) )
            ]
      }
    , { name = "Tar Road"
      , level = Levels.tarRoad
      , armies =
            [ ( "4 sappers, then 10 footmen", List.repeat 4 ( Sapper, "Road" ) ++ List.repeat 10 ( Footman, "Road" ) )
            , ( "3 sappers, then 12 footmen", List.repeat 3 ( Sapper, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "2 catapults, 11 footmen", List.repeat 2 ( Catapult, "Road" ) ++ List.repeat 11 ( Footman, "Road" ) )
            , ( "4 shields, 12 footmen", List.repeat 4 ( Shieldbearer, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "3 shields, 14 footmen", List.repeat 3 ( Shieldbearer, "Road" ) ++ List.repeat 14 ( Footman, "Road" ) )
            , ( "2 shields, 16 footmen", List.repeat 2 ( Shieldbearer, "Road" ) ++ List.repeat 16 ( Footman, "Road" ) )
            , ( "10 shieldbearers", List.repeat 10 ( Shieldbearer, "Road" ) )
            , ( "10 footmen, then 4 sappers", List.repeat 10 ( Footman, "Road" ) ++ List.repeat 4 ( Sapper, "Road" ) )
            , ( "10 footmen, 20 scouts", List.repeat 10 ( Footman, "Road" ) ++ List.repeat 20 ( Scout, "Road" ) )
            , ( "20 footmen", List.repeat 20 ( Footman, "Road" ) )
            ]
      }
    , { name = "The Lookout"
      , level = Levels.lookout
      , armies =
            [ ( "3 sappers, then 12 footmen", List.repeat 3 ( Sapper, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "2 sappers, then 15 footmen", List.repeat 2 ( Sapper, "Road" ) ++ List.repeat 15 ( Footman, "Road" ) )
            , ( "4 sappers, then 10 footmen", List.repeat 4 ( Sapper, "Road" ) ++ List.repeat 10 ( Footman, "Road" ) )
            , ( "2 catapults, 11 footmen", List.repeat 2 ( Catapult, "Road" ) ++ List.repeat 11 ( Footman, "Road" ) )
            , ( "1 catapult, 15 footmen", List.repeat 1 ( Catapult, "Road" ) ++ List.repeat 15 ( Footman, "Road" ) )
            , ( "1 sapper, then 17 footmen", List.repeat 1 ( Sapper, "Road" ) ++ List.repeat 17 ( Footman, "Road" ) )
            , ( "12 footmen, then 3 sappers", List.repeat 12 ( Footman, "Road" ) ++ List.repeat 3 ( Sapper, "Road" ) )
            , ( "2 shields, 16 footmen", List.repeat 2 ( Shieldbearer, "Road" ) ++ List.repeat 16 ( Footman, "Road" ) )
            , ( "4 shields, 12 footmen", List.repeat 4 ( Shieldbearer, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "10 shieldbearers", List.repeat 10 ( Shieldbearer, "Road" ) )
            , ( "20 footmen", List.repeat 20 ( Footman, "Road" ) )
            ]
      }
    , { name = "The Gauntlet"
      , level = Levels.gauntlet
      , armies =
            [ ( "shb, 3 shb+pri pairs, 7 ftm", gauntlet 1 3 7 )
            , ( "3 shb+pri pairs, 9 ftm", gauntlet 0 3 9 )
            , ( "4 shb+pri pairs, 4 ftm", gauntlet 0 4 4 )
            , ( "4 shb, 3 pri, 7 ftm", List.repeat 4 ( Shieldbearer, "Road" ) ++ List.repeat 3 ( Priest, "Road" ) ++ List.repeat 7 ( Footman, "Road" ) )
            , ( "7 shb (priests swapped), 7 ftm", List.repeat 7 ( Shieldbearer, "Road" ) ++ List.repeat 7 ( Footman, "Road" ) )
            , ( "8 shb, 8 ftm", List.repeat 8 ( Shieldbearer, "Road" ) ++ List.repeat 8 ( Footman, "Road" ) )
            , ( "12 shieldbearers", List.repeat 12 ( Shieldbearer, "Road" ) )
            , ( "4 priests, 12 footmen", List.repeat 4 ( Priest, "Road" ) ++ List.repeat 12 ( Footman, "Road" ) )
            , ( "24 footmen", List.repeat 24 ( Footman, "Road" ) )
            ]
      }
    ]


{-| On The Gauntlet: some shieldbearers, then shieldbearer-priest pairs,
then footmen.
-}
gauntlet : Int -> Int -> Int -> Army
gauntlet leading pairs footmen =
    List.repeat leading ( Shieldbearer, "Road" )
        ++ List.concat (List.repeat pairs [ ( Shieldbearer, "Road" ), ( Priest, "Road" ) ])
        ++ List.repeat footmen ( Footman, "Road" )


suite : Test
suite =
    let
        everyLevel : List WaveLevelReport
        everyLevel =
            List.map (\report -> { name = report.name, level = report.level, armies = List.map (Tuple.mapSecond List.singleton) report.armies }) levels ++ waveLevels
    in
    Test.describe "balance report"
        (List.indexedMap
            (\index report ->
                Test.test report.name <|
                    \_ ->
                        -- run.sh puts the levels in order by the first
                        -- line, checks it has them all, and prints each up
                        -- to its first blank line.
                        Expect.fail ("BALANCE LEVEL " ++ String.fromInt (index + 1) ++ " OF " ++ String.fromInt (List.length everyLevel) ++ "\n" ++ reportLevel report)
            )
            everyLevel
        )


reportLevel : WaveLevelReport -> String
reportLevel { name, level, armies } =
    name
        :: List.map (reportArmy level) armies
        |> String.join "\n"


reportArmy : Level -> ( String, List Army ) -> String
reportArmy level ( name, army ) =
    "  "
        ++ String.padRight 28 ' ' name
        ++ String.padRight 30 ' ' (result level army)
        ++ String.fromInt (Siege.winsOverWaves (List.range 1 50) level army)
        ++ "/50 wins"


result : Level -> List Army -> String
result level army =
    let
        final : Game.Game
        final =
            Siege.playOutWaves level army (Random.initialSeed 2026)
    in
    case Game.status final of
        Over Victory ->
            "WIN"

        Over Defeat ->
            "lose (keep " ++ String.fromInt (Game.keepHp final) ++ ")"

        _ ->
            -- Everything bought is gone but money is left: the real game
            -- waits for more orders rather than calling it a defeat.
            "waiting (" ++ String.fromInt (Game.budget final) ++ " budget left)"

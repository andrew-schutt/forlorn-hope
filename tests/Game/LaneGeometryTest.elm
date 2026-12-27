module Game.LaneGeometryTest exposing (suite)

import Expect
import Fuzz
import Game.Board as Board
import Game.Level as Level exposing (Lane)
import Length
import Point2d
import Quantity
import Test exposing (Test)


suite : Test
suite =
    Test.describe "lane paths (tile center to tile center)"
        [ Test.test "the North lane is 15 m long (8 east, 2 south, 5 east)" <|
            \_ ->
                Level.laneLength north
                    |> Length.inMeters
                    |> Expect.within (Expect.Absolute 1.0e-9) 15
        , Test.test "distance 0 is the center of the spawn tile" <|
            \_ ->
                Level.pointOnLane north Quantity.zero
                    |> Expect.equal (Board.tileCenter { column = 0, row = 7 })
        , Test.test "9 m along the North lane is one tile down the first turn" <|
            \_ ->
                Level.pointOnLane north (Length.meters 9)
                    |> Point2d.toMeters
                    |> Expect.all
                        [ .x >> Expect.within (Expect.Absolute 1.0e-9) 8.5
                        , .y >> Expect.within (Expect.Absolute 1.0e-9) 6.5
                        ]
        , Test.test "the full length is the center of the last tile, next to the keep" <|
            \_ ->
                Level.pointOnLane north (Level.laneLength north)
                    |> Point2d.toMeters
                    |> Expect.all
                        [ .x >> Expect.within (Expect.Absolute 1.0e-9) 13.5
                        , .y >> Expect.within (Expect.Absolute 1.0e-9) 5.5
                        ]
        , Test.fuzz (Fuzz.floatRange -5 30) "every point along a lane lies on one of that lane's tiles" <|
            \meters ->
                Level.lanes Level.twoRoads
                    |> List.map
                        (\lane ->
                            Board.tileAt (Level.size Level.twoRoads) (Level.pointOnLane lane (Length.meters meters))
                                |> Maybe.map (\tile -> List.member tile (Level.laneTiles lane))
                        )
                    |> List.all ((==) (Just True))
                    |> Expect.equal True
        ]


north : Lane
north =
    Level.lanes Level.twoRoads
        |> List.filter (\lane -> Level.laneName lane == "North")
        |> List.head
        |> Maybe.withDefault (Level.laneFrom { name = "missing", start = { column = 0, row = 0 }, legs = [] })

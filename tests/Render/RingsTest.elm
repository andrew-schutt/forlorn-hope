module Render.RingsTest exposing (suite)

import Expect
import Fuzz
import Game.Board as Board exposing (Tile)
import Game.Level as Level
import Game.Levels as Levels
import Game.Tower as Tower
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Quantity
import Render.Board
import Render.Rings as Rings
import Test exposing (Test)


suite : Test
suite =
    Test.describe "A range ring is drawn only where there is ground, so a long range can't run off the canvas"
        [ Test.test "a ring with room around it is drawn whole" <|
            \_ ->
                Rings.arcs roomy { tile = { column = 10, row = 10 }, radius = Length.meters 6 }
                    |> List.length
                    |> Expect.equal Rings.pieces
        , Test.fuzz (Fuzz.map3 ring (Fuzz.intRange 0 14) (Fuzz.intRange 0 8) (Fuzz.floatAtLeast 0.5 |> Fuzz.map (min 8))) "no piece leaves the ground, half a meter past the board" <|
            \given ->
                Rings.arcs board given
                    |> List.concatMap (\( from, to ) -> [ from, to ])
                    |> List.filter (onGround >> not)
                    |> Expect.equal []
        , Test.test "a ring past the north edge keeps its southern half" <|
            \_ ->
                let
                    given : { tile : Tile, radius : Length }
                    given =
                        { tile = { column = 7, row = 8 }, radius = Length.meters 5 }

                    southern : ( Point2d Meters coordinates, Point2d Meters coordinates ) -> Bool
                    southern ( from, to ) =
                        Quantity.max (Point2d.yCoordinate from) (Point2d.yCoordinate to)
                            |> Quantity.lessThanOrEqualTo (Length.meters 8.501)
                in
                Rings.arcs board given
                    |> List.filter southern
                    |> List.length
                    |> Expect.equal (Rings.pieces // 2)
        , Test.test "a tower's ring is as wide as its reach; a mortar's second as wide as its blind spot" <|
            \_ ->
                [ Tower.Sniper, Tower.Mortar ]
                    |> List.map (\kind -> Rings.around { tile = { column = 1, row = 1 }, kind = kind } |> List.map (.radius >> Length.inMeters))
                    |> Expect.equal [ [ 6 ], [ 5, 1.5 ] ]
        , Test.test "every shipped tower that can stand on a level has its rings built, a mortar two" <|
            \_ ->
                Levels.all
                    |> List.filter
                        (\level ->
                            let
                                sites : List Level.TowerSite
                                sites =
                                    Level.towers level ++ List.concatMap Level.waveSites (Level.waves level)
                            in
                            Rings.count (Rings.meshes level)
                                /= List.length sites
                                + List.length (List.filter (\site -> Tower.blindSpot site.kind /= Nothing) sites)
                        )
                    |> List.map Level.name
                    |> Expect.equal []
        ]


roomy : Board.Size
roomy =
    { columns = 21, rows = 21 }


board : Board.Size
board =
    { columns = 15, rows = 9 }


ring : Int -> Int -> Float -> { tile : Tile, radius : Length }
ring column row radius =
    { tile = { column = column, row = row }, radius = Length.meters radius }


onGround : Point2d Meters coordinates -> Bool
onGround point =
    let
        { x, y } =
            Point2d.toMeters point
    in
    x >= -Render.Board.rim && y >= -Render.Board.rim && x <= 15 + Render.Board.rim && y <= 9 + Render.Board.rim

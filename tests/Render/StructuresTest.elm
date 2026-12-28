module Render.StructuresTest exposing (suite)

import Expect
import Game
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Level as Level
import Game.Levels as Levels
import Game.Tower exposing (Rank(..))
import Point3d
import Random
import Render.Structures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Structures"
        [ Test.test "only the tower the game says is destroyed is drawn as rubble" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp { column = 3, row = 6 } 0
                    |> Game.towers
                    |> List.filter Render.Structures.isRubble
                    |> List.map .tile
                    |> Expect.equal [ { column = 3, row = 6 } ]
        , Test.test "while planning nothing is rubble" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> Game.towers
                    |> List.filter Render.Structures.isRubble
                    |> Expect.equal []
        , Test.test "a tower's health, which sets how tall it is drawn, follows its HP; full while planning" <|
            \_ ->
                let
                    planning : Game.Game
                    planning =
                        Game.init Levels.twoRoads (Random.initialSeed 1)

                    healthAt : List Battle.Tower -> Tile -> List Float
                    healthAt towers tile =
                        towers |> List.filter (\tower -> tower.tile == tile) |> List.map Render.Structures.towerHealth

                    damaged : List Battle.Tower
                    damaged =
                        planning
                            |> Game.startAssault
                            |> Game.setTowerHp { column = 3, row = 6 } 25
                            |> Game.towers
                in
                ( healthAt damaged { column = 3, row = 6 }
                , healthAt damaged { column = 3, row = 2 }
                , healthAt (Game.towers planning) { column = 3, row = 6 }
                )
                    |> Expect.equal ( [ 0.25 ], [ 1 ], [ 1 ] )
        , Test.test "each rank above the first is drawn with studs of its own number" <|
            \_ ->
                List.map Render.Structures.studCount [ RankOne, RankTwo, RankThree ]
                    |> Expect.equal [ 0, 2, 3 ]
        , Test.test "the camera's high points cover every tile a reserve tower may take, on both roads" <|
            \_ ->
                let
                    tops : List ( Float, Float )
                    tops =
                        Render.Structures.tops Levels.theReserve |> List.map (Point3d.toMeters >> (\{ x, y } -> ( x, y )))

                    covered : Tile -> Bool
                    covered { column, row } =
                        List.any (\( x, y ) -> abs (x - toFloat column - 0.5) < 0.5 && abs (y - toFloat row - 0.5) < 0.5) tops
                in
                Level.waves Levels.theReserve
                    |> List.concatMap (.reserve >> List.concatMap .tiles)
                    |> List.map (\( _, tile ) -> covered tile)
                    |> Expect.equal (List.repeat 8 True)
        ]

module Render.StructuresTest exposing (suite)

import Expect
import Game
import Game.Level as Level
import Random
import Render.Structures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Structures"
        [ Test.test "only the tower the game says is destroyed is drawn as rubble" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp ( 3, 6 ) 0
                    |> Game.towers
                    |> List.filter Render.Structures.isRubble
                    |> List.map .tile
                    |> Expect.equal [ ( 3, 6 ) ]
        , Test.test "while planning nothing is rubble" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 1)
                    |> Game.towers
                    |> List.filter Render.Structures.isRubble
                    |> Expect.equal []
        , Test.test "a tower's health, which sets how tall it is drawn, follows its HP; full while planning" <|
            \_ ->
                let
                    planning : Game.Game
                    planning =
                        Game.init Level.level (Random.initialSeed 1)

                    healthAt : List Game.Tower -> ( Int, Int ) -> List Float
                    healthAt towers tile =
                        towers |> List.filter (\tower -> tower.tile == tile) |> List.map Render.Structures.towerHealth

                    damaged : List Game.Tower
                    damaged =
                        planning
                            |> Game.startAssault
                            |> Game.setTowerHp ( 3, 6 ) 25
                            |> Game.towers
                in
                ( healthAt damaged ( 3, 6 )
                , healthAt damaged ( 3, 2 )
                , healthAt (Game.towers planning) ( 3, 6 )
                )
                    |> Expect.equal ( [ 0.25 ], [ 1 ], [ 1 ] )
        ]

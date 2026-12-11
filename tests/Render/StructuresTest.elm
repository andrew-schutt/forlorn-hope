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
                let
                    towers : List Game.Tower
                    towers =
                        Game.init Level.level (Random.initialSeed 1)
                            |> Game.startAssault
                            |> Game.setTowerHp ( 3, 6 ) 0
                            |> Game.towers
                in
                Level.towers Level.level
                    |> List.filter (\site -> Render.Structures.isRubble towers site.tile)
                    |> List.map .tile
                    |> Expect.equal [ ( 3, 6 ) ]
        , Test.test "while planning (no towers on the field yet) nothing is rubble" <|
            \_ ->
                Level.towers Level.level
                    |> List.filter (\site -> Render.Structures.isRubble [] site.tile)
                    |> Expect.equal []
        , Test.test "a tower's health, which sets how tall it is drawn, follows its HP; full while planning" <|
            \_ ->
                let
                    towers : List Game.Tower
                    towers =
                        Game.init Level.level (Random.initialSeed 1)
                            |> Game.startAssault
                            |> Game.setTowerHp ( 3, 6 ) 25
                            |> Game.towers
                in
                ( Render.Structures.towerHealth towers ( 3, 6 )
                , Render.Structures.towerHealth towers ( 3, 2 )
                , Render.Structures.towerHealth [] ( 3, 6 )
                )
                    |> Expect.equal ( 0.25, 1, 1 )
        ]

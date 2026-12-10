module Game.TowerTest exposing (suite)

import Expect
import Game
import Game.Level as Level
import Game.Tower as Tower exposing (TowerKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Tower"
        [ Test.test "the archer tower keeps the slice's numbers (2.5 m range, a shot every 40 ticks, 8-12 damage) and has 100 HP" <|
            \_ ->
                Tower.stats Archer
                    |> Expect.equal
                        { name = "Archer tower"
                        , range = Length.meters 2.5
                        , cooldownTicks = 40
                        , damageMin = 8
                        , damageMax = 12
                        , maxHp = 100
                        }
        , Test.test "every kind's damage range is the right way round and its cooldown positive" <|
            \_ ->
                Tower.all
                    |> List.map Tower.stats
                    |> List.filter (\stats -> stats.damageMin > stats.damageMax || stats.damageMin < 0 || stats.cooldownTicks < 1)
                    |> List.map .name
                    |> Expect.equal []
        , Test.test "each tower on the field is the kind its site in the level names" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> List.map (\tower -> ( tower.tile, tower.kind ))
                    |> Expect.equal (List.map (\site -> ( site.tile, site.kind )) (Level.towers Level.level))
        ]

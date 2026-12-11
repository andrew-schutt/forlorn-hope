module Game.TowerTest exposing (suite)

import Expect
import Game
import Game.Level as Level
import Game.Tower as Tower exposing (Targeting(..), TowerKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Tower"
        [ Test.test "the archer tower keeps the slice's numbers (2.5 m range, a shot every 40 ticks, 8-12 damage, nearest unit first) and has 100 HP" <|
            \_ ->
                Tower.stats Archer
                    |> Expect.equal
                        { name = "Archer tower"
                        , range = Length.meters 2.5
                        , cooldownTicks = 40
                        , damageMin = 8
                        , damageMax = 12
                        , maxHp = 100
                        , targeting = Nearest
                        }
        , Test.test "every kind's damage range is the right way round and its cooldown positive" <|
            \_ ->
                Tower.all
                    |> List.map Tower.stats
                    |> List.filter (\stats -> stats.damageMin > stats.damageMax || stats.damageMin < 0 || stats.cooldownTicks < 1)
                    |> List.map .name
                    |> Expect.equal []
        , Test.test "while planning, the towers are the level's, every one standing at full HP and ready" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 0)
                    |> Game.towers
                    |> Expect.equal
                        (Level.towers Level.level
                            |> List.map (\site -> { tile = site.tile, kind = site.kind, condition = Game.Standing { hp = (Tower.stats site.kind).maxHp, cooldown = 0 } })
                        )
        , Test.test "starting the assault doesn't change the towers" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> Expect.equal (Game.towers (Game.init Level.level (Random.initialSeed 0)))
        , Test.test "each tower on the field is the kind its site in the level names" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> List.map (\tower -> ( tower.tile, tower.kind ))
                    |> Expect.equal (List.map (\site -> ( site.tile, site.kind )) (Level.towers Level.level))
        ]

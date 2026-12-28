module Game.TowerTest exposing (suite)

import Expect
import Game
import Game.Battle as Battle
import Game.Hp as Hp
import Game.Level as Level
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Damage(..), Role(..), Targeting(..), TowerKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Battle.Tower"
        [ Test.test "the archer tower keeps the slice's numbers (2.5 m range, a shot every 40 ticks, 8-12 damage, nearest unit first) and has 100 HP" <|
            \_ ->
                Tower.stats Archer
                    |> Expect.equal
                        { name = "Archer tower"
                        , description = "Quick, light shots at the nearest unit."
                        , range = Length.meters 2.5
                        , maxHp = 100
                        , role = Shoots { cooldownTicks = Ticks.fromInt 40, damage = Roll { min = 8, max = 12 }, targeting = Nearest }
                        }
        , Test.test "every kind's numbers are sensible: a shooter's damage (a roll the right way round and not negative, a fixed amount of at least 1, or a share of max HP from 1% to 100%) and a positive cooldown; a spotter's speed-up at least 1%" <|
            \_ ->
                let
                    sensible : Tower.Damage -> Bool
                    sensible damage =
                        case damage of
                            Roll roll ->
                                roll.min <= roll.max && roll.min >= 0

                            Fixed amount ->
                                amount >= 1

                            ShareOfMaxHp share ->
                                share.percent >= 1 && share.percent <= 100

                    ok : Tower.Stats -> Bool
                    ok stats =
                        case stats.role of
                            Shoots shooting ->
                                sensible shooting.damage && Ticks.toInt shooting.cooldownTicks >= 1

                            Spots spotting ->
                                spotting.fasterPercent >= 1
                in
                Tower.all
                    |> List.map Tower.stats
                    |> List.filter (not << ok)
                    |> List.map .name
                    |> Expect.equal []
        , Test.test "Tower.all lists every kind once, by following Tower.after from the archer tower to the last kind" <|
            \_ ->
                ( Tower.all
                , List.map Tower.after Tower.all
                )
                    |> Expect.equal
                        ( [ Archer, Ballista, Cauldron, Lookout, Cannon, Mortar, Spire, Sniper ]
                        , List.map Just (List.drop 1 Tower.all) ++ [ Nothing ]
                        )
        , Test.test "every tower kind has a one-line description for the HUD" <|
            \_ ->
                Tower.all
                    |> List.filter
                        (\kind ->
                            let
                                description : String
                                description =
                                    (Tower.stats kind).description
                            in
                            String.isEmpty (String.trim description) || String.contains "\n" description
                        )
                    |> Expect.equal []
        , Test.test "the lookout's description gives its real reach and speed-up" <|
            \_ ->
                let
                    stats : Tower.Stats
                    stats =
                        Tower.stats Lookout

                    percent : String
                    percent =
                        case stats.role of
                            Spots spotting ->
                                String.fromInt spotting.fasterPercent ++ "%"

                            Shoots _ ->
                                "(not a spotter)"
                in
                ( String.contains percent stats.description
                , String.contains (String.fromFloat (Length.inMeters stats.range) ++ " m") stats.description
                )
                    |> Expect.equal ( True, True )
        , Test.test "tar and gates have one-line descriptions for the HUD too" <|
            \_ ->
                [ Level.tarPitDescription, Level.gateDescription Levels.gatehouse, Level.gateDescription Levels.crossroads ]
                    |> List.filter (\description -> String.isEmpty (String.trim description) || String.contains "\n" description)
                    |> Expect.equal []
        , Test.test "Tower.shooting gives a shooter's numbers and nothing for a spotter" <|
            \_ ->
                Tower.all
                    |> List.map (\kind -> ( kind, Tower.shooting kind == Nothing ))
                    |> Expect.equal [ ( Archer, False ), ( Ballista, False ), ( Cauldron, False ), ( Lookout, True ), ( Cannon, False ), ( Mortar, False ), ( Spire, False ), ( Sniper, False ) ]
        , Test.test "while planning, the towers are the level's, every one standing at full HP and ready" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 0)
                    |> Game.towers
                    |> List.map (\tower -> { tile = tower.tile, kind = tower.kind, condition = tower.condition })
                    |> Expect.equal
                        (Level.towers Levels.twoRoads
                            |> List.map (\site -> { tile = site.tile, kind = site.kind, condition = Battle.Standing { hp = Hp.full (Tower.stats site.kind).maxHp, cooldown = Ticks.zero } })
                        )
        , Test.test "starting the assault doesn't change the towers" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> Expect.equal (Game.towers (Game.init Levels.twoRoads (Random.initialSeed 0)))
        , Test.test "each tower on the field is the kind its site in the level names" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> List.map (\tower -> ( tower.tile, tower.kind ))
                    |> Expect.equal (List.map (\site -> ( site.tile, site.kind )) (Level.towers Levels.twoRoads))
        ]

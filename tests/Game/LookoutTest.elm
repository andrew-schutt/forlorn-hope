module Game.LookoutTest exposing (suite)

{-| The lookout tower: a support tower. It never shoots. Every other tower
within its range, while the lookout stands, waits only 4/5 of its usual
time between shots: 25% more shots. Lookouts don't stack, and a destroyed
one helps nobody.
-}

import Expect
import Game exposing (Game, TowerCondition(..), UnitSetup)
import Game.Board exposing (Tile)
import Game.Level as Level exposing (Lane, Level)
import Game.Tower as Tower exposing (Role(..), TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the lookout tower"
        [ Test.test "the test levels have the towers they say (the fallback isn't used)" <|
            \_ ->
                [ [ ( shooter, Archer ), ( near, Lookout ) ]
                , [ ( shooter, Archer ), ( far, Lookout ) ]
                , [ ( shooter, Archer ), ( near, Lookout ), ( alsoNear, Lookout ) ]
                , [ ( shooter, Archer ), ( twoAway, Lookout ) ]
                , [ ( shooter, Archer ), ( knightsMove, Lookout ) ]
                ]
                    |> List.filter (\towers -> (withTowers towers |> Level.towers |> List.map (\site -> ( site.tile, site.kind ))) /= towers)
                    |> Expect.equal []
        , Test.test "its numbers: range 2 m, and towers near it fire 25% faster" <|
            \_ ->
                ( Tower.stats Lookout |> .range, Tower.stats Lookout |> .role )
                    |> Expect.equal ( Length.meters 2, Spots { fasterPercent = 25 } )
        , Test.test "it never shoots: units right beside it lose no HP and no bolt appears" <|
            \_ ->
                duel [ ( near, Lookout ) ] [ ramAt 2.5, ramAt 3, ramAt 3.5 ]
                    |> Game.steps 200
                    |> (\game -> ( Game.units game |> List.map .hp, Game.shots game ))
                    |> Expect.equal ( [ 120, 120, 120 ], [] )
        , Test.test "an archer tower within its range waits 32 ticks after a shot instead of 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( near, Lookout ) ]
                    |> Expect.equal (Just 32)
        , Test.test "an archer tower out of its range waits the usual 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( far, Lookout ) ]
                    |> Expect.equal (Just 40)
        , Test.test "its reach includes exactly 2 m: an archer two tiles straight away waits 32" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( twoAway, Lookout ) ]
                    |> Expect.equal (Just 32)
        , Test.test "a knight's move away (about 2.24 m) is out of reach: the archer waits 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( knightsMove, Lookout ) ]
                    |> Expect.equal (Just 40)
        , Test.test "a destroyed lookout helps nobody: the archer waits 40" <|
            \_ ->
                duel [ ( shooter, Archer ), ( near, Lookout ) ] [ ramAt 3 ]
                    |> Game.setTowerHp near 0
                    |> Game.steps 1
                    |> cooldownAt shooter
                    |> Expect.equal (Just 40)
        , Test.test "two lookouts don't stack: still 32" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( near, Lookout ), ( alsoNear, Lookout ) ]
                    |> Expect.equal (Just 32)
        , Test.test "it speeds up every kind of tower: a ballista waits 96 instead of 120, a cauldron 120 instead of 150" <|
            \_ ->
                ( cooldownAfterFirstShot [ ( shooter, Ballista ), ( near, Lookout ) ]
                , cooldownAfterFirstShot [ ( shooter, Cauldron ), ( near, Lookout ) ]
                )
                    |> Expect.equal ( Just 96, Just 120 )
        , Test.test "over 4 seconds an archer near a lookout hits a ram 8 times instead of 6" <|
            \_ ->
                -- Shots at ticks 1, 33, 65, ..., 225 (8 of them) against
                -- 1, 41, ..., 201 (6). A ram from 2 m walks 3.2 m in 4 s,
                -- staying in range.
                ( hitsIn 240 [ ( shooter, Archer ), ( near, Lookout ) ], hitsIn 240 [ ( shooter, Archer ) ] )
                    |> Expect.equal ( 8, 6 )
        , Test.test "it can be destroyed like any tower: a sapper beside it tears it down" <|
            \_ ->
                -- The lookout at (3, 6) is beside the North lane; a sapper
                -- stops 3 m along and needs 4 hits of 25.
                duel [ ( shooter, Lookout ) ] [ { kind = Sapper, lane = north, progress = Length.meters 2.9, hp = 60 } ]
                    |> Game.steps 200
                    |> Game.towers
                    |> List.map .condition
                    |> Expect.equal [ Destroyed ]
        , spedUp
        ]


{-| `Game.spedUpBy`, which the HUD uses to outline the towers a hovered
lookout is speeding up. It must agree with the cooldown rule above.
-}
spedUp : Test
spedUp =
    Test.describe "which towers it speeds up (Game.spedUpBy, shown on hover)"
        [ Test.test "the test levels have the towers they say (the fallback isn't used)" <|
            \_ ->
                [ spreadOut, [ ( far, Lookout ), ( twoAway, Lookout ), ( near, Archer ) ] ]
                    |> List.filter (\towers -> (withTowers towers |> Level.towers |> List.map (\site -> ( site.tile, site.kind ))) /= towers)
                    |> Expect.equal []
        , Test.test "while planning: the shooters within 2 m, exactly 2 m included, and not those a knight's move or 3 m away" <|
            \_ ->
                Game.init (withTowers spreadOut) (Random.initialSeed 1)
                    |> Game.spedUpBy far
                    |> List.map .tile
                    |> Expect.equal [ near, knightsMove ]
        , Test.test "during the assault, the same towers" <|
            \_ ->
                duel spreadOut []
                    |> Game.spedUpBy far
                    |> List.map .tile
                    |> Expect.equal [ near, knightsMove ]
        , Test.test "another lookout in reach isn't listed: it never shoots" <|
            \_ ->
                duel [ ( far, Lookout ), ( twoAway, Lookout ), ( near, Archer ) ] []
                    |> Game.spedUpBy far
                    |> List.map .tile
                    |> Expect.equal [ near ]
        , Test.test "a destroyed lookout speeds up nothing" <|
            \_ ->
                duel spreadOut []
                    |> Game.setTowerHp far 0
                    |> Game.spedUpBy far
                    |> Expect.equal []
        , Test.test "a destroyed tower in reach isn't listed" <|
            \_ ->
                duel spreadOut []
                    |> Game.setTowerHp near 0
                    |> Game.spedUpBy far
                    |> List.map .tile
                    |> Expect.equal [ knightsMove ]
        , Test.test "a tower that isn't a lookout speeds up nothing, and neither does an empty tile" <|
            \_ ->
                ( duel spreadOut [] |> Game.spedUpBy near, duel spreadOut [] |> Game.spedUpBy ( 0, 0 ) )
                    |> Expect.equal ( [], [] )
        , Test.test "it agrees with the cooldown rule: an archer it lists waits 32, one it doesn't waits 40" <|
            \_ ->
                -- The shooter tile is the one `cooldownAfterFirstShot`
                -- watches; the lookout is listed as speeding it up or not.
                [ [ ( shooter, Archer ), ( near, Lookout ) ]
                , [ ( shooter, Archer ), ( twoAway, Lookout ) ]
                , [ ( shooter, Archer ), ( knightsMove, Lookout ) ]
                , [ ( shooter, Archer ), ( far, Lookout ) ]
                ]
                    |> List.map
                        (\towers ->
                            let
                                lookoutTile : Tile
                                lookoutTile =
                                    List.filter (\( _, kind ) -> kind == Lookout) towers |> List.head |> Maybe.map Tuple.first |> Maybe.withDefault ( 0, 0 )
                            in
                            ( duel towers [] |> Game.spedUpBy lookoutTile |> List.map .tile, cooldownAfterFirstShot towers )
                        )
                    |> Expect.equal
                        [ ( [ shooter ], Just 32 )
                        , ( [ shooter ], Just 32 )
                        , ( [], Just 40 )
                        , ( [], Just 40 )
                        ]
        ]



-- HELPERS


{-| Beside the North lane's first leg; its center is 1 m from the lane.
-}
shooter : Tile
shooter =
    ( 3, 6 )


{-| 1 m from the shooter, off every lane.
-}
near : Tile
near =
    ( 3, 5 )


{-| Also within 2 m of the shooter, off every lane.
-}
alsoNear : Tile
alsoNear =
    ( 4, 5 )


{-| Exactly 2 m from the shooter (two tiles straight), off every lane.
-}
twoAway : Tile
twoAway =
    ( 3, 4 )


{-| About 2.24 m from the shooter (one across, two along), off every lane.
-}
knightsMove : Tile
knightsMove =
    ( 4, 4 )


{-| 3 m from the shooter, off every lane.
-}
far : Tile
far =
    ( 3, 3 )


{-| A lookout at `far` (3, 3), with an archer 2 m away at `near`, a
cauldron about 1.41 m away at `knightsMove`, an archer about 2.24 m away
at `alsoNear`, and a ballista 3 m away at `shooter`.
-}
spreadOut : List ( Tile, TowerKind )
spreadOut =
    [ ( far, Lookout ), ( near, Archer ), ( knightsMove, Cauldron ), ( alsoNear, Archer ), ( shooter, Ballista ) ]


withTowers : List ( Tile, TowerKind ) -> Level
withTowers towers =
    Level.definition Level.level
        |> (\definition ->
                Level.fromDefinition
                    { definition
                        | units = Unit.all
                        , towers = List.map (\( tile, kind ) -> { tile = tile, kind = kind }) towers
                    }
           )
        |> Result.withDefault Level.approach


duel : List ( Tile, TowerKind ) -> List UnitSetup -> Game
duel towers fieldUnits =
    Game.assaultUnderWay
        { level = withTowers towers
        , seed = Random.initialSeed 42
        , budget = 0
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


north : Lane
north =
    Level.lanes Level.level |> List.head |> Maybe.withDefault { name = "", start = ( 0, 0 ), legs = [] }


ramAt : Float -> UnitSetup
ramAt meters =
    { kind = Ram, lane = north, progress = Length.meters meters, hp = 120 }


cooldownAt : Tile -> Game -> Maybe Int
cooldownAt tile game =
    Game.towers game
        |> List.filter (\tower -> tower.tile == tile)
        |> List.head
        |> Maybe.andThen
            (\tower ->
                case tower.condition of
                    Standing standing ->
                        Just standing.cooldown

                    Destroyed ->
                        Nothing
            )


{-| The shooter's cooldown right after its first shot, at a ram in range.
-}
cooldownAfterFirstShot : List ( Tile, TowerKind ) -> Maybe Int
cooldownAfterFirstShot towers =
    duel towers [ ramAt 3 ]
        |> Game.steps 1
        |> cooldownAt shooter


{-| How many ticks out of so many a lone ram (from 2 m) loses HP in.
-}
hitsIn : Int -> List ( Tile, TowerKind ) -> Int
hitsIn ticks towers =
    List.range 1 ticks
        |> List.foldl
            (\_ ( current, hits ) ->
                let
                    next : Game
                    next =
                        Game.steps 1 current

                    hp : Game -> List Int
                    hp =
                        Game.units >> List.map .hp
                in
                if hp next /= hp current then
                    ( next, hits + 1 )

                else
                    ( next, hits )
            )
            ( duel towers [ ramAt 2 ], 0 )
        |> Tuple.second

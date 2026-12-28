module Game.LookoutTest exposing (suite)

{-| The lookout tower: a support tower. It never shoots. Every other tower
within its range, while the lookout stands, waits only 4/5 of its usual
time between shots: 25% more shots. Lookouts don't stack, and a destroyed
one helps nobody.
-}

import Expect exposing (Expectation)
import Game exposing (Game, UnitSetup)
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Role(..), TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the lookout tower"
        [ Test.test "the test levels are accepted and have the towers they say" <|
            \_ ->
                [ [ ( shooter, Archer ), ( near, Lookout ) ]
                , [ ( shooter, Archer ), ( far, Lookout ) ]
                , [ ( shooter, Archer ), ( near, Lookout ), ( alsoNear, Lookout ) ]
                , [ ( shooter, Archer ), ( twoAway, Lookout ) ]
                , [ ( shooter, Archer ), ( knightsMove, Lookout ) ]
                ]
                    |> List.filter (\towers -> (Fixtures.accept (withTowers towers) |> Result.map towersOf) /= Ok towers)
                    |> Expect.equal []
        , Test.test "its numbers: range 2 m, and towers near it fire 25% faster" <|
            \_ ->
                ( Tower.stats Lookout |> .range, Tower.stats Lookout |> .role )
                    |> Expect.equal ( Length.meters 2, Spots { fasterPercent = 25 } )
        , Test.test "it never shoots: units right beside it lose no HP and no bolt appears" <|
            \_ ->
                duel [ ( near, Lookout ) ] [ ramAt 2.5, ramAt 3, ramAt 3.5 ] <|
                    \fight ->
                        fight
                            |> Game.steps 200
                            |> (\game -> ( Game.units game |> List.map (.hp >> Hp.left), Game.shots game ))
                            |> Expect.equal ( [ 120, 120, 120 ], [] )
        , Test.test "an archer tower within its range waits 32 ticks after a shot instead of 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( near, Lookout ) ]
                    |> Expect.equal (Ok (Just 32))
        , Test.test "an archer tower out of its range waits the usual 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( far, Lookout ) ]
                    |> Expect.equal (Ok (Just 40))
        , Test.test "its reach includes exactly 2 m: an archer two tiles straight away waits 32" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( twoAway, Lookout ) ]
                    |> Expect.equal (Ok (Just 32))
        , Test.test "a knight's move away (about 2.24 m) is out of reach: the archer waits 40" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( knightsMove, Lookout ) ]
                    |> Expect.equal (Ok (Just 40))
        , Test.test "a destroyed lookout helps nobody: the archer waits 40" <|
            \_ ->
                duel [ ( shooter, Archer ), ( near, Lookout ) ] [ ramAt 3 ] <|
                    \fight ->
                        fight
                            |> Game.setTowerHp near 0
                            |> Game.steps 1
                            |> cooldownAt shooter
                            |> Expect.equal (Just 40)
        , Test.test "two lookouts don't stack: still 32" <|
            \_ ->
                cooldownAfterFirstShot [ ( shooter, Archer ), ( near, Lookout ), ( alsoNear, Lookout ) ]
                    |> Expect.equal (Ok (Just 32))
        , Test.test "it speeds up every kind of tower: a ballista waits 96 instead of 120, a cauldron 120 instead of 150" <|
            \_ ->
                ( cooldownAfterFirstShot [ ( shooter, Ballista ), ( near, Lookout ) ]
                , cooldownAfterFirstShot [ ( shooter, Cauldron ), ( near, Lookout ) ]
                )
                    |> Expect.equal ( Ok (Just 96), Ok (Just 120) )
        , Test.test "over 4 seconds an archer near a lookout hits a ram 8 times instead of 6" <|
            \_ ->
                -- Shots at ticks 1, 33, 65, ..., 225 (8 of them) against
                -- 1, 41, ..., 201 (6). A ram from 2 m walks 3.2 m in 4 s,
                -- staying in range.
                ( hitsIn 240 [ ( shooter, Archer ), ( near, Lookout ) ], hitsIn 240 [ ( shooter, Archer ) ] )
                    |> Expect.equal ( Ok 8, Ok 6 )
        , Test.test "it can be destroyed like any tower: a sapper beside it tears it down" <|
            \_ ->
                -- The lookout at (3, 6) is beside the North lane; a sapper
                -- stops 3 m along and needs 4 hits of 25.
                duel [ ( shooter, Lookout ) ] [ { kind = Sapper, lane = north, progress = Length.meters 2.9, hp = 60 } ] <|
                    \fight ->
                        fight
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
        [ Test.test "the test levels are accepted and have the towers they say" <|
            \_ ->
                [ spreadOut, [ ( far, Lookout ), ( twoAway, Lookout ), ( near, Archer ) ] ]
                    |> List.filter (\towers -> (Fixtures.accept (withTowers towers) |> Result.map towersOf) /= Ok towers)
                    |> Expect.equal []
        , Test.test "while planning: the shooters within 2 m, exactly 2 m included, and not those a knight's move or 3 m away" <|
            \_ ->
                Fixtures.build (withTowers spreadOut) <|
                    \level ->
                        Game.init level (Random.initialSeed 1)
                            |> Game.spedUpBy far
                            |> List.map .tile
                            |> Expect.equal [ near, knightsMove ]
        , Test.test "during the assault, the same towers" <|
            \_ ->
                duel spreadOut [] <|
                    \fight ->
                        fight
                            |> Game.spedUpBy far
                            |> List.map .tile
                            |> Expect.equal [ near, knightsMove ]
        , Test.test "another lookout in reach isn't listed: it never shoots" <|
            \_ ->
                duel [ ( far, Lookout ), ( twoAway, Lookout ), ( near, Archer ) ] [] <|
                    \fight ->
                        fight
                            |> Game.spedUpBy far
                            |> List.map .tile
                            |> Expect.equal [ near ]
        , Test.test "a destroyed lookout speeds up nothing" <|
            \_ ->
                duel spreadOut [] <|
                    \fight ->
                        fight
                            |> Game.setTowerHp far 0
                            |> Game.spedUpBy far
                            |> Expect.equal []
        , Test.test "a destroyed tower in reach isn't listed" <|
            \_ ->
                duel spreadOut [] <|
                    \fight ->
                        fight
                            |> Game.setTowerHp near 0
                            |> Game.spedUpBy far
                            |> List.map .tile
                            |> Expect.equal [ knightsMove ]
        , Test.test "a tower that isn't a lookout speeds up nothing, and neither does an empty tile" <|
            \_ ->
                duel spreadOut [] <|
                    \game ->
                        ( Game.spedUpBy near game, Game.spedUpBy { column = 0, row = 0 } game )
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
                                    List.filter (\( _, kind ) -> kind == Lookout) towers |> List.head |> Maybe.map Tuple.first |> Maybe.withDefault { column = 0, row = 0 }
                            in
                            ( battle towers [] |> Result.map (Game.spedUpBy lookoutTile >> List.map .tile), cooldownAfterFirstShot towers )
                        )
                    |> Expect.equal
                        [ ( Ok [ shooter ], Ok (Just 32) )
                        , ( Ok [ shooter ], Ok (Just 32) )
                        , ( Ok [], Ok (Just 40) )
                        , ( Ok [], Ok (Just 40) )
                        ]
        ]



-- HELPERS


{-| Beside the North lane's first leg; its center is 1 m from the lane.
-}
shooter : Tile
shooter =
    { column = 3, row = 6 }


{-| 1 m from the shooter, off every lane.
-}
near : Tile
near =
    { column = 3, row = 5 }


{-| Also within 2 m of the shooter, off every lane.
-}
alsoNear : Tile
alsoNear =
    { column = 4, row = 5 }


{-| Exactly 2 m from the shooter (two tiles straight), off every lane.
-}
twoAway : Tile
twoAway =
    { column = 3, row = 4 }


{-| About 2.24 m from the shooter (one across, two along), off every lane.
-}
knightsMove : Tile
knightsMove =
    { column = 4, row = 4 }


{-| 3 m from the shooter, off every lane.
-}
far : Tile
far =
    { column = 3, row = 3 }


{-| A lookout at `far` (3, 3), with an archer 2 m away at `near`, a
cauldron about 1.41 m away at `knightsMove`, an archer about 2.24 m away
at `alsoNear`, and a ballista 3 m away at `shooter`.
-}
spreadOut : List ( Tile, TowerKind )
spreadOut =
    [ ( far, Lookout ), ( near, Archer ), ( knightsMove, Cauldron ), ( alsoNear, Archer ), ( shooter, Ballista ) ]


{-| Two Roads with these towers and no others, offering every unit.
-}
withTowers : List ( Tile, TowerKind ) -> Level.Definition
withTowers towers =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | units = Unit.all
                    , towers = List.map (\( tile, kind ) -> { tile = tile, kind = kind, rank = Tower.RankOne }) towers
                }
           )


towersOf : Level -> List ( Tile, TowerKind )
towersOf level =
    Level.towers level |> List.map (\site -> ( site.tile, site.kind ))


{-| Runs the test on an assault with these towers and units.
-}
duel : List ( Tile, TowerKind ) -> List UnitSetup -> (Game -> Expectation) -> Expectation
duel towers fieldUnits test =
    Fixtures.build (withTowers towers) (\level -> test (assault fieldUnits level))


{-| An assault with these towers and units, or why the layout was rejected.
-}
battle : List ( Tile, TowerKind ) -> List UnitSetup -> Result String Game
battle towers fieldUnits =
    Fixtures.accept (withTowers towers) |> Result.map (assault fieldUnits)


assault : List UnitSetup -> Level -> Game
assault fieldUnits level =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 42
        , budget = 0
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


north : Lane
north =
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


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
                        Just (Ticks.toInt standing.cooldown)

                    Destroyed ->
                        Nothing
            )


{-| The shooter's cooldown right after its first shot, at a ram in range.
-}
cooldownAfterFirstShot : List ( Tile, TowerKind ) -> Result String (Maybe Int)
cooldownAfterFirstShot towers =
    battle towers [ ramAt 3 ]
        |> Result.map (Game.steps 1 >> cooldownAt shooter)


{-| How many ticks out of so many a lone ram (from 2 m) loses HP in.
-}
hitsIn : Int -> List ( Tile, TowerKind ) -> Result String Int
hitsIn ticks towers =
    battle towers [ ramAt 2 ] |> Result.map (hitsOver ticks)


hitsOver : Int -> Game -> Int
hitsOver ticks start =
    List.range 1 ticks
        |> List.foldl
            (\_ ( current, hits ) ->
                let
                    next : Game
                    next =
                        Game.steps 1 current

                    hp : Game -> List Int
                    hp =
                        Game.units >> List.map (.hp >> Hp.left)
                in
                if hp next /= hp current then
                    ( next, hits + 1 )

                else
                    ( next, hits )
            )
            ( start, 0 )
        |> Tuple.second

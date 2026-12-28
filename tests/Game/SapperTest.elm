module Game.SapperTest exposing (suite)

{-| The sapper stops beside the first standing tower next to its lane,
damages it until it falls, then walks on. Tower damage is a real rule of
the game, not the `Game.setTowerHp` fixture: a destroyed tower stays
destroyed (fuzzed in `GameTest`).
-}

import Expect
import Game exposing (Game, UnitSetup)
import Game.Battle exposing (TowerCondition(..), UnitAction(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the sapper"
        [ Test.test "the test levels offer every unit and have their one tower" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        Fixtures.build (towerOnly { column = 13, row = 6 }) <|
                            \besideKeep ->
                                [ oneTower, besideKeep ]
                                    |> List.map (\level -> ( Level.units level, List.map .tile (Level.towers level) ))
                                    |> Expect.equal [ ( Unit.all, [ towerTile ] ), ( Unit.all, [ { column = 13, row = 6 } ] ) ]
        , stopsBesideTowers
        , sapping
        , Test.test "only sappers damage towers: every other kind has no tower damage" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> kind /= Sapper && Unit.towerDamage (Unit.stats kind) /= 0)
                    |> Expect.equal []
        , Test.test "the sapper's tower damage is at least 1, or it would stand at a tower forever" <|
            \_ ->
                Unit.towerDamage (Unit.stats Sapper)
                    |> Expect.atLeast 1
        ]


{-| Where on its lane a sapper stops for a tower, from the level's
geometry. Two Roads' North lane runs from (0, 7) east to (8, 7), south to
(8, 5), then east to (13, 5); its k-th tile's center is k meters along it.
-}
stopsBesideTowers : Test
stopsBesideTowers =
    Test.describe "where a sapper stops"
        [ Test.test "level with a tower that shares an edge with a lane tile: at that tile's center" <|
            \_ ->
                Lane.sapStop north { column = 3, row = 6 }
                    |> Expect.equal (Just (Length.meters 3))
        , Test.test "at the first such tile in walking order, if the tower touches several" <|
            \_ ->
                -- (9, 6) touches (8, 6), 9 m along, and (9, 5), 11 m along.
                Lane.sapStop north { column = 9, row = 6 }
                    |> Expect.equal (Just (Length.meters 9))
        , Test.test "not for a tower that only touches the lane at a corner" <|
            \_ ->
                -- (9, 8) touches (8, 7) only diagonally.
                Lane.sapStop north { column = 9, row = 8 }
                    |> Expect.equal Nothing
        , Test.test "not for a tower two tiles from the lane" <|
            \_ ->
                Lane.sapStop north { column = 3, row = 2 }
                    |> Expect.equal Nothing
        , Test.test "not beside the last tile, where a sapper has already reached the keep" <|
            \_ ->
                -- (13, 6) touches only the North lane's last tile, (13, 5).
                Lane.sapStop north { column = 13, row = 6 }
                    |> Expect.equal Nothing
        , Test.test "not beside the spawn tile, where a stopped sapper would block the lane" <|
            \_ ->
                -- (0, 6) touches only the spawn tile (0, 7).
                Lane.sapStop north { column = 0, row = 6 }
                    |> Expect.equal Nothing
        ]


sapping : Test
sapping =
    Test.describe "sapping"
        [ Test.test "a sapper walking past a standing tower beside its lane stops level with it and saps it" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        let
                            after : Game
                            after =
                                duel oneTower [ sapperAt 2.9 ] |> Game.steps 10
                        in
                        after
                            |> Game.units
                            |> List.map (\unit -> ( Length.inMeters unit.progress, unit.action |> sappingTile after ))
                            |> Expect.equal [ ( 3, Just towerTile ) ]
        , Test.test "it hits on arriving, then again each time its cooldown runs out, for its tower damage" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        let
                            arrived : Game
                            arrived =
                                duel oneTower [ sapperAt 3 ] |> Game.steps 1
                        in
                        ( towerHp arrived, towerHp (Game.steps (Ticks.toInt sapper.attackCooldownTicks) arrived) )
                            |> Expect.equal
                                ( Just (archer.maxHp - sapperDamage)
                                , Just (archer.maxHp - 2 * sapperDamage)
                                )
        , Test.test "the tower is destroyed when its HP runs out, and the sapper walks on" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        duel oneTower [ sapperAt 3 ]
                            |> Game.setTowerHp towerTile sapperDamage
                            |> Game.steps 2
                            |> Expect.all
                                [ conditionAt towerTile >> Expect.equal (Just Destroyed)
                                , Game.units
                                    >> List.map (\unit -> ( unit.action, unit.progress |> Quantity.greaterThan (Length.meters 3) ))
                                    >> Expect.equal [ ( Walking, True ) ]
                                ]
        , Test.test "a destroyed tower is not sapped: the sapper walks past it" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        duel oneTower [ sapperAt 2.9 ]
                            |> Game.setTowerHp towerTile 0
                            |> Game.steps 10
                            |> Game.units
                            |> List.map (\unit -> ( unit.action, unit.progress |> Quantity.greaterThan (Length.meters 3) ))
                            |> Expect.equal [ ( Walking, True ) ]
        , Test.test "other units walk past towers without stopping" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        -- 30 ticks: even the catapult (0.6 m/s) gets past 3 m.
                        duel oneTower (List.map (\kind -> at kind 2.9) (List.filter (\kind -> kind /= Sapper) Unit.all))
                            |> Game.steps 30
                            |> Game.units
                            |> List.filter (\unit -> unit.action == Walking && (unit.progress |> Quantity.greaterThan (Length.meters 3)))
                            |> List.map .kind
                            |> Expect.equal (List.filter (\kind -> kind /= Sapper) Unit.all)
        , Test.test "a sapper passing a tower beside the last tile walks into the keep and leaves the tower whole" <|
            \_ ->
                Fixtures.build (towerOnly { column = 13, row = 6 }) <|
                    \besideKeep ->
                        Game.assaultUnderWay
                            { level = besideKeep
                            , seed = Random.initialSeed 42
                            , budget = 0
                            , keepHp = 100
                            , units = [ sapperAt 14.9 ]
                            , waiting = []
                            , shots = []
                            }
                            |> Game.steps 10
                            |> Expect.all
                                [ Game.units >> Expect.equal []
                                , Game.keepHp >> Expect.equal (100 - sapper.keepDamage)
                                , -- The tower may have fired at the sapper; only its HP matters.
                                  towerHpAt { column = 13, row = 6 } >> Expect.equal (Just archer.maxHp)
                                ]
        , Test.test "two sappers at one tower both hit it" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        duel oneTower [ sapperAt 3, sapperAt 3 ]
                            |> Game.steps 1
                            |> towerHp
                            |> Expect.equal (Just (archer.maxHp - 2 * sapperDamage))
        , Test.test "sappers left alone destroy the tower and then reach the keep" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        -- Enough sappers to outlast the one tower's fire.
                        duel oneTower (List.repeat 4 (sapperAt 2))
                            |> Game.steps 1200
                            |> Expect.all
                                [ conditionAt towerTile >> Expect.equal (Just Destroyed)
                                , Game.keepHp >> Expect.lessThan 100
                                ]
        ]



-- HELPERS


towerTile : Tile
towerTile =
    { column = 3, row = 6 }


{-| Two Roads with only the tower at (3, 6), beside the North lane's first
leg, offering every unit.
-}
oneTowerDefinition : Level.Definition
oneTowerDefinition =
    towerOnly towerTile


{-| Two Roads with a single tower at the given tile, offering every unit.
-}
towerOnly : Tile -> Level.Definition
towerOnly tile =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | units = Unit.all, towers = [ { tile = tile, kind = Archer, rank = Tower.RankOne } ] })


duel : Level -> List UnitSetup -> Game
duel oneTower fieldUnits =
    Game.assaultUnderWay
        { level = oneTower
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


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


sapperAt : Float -> UnitSetup
sapperAt =
    at Sapper


sapper : Unit.Stats
sapper =
    Unit.stats Sapper


{-| The sapper's damage per hit to a tower.
-}
sapperDamage : Int
sapperDamage =
    Unit.towerDamage (Unit.stats Sapper)


archer : Tower.Stats
archer =
    Tower.stats Archer


{-| The tile of the tower a unit is sapping, if it is sapping one.
-}
sappingTile : Game -> UnitAction -> Maybe Tile
sappingTile game action =
    case action of
        Sapping sap ->
            Game.towers game |> List.filter (\tower -> tower.id == sap.tower) |> List.head |> Maybe.map .tile

        _ ->
            Nothing


conditionAt : Tile -> Game -> Maybe TowerCondition
conditionAt tile game =
    Game.towers game |> List.filter (\tower -> tower.tile == tile) |> List.head |> Maybe.map .condition


towerHp : Game -> Maybe Int
towerHp =
    towerHpAt towerTile


towerHpAt : Tile -> Game -> Maybe Int
towerHpAt tile game =
    case conditionAt tile game of
        Just (Standing standing) ->
            Just (Hp.left standing.hp)

        _ ->
            Nothing

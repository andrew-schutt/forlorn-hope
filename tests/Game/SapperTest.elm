module Game.SapperTest exposing (suite)

{-| The sapper stops beside the first standing tower next to its lane,
damages it until it falls, then walks on. Tower damage is a real rule of
the game, not the `Game.setTowerHp` fixture: a destroyed tower stays
destroyed (fuzzed in `GameTest`).
-}

import Expect
import Game exposing (Game, TowerCondition(..), UnitAction(..), UnitSetup)
import Game.Board exposing (Tile)
import Game.Level as Level exposing (Lane, Level)
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the sapper"
        [ stopsBesideTowers
        , sapping
        , Test.test "only sappers damage towers: every other kind has no tower damage" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> kind /= Sapper && (Unit.stats kind).towerDamage /= 0)
                    |> Expect.equal []
        , Test.test "the sapper's tower damage is at least 1, or it would stand at a tower forever" <|
            \_ ->
                (Unit.stats Sapper).towerDamage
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
                Level.sapStop north ( 3, 6 )
                    |> Expect.equal (Just (Length.meters 3))
        , Test.test "at the first such tile in walking order, if the tower touches several" <|
            \_ ->
                -- (9, 6) touches (8, 6), 9 m along, and (9, 5), 11 m along.
                Level.sapStop north ( 9, 6 )
                    |> Expect.equal (Just (Length.meters 9))
        , Test.test "not for a tower that only touches the lane at a corner" <|
            \_ ->
                -- (9, 8) touches (8, 7) only diagonally.
                Level.sapStop north ( 9, 8 )
                    |> Expect.equal Nothing
        , Test.test "not for a tower two tiles from the lane" <|
            \_ ->
                Level.sapStop north ( 3, 2 )
                    |> Expect.equal Nothing
        , Test.test "not beside the spawn tile, where a stopped sapper would block the lane" <|
            \_ ->
                -- (0, 6) touches only the spawn tile (0, 7).
                Level.sapStop north ( 0, 6 )
                    |> Expect.equal Nothing
        ]


sapping : Test
sapping =
    Test.describe "sapping"
        [ Test.test "a sapper walking past a standing tower beside its lane stops level with it and saps it" <|
            \_ ->
                duel [ sapperAt 2.9 ]
                    |> Game.steps 10
                    |> Game.units
                    |> List.map (\unit -> ( Length.inMeters unit.progress, unit.action |> sappingTile ))
                    |> Expect.equal [ ( 3, Just towerTile ) ]
        , Test.test "it hits on arriving, then again each time its cooldown runs out, for its tower damage" <|
            \_ ->
                let
                    arrived : Game
                    arrived =
                        duel [ sapperAt 3 ] |> Game.steps 1
                in
                ( towerHp arrived, towerHp (Game.steps sapper.attackCooldownTicks arrived) )
                    |> Expect.equal
                        ( Just (archer.maxHp - sapper.towerDamage)
                        , Just (archer.maxHp - 2 * sapper.towerDamage)
                        )
        , Test.test "the tower is destroyed when its HP runs out, and the sapper walks on" <|
            \_ ->
                duel [ sapperAt 3 ]
                    |> Game.setTowerHp towerTile sapper.towerDamage
                    |> Game.steps 2
                    |> Expect.all
                        [ conditionAt towerTile >> Expect.equal (Just Destroyed)
                        , Game.units
                            >> List.map (\unit -> ( unit.action, unit.progress |> Quantity.greaterThan (Length.meters 3) ))
                            >> Expect.equal [ ( Walking, True ) ]
                        ]
        , Test.test "a destroyed tower is not sapped: the sapper walks past it" <|
            \_ ->
                duel [ sapperAt 2.9 ]
                    |> Game.setTowerHp towerTile 0
                    |> Game.steps 10
                    |> Game.units
                    |> List.map (\unit -> ( unit.action, unit.progress |> Quantity.greaterThan (Length.meters 3) ))
                    |> Expect.equal [ ( Walking, True ) ]
        , Test.test "other units walk past towers without stopping" <|
            \_ ->
                -- 30 ticks: even the catapult (0.6 m/s) gets past 3 m.
                duel (List.map (\kind -> at kind 2.9) (List.filter (\kind -> kind /= Sapper) Unit.all))
                    |> Game.steps 30
                    |> Game.units
                    |> List.map (\unit -> ( unit.action, unit.progress |> Quantity.greaterThan (Length.meters 3) ))
                    |> List.filter (\result -> result /= ( Walking, True ))
                    |> Expect.equal []
        , Test.test "two sappers at one tower both hit it" <|
            \_ ->
                duel [ sapperAt 3, sapperAt 3 ]
                    |> Game.steps 1
                    |> towerHp
                    |> Expect.equal (Just (archer.maxHp - 2 * sapper.towerDamage))
        , Test.test "sappers left alone destroy the tower and then reach the keep" <|
            \_ ->
                -- Enough sappers to outlast the one tower's fire.
                duel (List.repeat 4 (sapperAt 2))
                    |> Game.steps 1200
                    |> Expect.all
                        [ conditionAt towerTile >> Expect.equal (Just Destroyed)
                        , Game.keepHp >> Expect.lessThan 100
                        ]
        ]



-- HELPERS


towerTile : Tile
towerTile =
    ( 3, 6 )


{-| Two Roads with only the tower at (3, 6), beside the North lane's first
leg, offering every unit.
-}
oneTower : Level
oneTower =
    Level.keepTowers (\site -> site.tile == towerTile) Level.level
        |> Level.definition
        |> (\definition -> Level.fromDefinition { definition | units = Unit.all })
        |> Result.withDefault Level.level


duel : List UnitSetup -> Game
duel fieldUnits =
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
    Level.lanes Level.level |> List.head |> Maybe.withDefault { name = "", start = ( 0, 0 ), legs = [] }


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


sapperAt : Float -> UnitSetup
sapperAt =
    at Sapper


sapper : Unit.Stats
sapper =
    Unit.stats Sapper


archer : Tower.Stats
archer =
    Tower.stats Archer


sappingTile : UnitAction -> Maybe Tile
sappingTile action =
    case action of
        Sapping sap ->
            Just sap.tower

        _ ->
            Nothing


conditionAt : Tile -> Game -> Maybe TowerCondition
conditionAt tile game =
    Game.towers game |> List.filter (\tower -> tower.tile == tile) |> List.head |> Maybe.map .condition


towerHp : Game -> Maybe Int
towerHp game =
    case conditionAt towerTile game of
        Just (Standing standing) ->
            Just standing.hp

        _ ->
            Nothing

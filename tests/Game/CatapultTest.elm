module Game.CatapultTest exposing (suite)

{-| The catapult fires at the nearest standing tower or gate within its
range while it walks. It outranges the archer tower, so it can hit a tower
that can't hit back yet.
-}

import Expect exposing (Expectation)
import Game exposing (Game, UnitSetup)
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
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
    Test.describe "the catapult"
        [ Test.test "the test levels are accepted, offer every unit and have their gate and towers" <|
            \_ ->
                [ towerLevel, gateLevel [], gateLevel [ { column = 3, row = 5 } ], gateLevelWithHp 7 [] ]
                    |> List.map (Fixtures.accept >> Result.map (\level -> ( Level.units level, List.map .tile (Level.towers level), List.map .hp (Level.gates level) )))
                    |> Expect.equal
                        [ Ok ( Unit.all, [ { column = 3, row = 6 } ], [] )
                        , Ok ( Unit.all, [], [ gateStartHp ] )
                        , Ok ( Unit.all, [ { column = 3, row = 5 } ], [ gateStartHp ] )
                        , Ok ( Unit.all, [], [ 7 ] )
                        ]
        , Test.test "only the catapult has a ranged attack" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> kind /= Catapult && Unit.ranged (Unit.stats kind) /= Nothing)
                    |> Expect.equal []
        , Test.test "it outranges the archer tower" <|
            \_ ->
                Maybe.map .range (Unit.ranged (Unit.stats Catapult))
                    |> Maybe.map (Quantity.greaterThan (Tower.stats Archer).range)
                    |> Expect.equal (Just True)
        , Test.test "it hits a tower in its range but out of the archer's, and takes no damage back" <|
            \_ ->
                -- Progress 0.2 m on the North lane is (0.7, 7.5); the tower
                -- at (3, 6) has its center at (3.5, 6.5), about 3.0 m away.
                onTowerLevel [ catapultAt north 0.2 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Expect.all
                                [ towerHp { column = 3, row = 6 } >> Expect.equal (Just (archer.maxHp - catapult.damage))
                                , Game.units >> List.map (.hp >> Hp.left) >> Expect.equal [ (Unit.stats Catapult).maxHp ]
                                ]
        , Test.test "it doesn't fire at a tower out of its range" <|
            \_ ->
                -- The South lane runs along row 1, more than 5 m from (3, 6).
                onTowerLevel [ catapultAt south 1 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Expect.all
                                [ towerHp { column = 3, row = 6 } >> Expect.equal (Just archer.maxHp)
                                , Game.units >> List.map .kind >> Expect.equal [ Catapult ] >> Expect.onFail "the catapult isn't on the field"
                                ]
        , Test.test "it keeps walking while it fires" <|
            \_ ->
                onTowerLevel [ catapultAt north 0.2 ] <|
                    \game ->
                        game
                            |> Game.steps 30
                            |> Game.units
                            |> List.map (\unit -> unit.progress |> Quantity.greaterThan (Length.meters 0.4))
                            |> Expect.equal [ True ]
        , Test.test "it fires again once it has reloaded, not before" <|
            \_ ->
                onTowerLevel [ catapultAt north 0.2 ] <|
                    \game ->
                        game
                            |> Expect.all
                                [ Game.steps (Ticks.toInt catapult.cooldownTicks) >> towerHp { column = 3, row = 6 } >> Expect.equal (Just (archer.maxHp - catapult.damage))
                                , Game.steps (Ticks.toInt catapult.cooldownTicks + 1) >> towerHp { column = 3, row = 6 } >> Expect.equal (Just (archer.maxHp - 2 * catapult.damage))
                                ]
        , Test.test "each shot shows a bolt from the catapult to its target" <|
            \_ ->
                onTowerLevel [ catapultAt north 0.2 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Game.shots
                            |> List.length
                            |> Expect.equal 1
        , Test.test "it brings a tower down, and a destroyed tower is not fired at" <|
            \_ ->
                onTowerLevel [ catapultAt north 0.2 ] <|
                    \game ->
                        game
                            |> Game.setTowerHp { column = 3, row = 6 } catapult.damage
                            |> Game.steps 1
                            |> Expect.all
                                [ conditionAt { column = 3, row = 6 } >> Expect.equal (Just Destroyed)
                                , Game.steps (Ticks.toInt catapult.cooldownTicks + 1) >> Game.shots >> List.length >> Expect.equal 0
                                ]
        , Test.test "it hits a gate in range" <|
            \_ ->
                -- Progress 2 m is (2.5, 7.5); the gate at (5, 7) is 3 m away.
                onGateLevel [ catapultAt north 2 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> gateHp
                            |> Expect.equal (Just (gateStartHp - catapult.damage))
        , Test.test "it shoots the nearer of a tower and a gate" <|
            \_ ->
                -- From (2.5, 7.5): the tower at (3, 5) is about 2.2 m away,
                -- the gate at (5, 7) 3 m.
                onGateLevelWithTower { column = 3, row = 5 } [ catapultAt north 2 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Expect.all
                                [ gateHp >> Expect.equal (Just gateStartHp)
                                , towerHp { column = 3, row = 5 } >> Expect.equal (Just (archer.maxHp - catapult.damage))
                                ]
        , Test.test "a gate its shots bring down falls, and units walk on" <|
            \_ ->
                -- A footman stopped at the gate (4.5 m along) and a catapult
                -- whose first shot finishes the gate.
                battle (gateLevelWithHp catapult.damage []) [ catapultAt north 2, { kind = Footman, lane = north, progress = Length.meters 4.5, hp = 30 } ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Expect.all
                                [ Game.gates >> Expect.equal []
                                , Game.steps 5 >> Game.units >> List.map (\unit -> unit.progress |> Quantity.greaterThan (Length.meters 4.5)) >> Expect.equal [ False, True ]
                                ]
        ]



-- HELPERS


archer : Tower.Stats
archer =
    Tower.stats Archer


{-| The catapult's ranged attack.
-}
catapult : { range : Length.Length, damage : Int, cooldownTicks : Ticks.Ticks }
catapult =
    Unit.ranged (Unit.stats Catapult)
        |> Maybe.withDefault { range = Length.meters 0, damage = 0, cooldownTicks = Ticks.fromInt 0 }


setup : Game.Setup
setup =
    { level = Levels.twoRoads
    , seed = Random.initialSeed 42
    , budget = 0
    , keepHp = 100
    , units = []
    , waiting = []
    , shots = []
    }


offeringEveryUnit : Level.Definition -> Level.Definition
offeringEveryUnit definition =
    { definition | units = Unit.all }


{-| Runs the test on an assault on the level this definition makes, with
these units on the field.
-}
battle : Level.Definition -> List UnitSetup -> (Game -> Expectation) -> Expectation
battle definition units test =
    Fixtures.build definition (\level -> test (Game.assaultUnderWay { setup | level = level, units = units }))


{-| Two Roads with only the tower at (3, 6), next to the North lane.
-}
onTowerLevel : List UnitSetup -> (Game -> Expectation) -> Expectation
onTowerLevel =
    battle towerLevel


towerLevel : Level.Definition
towerLevel =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads
        |> Level.definition
        |> offeringEveryUnit


gateStartHp : Int
gateStartHp =
    200


{-| Two Roads with a gate on the North lane at (5, 7) and the given towers.
-}
gateLevel : List Tile -> Level.Definition
gateLevel =
    gateLevelWithHp gateStartHp


gateLevelWithHp : Int -> List Tile -> Level.Definition
gateLevelWithHp hp towerTiles =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | towers = List.map (\tile -> { tile = tile, kind = Archer, rank = Tower.RankOne }) towerTiles
                    , gates = [ { tile = { column = 5, row = 7 }, hp = hp } ]
                }
           )
        |> offeringEveryUnit


onGateLevel : List UnitSetup -> (Game -> Expectation) -> Expectation
onGateLevel =
    battle (gateLevel [])


onGateLevelWithTower : Tile -> List UnitSetup -> (Game -> Expectation) -> Expectation
onGateLevelWithTower tile =
    battle (gateLevel [ tile ])


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


catapultAt : Lane -> Float -> UnitSetup
catapultAt lane meters =
    { kind = Catapult, lane = lane, progress = Length.meters meters, hp = (Unit.stats Catapult).maxHp }


conditionAt : Tile -> Game -> Maybe TowerCondition
conditionAt tile game =
    Game.towers game |> List.filter (\tower -> tower.tile == tile) |> List.head |> Maybe.map .condition


towerHp : Tile -> Game -> Maybe Int
towerHp tile game =
    case conditionAt tile game of
        Just (Standing standing) ->
            Just (Hp.left standing.hp)

        _ ->
            Nothing


gateHp : Game -> Maybe Int
gateHp =
    Game.gates >> List.head >> Maybe.map (.hp >> Hp.left)

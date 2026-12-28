module Game.FixtureTest exposing (suite)

{-| `Game.assaultUnderWay` is how tests start from an exact battlefield. It
must not be a back door to states the real game can't reach, so it corrects
anything out of range, and these tests hold it to that.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Progress(..), Status(..))
import Game.Battle as Battle
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.assaultUnderWay"
        [ Test.test "starts an assault with the given units on the field, numbered from 1 in the order given" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units =
                            [ { kind = Ram, lane = north, progress = Length.meters 2, hp = 50 }
                            , { kind = Footman, lane = south, progress = Length.meters 1, hp = 20 }
                            ]
                    }
                    |> Expect.all
                        [ Game.status >> Expect.equal (Assault Running)
                        , Game.units
                            >> List.map (\unit -> ( unit.id, ( unit.kind, Lane.name unit.lane ), ( Length.inMeters unit.progress, Hp.left unit.hp ) ))
                            >> Expect.equal
                                [ ( 1, ( Ram, "North" ), ( 2, 50 ) )
                                , ( 2, ( Footman, "South" ), ( 1, 20 ) )
                                ]
                        ]
        , Test.test "uses the given budget, keep HP and waiting orders" <|
            \_ ->
                Game.assaultUnderWay { setup | budget = 15, keepHp = 7, waiting = [ { kind = Ram, lane = south } ] }
                    |> Expect.all
                        [ Game.budget >> Expect.equal 15
                        , Game.keepHp >> Expect.equal 7
                        , Game.waiting >> Expect.equal [ { kind = Ram, lane = south } ]
                        ]
        , Test.test "every tower in the level is on the field and ready to fire" <|
            \_ ->
                Game.assaultUnderWay setup
                    |> Game.towers
                    |> List.map (\tower -> { tile = tower.tile, kind = tower.kind, condition = tower.condition })
                    |> Expect.equal (List.map (\site -> { tile = site.tile, kind = site.kind, condition = Battle.Standing { hp = Hp.full (Tower.stats site.kind).maxHp, cooldown = Ticks.zero } }) (Level.towers Levels.twoRoads))
        , Test.test "unit HP is kept between 1 and the unit's maximum" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units =
                            [ { kind = Footman, lane = north, progress = Length.meters 1, hp = 0 }
                            , { kind = Footman, lane = north, progress = Length.meters 1, hp = 9999 }
                            ]
                    }
                    |> Game.units
                    |> List.map (.hp >> Hp.left)
                    |> Expect.equal [ 1, (Unit.stats Footman).maxHp ]
        , Test.test "progress is kept on the lane" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units =
                            [ { kind = Footman, lane = north, progress = Length.meters -3, hp = 10 }
                            , { kind = Footman, lane = north, progress = Length.meters 9999, hp = 10 }
                            ]
                    }
                    |> Game.units
                    |> List.map (.progress >> Length.inMeters)
                    |> Expect.equal [ 0, Length.inMeters (Lane.length north) ]
        , Test.test "keep HP is kept between 1 and the level's keep HP, so the assault isn't already won" <|
            \_ ->
                ( Game.assaultUnderWay { setup | keepHp = 0 } |> Game.keepHp
                , Game.assaultUnderWay { setup | keepHp = 9999 } |> Game.keepHp
                )
                    |> Expect.equal ( 1, Level.keepHp Levels.twoRoads )
        , Test.test "a negative budget becomes zero" <|
            \_ ->
                Game.assaultUnderWay { setup | budget = -5 }
                    |> Game.budget
                    |> Expect.equal 0
        , Test.test "units and orders on lanes that aren't in the level are dropped" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units = [ { kind = Footman, lane = nowhere, progress = Length.meters 1, hp = 10 } ]
                        , waiting = [ { kind = Footman, lane = nowhere } ]
                    }
                    |> Expect.all
                        [ Game.units >> Expect.equal []
                        , Game.waiting >> Expect.equal []
                        ]
        , Test.test "only the newest bolts up to the cap are kept" <|
            \_ ->
                let
                    -- Bolt i starts i decimeters along the North lane, so
                    -- each one can be told apart by where it starts.
                    start : Int -> Point2d Meters WorldCoordinates
                    start i =
                        Lane.pointAt north (Length.meters (toFloat i / 10))

                    bolt : Int -> Battle.Shot
                    bolt i =
                        { from = start i, to = start i, ticksLeft = Ticks.fromInt 3, look = Battle.Arrow }
                in
                Game.assaultUnderWay { setup | shots = List.map bolt (List.range 1 (Battle.maxShots + 5)) }
                    |> Game.shots
                    |> List.map .from
                    |> Expect.equal (List.map start (List.range 6 (Battle.maxShots + 5)))
        , Test.test "a bolt's remaining life is kept between 1 tick and a new bolt's lifetime" <|
            \_ ->
                let
                    bolt : Int -> Battle.Shot
                    bolt ticksLeft =
                        { from = Lane.pointAt north (Length.meters 0), to = Lane.pointAt north (Length.meters 0), ticksLeft = Ticks.fromInt ticksLeft, look = Battle.Arrow }
                in
                Game.assaultUnderWay { setup | shots = List.map bolt [ -4, 0, 3, 9999 ] }
                    |> Game.shots
                    |> List.map (.ticksLeft >> Ticks.toInt)
                    |> Expect.equal [ 1, 1, 3, Ticks.toInt (Battle.shotLifetime Battle.Arrow) ]
        , Test.test "the budget is at most the level's starting budget (budgets only go down)" <|
            \_ ->
                Game.assaultUnderWay { setup | budget = Level.budget Levels.twoRoads + 1 }
                    |> Game.budget
                    |> Expect.equal (Level.budget Levels.twoRoads)
        , Test.test "at most maxUnitsOnField units are put on the field; the first ones given are kept" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units =
                            List.range 1 (Battle.maxUnitsOnField + 50)
                                |> List.map (\i -> { kind = Footman, lane = north, progress = Length.meters 1, hp = i })
                    }
                    |> Game.units
                    |> List.map (.hp >> Hp.left)
                    |> Expect.equal (List.range 1 Battle.maxUnitsOnField |> List.map (min (Unit.stats Footman).maxHp))
        , Test.fuzz setupFuzzer "whatever it is given, the result obeys the game's invariants" <|
            \given ->
                Game.assaultUnderWay given
                    |> Expect.all
                        [ Game.budget >> Expect.all [ Expect.atLeast 0, Expect.atMost (Level.budget given.level) ]
                        , Game.shots
                            >> List.all (\shot -> Ticks.toInt shot.ticksLeft >= 1 && Ticks.toInt shot.ticksLeft <= Ticks.toInt (Battle.shotLifetime shot.look))
                            >> Expect.equal True
                            >> Expect.onFail "a bolt's remaining life is out of range"
                        , Game.keepHp >> Expect.all [ Expect.atLeast 1, Expect.atMost (Level.keepHp given.level) ]
                        , Game.shots >> List.length >> Expect.atMost Battle.maxShots
                        , Game.units
                            >> List.all (\unit -> Hp.left unit.hp >= 1 && Hp.left unit.hp <= (Unit.stats unit.kind).maxHp)
                            >> Expect.equal True
                            >> Expect.onFail "a unit's HP is out of range"
                        , Game.units
                            >> List.all
                                (\unit ->
                                    Length.inMeters unit.progress >= 0 && Length.inMeters unit.progress <= Length.inMeters (Lane.length unit.lane)
                                )
                            >> Expect.equal True
                            >> Expect.onFail "a unit is off its lane"
                        ]
        ]



-- HELPERS


setup : Game.Setup
setup =
    { level = Levels.twoRoads
    , seed = Random.initialSeed 5
    , budget = 100
    , keepHp = Level.keepHp Levels.twoRoads
    , units = []
    , waiting = []
    , shots = []
    }


setupFuzzer : Fuzzer Game.Setup
setupFuzzer =
    Fuzz.map5
        (\budget keepHp units waiting shotLives ->
            { setup
                | budget = budget
                , keepHp = keepHp
                , units = units
                , waiting = waiting
                , shots =
                    List.map
                        (\ticksLeft -> { from = Lane.pointAt north (Length.meters 0), to = Lane.pointAt north (Length.meters 0), ticksLeft = Ticks.fromInt ticksLeft, look = Battle.Arrow })
                        shotLives
            }
        )
        Fuzz.int
        Fuzz.int
        (Fuzz.listOfLengthBetween 0 10 unitSetupFuzzer)
        (Fuzz.listOfLengthBetween 0 5 (Fuzz.map2 Battle.Order (Fuzz.oneOfValues Unit.all) laneFuzzer))
        (Fuzz.listOfLengthBetween 0 (Battle.maxShots * 2) Fuzz.int)


unitSetupFuzzer : Fuzzer Game.UnitSetup
unitSetupFuzzer =
    Fuzz.map4 Game.UnitSetup
        (Fuzz.oneOfValues Unit.all)
        laneFuzzer
        (Fuzz.map Length.meters Fuzz.niceFloat)
        Fuzz.int


laneFuzzer : Fuzzer Lane
laneFuzzer =
    Fuzz.oneOfValues (nowhere :: Level.lanes Levels.twoRoads)


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


nowhere : Lane
nowhere =
    Lane.fromDefinition { name = "Nowhere", start = { column = 0, row = 0 }, legs = [ ( Lane.East, 3 ) ] }


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault nowhere

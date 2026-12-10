module Game.FixtureTest exposing (suite)

{-| `Game.assaultUnderWay` is how tests start from an exact battlefield. It
must not be a back door to states the real game can't reach, so it corrects
anything out of range, and these tests hold it to that.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Status(..))
import Game.Level as Level exposing (Lane)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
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
                        [ Game.status >> Expect.equal Assault
                        , Game.units
                            >> List.map (\unit -> ( unit.id, ( unit.kind, unit.lane.name ), ( Length.inMeters unit.progress, unit.hp ) ))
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
                    |> Expect.equal (List.map (\site -> { tile = site.tile, kind = site.kind, cooldown = 0 }) (Level.towers Level.level))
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
                    |> List.map .hp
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
                    |> Expect.equal [ 0, Length.inMeters (Level.laneLength north) ]
        , Test.test "keep HP is kept between 1 and the level's keep HP, so the assault isn't already won" <|
            \_ ->
                ( Game.assaultUnderWay { setup | keepHp = 0 } |> Game.keepHp
                , Game.assaultUnderWay { setup | keepHp = 9999 } |> Game.keepHp
                )
                    |> Expect.equal ( 1, Level.keepHp Level.level )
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
                    bolt : Int -> Game.Shot
                    bolt ticksLeft =
                        { from = Level.pointOnLane north (Length.meters 0), to = Level.pointOnLane north (Length.meters 0), ticksLeft = ticksLeft }
                in
                Game.assaultUnderWay { setup | shots = List.map bolt (List.range 1 (Game.maxShots + 5)) }
                    |> Game.shots
                    |> List.map .ticksLeft
                    |> Expect.equal (List.range 6 (Game.maxShots + 5))
        , Test.test "at most maxUnitsOnField units are put on the field; the first ones given are kept" <|
            \_ ->
                Game.assaultUnderWay
                    { setup
                        | units =
                            List.range 1 (Game.maxUnitsOnField + 50)
                                |> List.map (\i -> { kind = Footman, lane = north, progress = Length.meters 1, hp = i })
                    }
                    |> Game.units
                    |> List.map .hp
                    |> Expect.equal (List.range 1 Game.maxUnitsOnField |> List.map (min (Unit.stats Footman).maxHp))
        , Test.fuzz setupFuzzer "whatever it is given, the result obeys the game's invariants" <|
            \given ->
                Game.assaultUnderWay given
                    |> Expect.all
                        [ Game.budget >> Expect.atLeast 0
                        , Game.keepHp >> Expect.all [ Expect.atLeast 1, Expect.atMost (Level.keepHp given.level) ]
                        , Game.shots >> List.length >> Expect.atMost Game.maxShots
                        , Game.units
                            >> List.all (\unit -> unit.hp >= 1 && unit.hp <= (Unit.stats unit.kind).maxHp)
                            >> Expect.equal True
                            >> Expect.onFail "a unit's HP is out of range"
                        , Game.units
                            >> List.all
                                (\unit ->
                                    Length.inMeters unit.progress >= 0 && Length.inMeters unit.progress <= Length.inMeters (Level.laneLength unit.lane)
                                )
                            >> Expect.equal True
                            >> Expect.onFail "a unit is off its lane"
                        ]
        ]



-- HELPERS


setup : Game.Setup
setup =
    { level = Level.level
    , seed = Random.initialSeed 5
    , budget = 100
    , keepHp = Level.keepHp Level.level
    , units = []
    , waiting = []
    , shots = []
    }


setupFuzzer : Fuzzer Game.Setup
setupFuzzer =
    Fuzz.map5
        (\budget keepHp units waiting shotCount ->
            { setup
                | budget = budget
                , keepHp = keepHp
                , units = units
                , waiting = waiting
                , shots =
                    List.repeat shotCount
                        { from = Level.pointOnLane north (Length.meters 0), to = Level.pointOnLane north (Length.meters 0), ticksLeft = 3 }
            }
        )
        Fuzz.int
        Fuzz.int
        (Fuzz.listOfLengthBetween 0 10 unitSetupFuzzer)
        (Fuzz.listOfLengthBetween 0 5 (Fuzz.map2 Game.Order (Fuzz.oneOfValues Unit.all) laneFuzzer))
        (Fuzz.intRange 0 (Game.maxShots * 2))


unitSetupFuzzer : Fuzzer Game.UnitSetup
unitSetupFuzzer =
    Fuzz.map4 Game.UnitSetup
        (Fuzz.oneOfValues Unit.all)
        laneFuzzer
        (Fuzz.map Length.meters Fuzz.niceFloat)
        Fuzz.int


laneFuzzer : Fuzzer Lane
laneFuzzer =
    Fuzz.oneOfValues (nowhere :: Level.lanes Level.level)


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


nowhere : Lane
nowhere =
    { name = "Nowhere", start = ( 0, 0 ), legs = [ ( Level.East, 3 ) ] }


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Level.level
        |> List.filter (\lane -> lane.name == name)
        |> List.head
        |> Maybe.withDefault nowhere

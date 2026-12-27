module Game.GateTest exposing (suite)

{-| Gates: units stop at a gate and attack it; nobody passes until it falls.
-}

import Expect exposing (Expectation)
import Fuzz exposing (Fuzzer)
import Game exposing (Game, UnitSetup)
import Game.Battle exposing (Unit, UnitAction(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "gates"
        [ Test.test "the test level is accepted and really has its gate" <|
            \_ ->
                Fixtures.accept (gated 300)
                    |> Result.map Level.gates
                    |> Expect.equal (Ok [ { tile = gateTile, hp = 300 } ])
        , Test.test "a unit stops at the near edge of a gate's tile: half a tile before its center" <|
            \_ ->
                ( Lane.gateStop north gateTile, Lane.gateStop north { column = 5, row = 5 } )
                    |> Expect.equal ( Just (Length.meters 3.5), Nothing )
        , Test.test "a walking unit stops at the gate and goes no further while it stands" <|
            \_ ->
                battle 300 [ footmanAt 0 ] <|
                    \game ->
                        game
                            |> Game.steps 600
                            |> Game.units
                            |> List.map (\unit -> ( Length.inMeters unit.progress, isAttacking unit ))
                            |> Expect.equal [ ( 3.5, True ) ]
        , Test.test "each hit takes the unit kind's gate damage off the gate" <|
            \_ ->
                -- Two hits: the first on arriving, the second one cooldown later.
                battle 300 [ footmanAt 3.5 ] <|
                    \game ->
                        game
                            |> Game.steps (1 + Ticks.toInt (Unit.stats Footman).attackCooldownTicks)
                            |> gateHp
                            |> Expect.equal (Just (300 - 2 * (Unit.stats Footman).gateDamage))
        , Test.test "a ram breaks gates much faster than a footman: at least 5 times the damage per second" <|
            \_ ->
                let
                    perSecond : UnitKind -> Float
                    perSecond kind =
                        toFloat (Unit.stats kind).gateDamage * 60 / toFloat (Ticks.toInt (Unit.stats kind).attackCooldownTicks)
                in
                perSecond Ram
                    |> Expect.atLeast (5 * perSecond Footman)
        , Test.test "every unit kind damages gates, so no gate holds a unit forever" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> (Unit.stats kind).gateDamage < 1 || Ticks.toInt (Unit.stats kind).attackCooldownTicks < 1)
                    |> Expect.equal []
        , Test.test "when the gate falls it is gone, and the units walk on" <|
            \_ ->
                battle (Unit.stats Ram).gateDamage [ ramAt 3.5 ] <|
                    \game ->
                        game
                            |> Game.steps 60
                            |> Expect.all
                                [ Game.gates >> Expect.equal []
                                , Game.units >> List.map (\unit -> ( isAttacking unit, unit.progress |> Quantity.greaterThan (Length.meters 3.5) )) >> Expect.equal [ ( False, True ) ]
                                ]
        , Test.test "a gate's HP stops at zero, never below, and the gate is removed" <|
            \_ ->
                battle 1 [ ramAt 3.5, ramAt 3.5, footmanAt 3.5 ] <|
                    \game ->
                        game
                            |> Game.steps 1
                            |> Game.gates
                            |> Expect.equal []
        , Test.test "with two gates on one lane, units stop at the nearer one first, then at the next" <|
            \_ ->
                Fixtures.build { towerless | gates = [ { tile = { column = 7, row = 7 }, hp = 1000 }, { tile = gateTile, hp = 60 } ] } <|
                    \twoGates ->
                        let
                            start : Game
                            start =
                                Game.assaultUnderWay
                                    { level = twoGates
                                    , seed = Random.initialSeed 3
                                    , budget = 0
                                    , keepHp = 120
                                    , units = [ ramAt 0 ]
                                    , waiting = []
                                    , shots = []
                                    }

                            stoppedAt : Game -> List ( Float, Bool )
                            stoppedAt game =
                                List.map (\unit -> ( Length.inMeters unit.progress, isAttacking unit )) (Game.units game)
                        in
                        ( Level.gates twoGates |> List.length
                        , stoppedAt (Game.steps 300 start)
                        , stoppedAt (Game.steps 900 start)
                        )
                            -- (4, 7) is 4 tiles along the lane, (7, 7) is 7. The ram
                            -- (0.8 m/s) reaches 3.5 m at tick 263 and hits at once; the
                            -- 60 HP gate falls to the second hit at tick 323. It then
                            -- walks to 6.5 m and stops at the 1000 HP gate.
                            |> Expect.equal ( 2, [ ( 3.5, True ) ], [ ( 6.5, True ) ] )
        , Test.test "while planning, the level's gates stand at full HP" <|
            \_ ->
                Fixtures.build (gated 300) <|
                    \level ->
                        Game.init level (Random.initialSeed 1)
                            |> Game.gates
                            |> List.map (\gate -> { tile = gate.tile, hp = Hp.left gate.hp, maxHp = Hp.most gate.hp })
                            |> Expect.equal [ { tile = gateTile, hp = 300, maxHp = 300 } ]
        , Test.test "the test fixture won't place a unit past a standing gate: it stands at the gate instead" <|
            \_ ->
                battle 300 [ footmanAt 9 ] <|
                    \game ->
                        game
                            |> Game.units
                            |> List.map (.progress >> Length.inMeters)
                            |> Expect.equal [ 3.5 ]
        , Test.test "a gate on one lane doesn't stop units on another" <|
            \_ ->
                battle 300 [ { kind = Footman, lane = south, progress = Length.meters 0, hp = 30 } ] <|
                    \game ->
                        game
                            |> Game.steps 300
                            |> Game.units
                            |> List.map (.progress >> Quantity.greaterThan (Length.meters 3.5))
                            |> Expect.equal [ True ]
        , Test.test "the fuzz level is accepted, offers every unit, keeps its towers and has its gate" <|
            \_ ->
                Fixtures.accept (fuzzLevel 150)
                    |> Result.map (\level -> ( Level.units level, List.length (Level.towers level), List.map .tile (Level.gates level) ))
                    |> Expect.equal (Ok ( Unit.all, List.length (Level.towers Levels.twoRoads), [ gateTile ] ))
        , Test.fuzz2 armyFuzzer (Fuzz.intRange 0 900) "on every tick, no unit is past a standing gate and every standing gate has HP left" <|
            \army ticks ->
                Fixtures.build (fuzzLevel 400) <|
                    \level ->
                        let
                            broken : Game -> Bool
                            broken game =
                                List.any (\unit -> List.any (\gate -> isPast gate.tile unit) (Game.gates game)) (Game.units game)
                                    || List.any (\gate -> Hp.left gate.hp < 1 || Hp.left gate.hp > Hp.most gate.hp) (Game.gates game)
                        in
                        List.range 1 ticks
                            |> List.foldl
                                (\_ ( game, bad ) ->
                                    let
                                        next : Game
                                        next =
                                            Game.steps 1 game
                                    in
                                    ( next, bad || broken next )
                                )
                                ( army
                                    |> List.foldl (\( kind, lane ) current -> Game.deploy kind lane current) (Game.init level (Random.initialSeed 7))
                                    |> Game.startAssault
                                , False
                                )
                            |> Tuple.second
                            |> Expect.equal False
        , rebuilt
        , Test.fuzz2 armyFuzzer (Fuzz.intRange 1 600) "on a gated level, no unit's progress ever goes down from one tick to the next" <|
            \army ticks ->
                Fixtures.build (fuzzLevel 150) <|
                    \level ->
                        let
                            start : Game
                            start =
                                army
                                    |> List.foldl (\( kind, lane ) current -> Game.deploy kind lane current) (Game.init level (Random.initialSeed 7))
                                    |> Game.startAssault

                            progressById : Game -> List ( Int, Float )
                            progressById game =
                                List.map (\unit -> ( unit.id, Length.inMeters unit.progress )) (Game.units game)

                            wentBack : Game -> Game -> Bool
                            wentBack before after =
                                List.any
                                    (\( id, now ) -> List.any (\( oldId, old ) -> oldId == id && now < old) (progressById before))
                                    (progressById after)
                        in
                        List.range 1 ticks
                            |> List.foldl
                                (\_ ( game, bad ) ->
                                    let
                                        next : Game
                                        next =
                                            Game.steps 1 game
                                    in
                                    ( next, bad || wentBack game next )
                                )
                                ( start, False )
                            |> Tuple.second
                            |> Expect.equal False
        ]


{-| Gates the defenders rebuild (`Level.RebuiltAfter`), here after 2 s.
-}
rebuilt : Test
rebuilt =
    let
        -- One ram at a gate with one hit left, and others behind it: the
        -- gate falls on the first tick.
        falling : List UnitSetup -> (Game -> Expectation) -> Expectation
        falling others test =
            Fixtures.build (gated (Unit.stats Ram).gateDamage |> (\definition -> { definition | gateRepair = Level.RebuiltAfter (Ticks.fromInt 120) })) <|
                \level ->
                    Game.assaultUnderWay
                        { level = level, seed = Random.initialSeed 3, budget = 100, keepHp = 120, units = ramAt 3.5 :: others, waiting = [], shots = [] }
                        |> Game.steps 1
                        |> test

        left : Game -> List Int
        left =
            Game.brokenGates >> List.map (.left >> Ticks.toInt)
    in
    Test.describe "a gate that is rebuilt 2 s after it falls"
        [ Test.test "it falls, counts down 120 ticks, then stands again at full HP" <|
            \_ ->
                falling [] <|
                    \game ->
                        ( ( gateHp game, left game ), ( gateHp (Game.steps 119 game), left (Game.steps 119 game) ), ( gateHp (Game.steps 120 game), left (Game.steps 120 game) ) )
                            |> Expect.equal ( ( Nothing, [ 120 ] ), ( Nothing, [ 1 ] ), ( Just (Unit.stats Ram).gateDamage, [] ) )
        , Test.test "a unit that comes too late stops at the rebuilt gate and attacks it; the ram that broke it is through" <|
            \_ ->
                -- The footman starts at 0 m and needs 2.2 s to reach the gate.
                falling [ footmanAt 0 ] <|
                    \game ->
                        Game.steps 140 game
                            |> Game.units
                            |> List.map (\unit -> ( unit.kind, isAttacking unit, isPast gateTile unit ))
                            |> Expect.equal [ ( Ram, False, True ), ( Footman, True, False ) ]
        , Test.test "it can't close on a unit in its gateway: it waits, due, and closes on the tick the way is clear" <|
            \_ ->
                -- The footman is let through 2 s later, at the gateway's start.
                falling [ footmanAt 0.6 ] <|
                    \game ->
                        let
                            due : Game
                            due =
                                Game.steps 120 game

                            untilClosed : Int -> Game -> Int
                            untilClosed ticks current =
                                if ticks > 200 || not (List.isEmpty (Game.gates current)) then
                                    ticks

                                else
                                    untilClosed (ticks + 1) (Game.steps 1 current)

                            closed : Game
                            closed =
                                Game.steps (untilClosed 0 due) due
                        in
                        ( ( left due, gateHp due )
                        , ( untilClosed 0 due > 0, List.length (Game.gates closed) )
                        , Game.units closed |> List.map (.progress >> Quantity.greaterThanOrEqualTo (Length.meters 4.5))
                        )
                            |> Expect.equal ( ( [ 0 ], Nothing ), ( True, 1 ), [ True, True ] )
        , Test.test "with the field empty and money left, the rebuilding goes on, and the assault stalls only once the gate stands" <|
            \_ ->
                Fixtures.build (gated (Unit.stats Ram).gateDamage |> (\definition -> { definition | gateRepair = Level.RebuiltAfter (Ticks.fromInt (60 * 60)) })) <|
                    \level ->
                        let
                            -- The ram breaks the gate, then strikes the keep.
                            empty : Game
                            empty =
                                Game.assaultUnderWay
                                    { level = level, seed = Random.initialSeed 3, budget = 100, keepHp = 120, units = [ ramAt 3.5 ], waiting = [], shots = [] }
                                    |> Game.steps 1800
                        in
                        ( ( Game.units empty |> List.length, Game.status empty, left empty )
                        , ( Game.status (Game.steps 1801 empty), Game.steps 1801 empty |> Game.gates |> List.length )
                        )
                            |> Expect.equal
                                ( ( 0, Game.Assault Game.Running, [ 1801 ] )
                                , ( Game.Assault Game.Stalled, 1 )
                                )
        , Test.test "on every other level a gate stays broken: nothing counts down" <|
            \_ ->
                battle (Unit.stats Ram).gateDamage [ ramAt 3.5 ] <|
                    \game ->
                        ( left (Game.steps 1 game), gateHp (Game.steps 1200 game) )
                            |> Expect.equal ( [], Nothing )
        ]



-- HELPERS


gateTile : Tile
gateTile =
    { column = 4, row = 7 }


{-| Today's level without towers, with one gate on the North lane at (4, 7),
the fifth tile from the spawn.
-}
gated : Int -> Level.Definition
gated hp =
    { towerless | gates = [ { tile = gateTile, hp = hp } ] }


towerless : Level.Definition
towerless =
    Level.definition (Level.keepTowers (always False) Levels.twoRoads)


{-| Runs the test on an assault on the gated level, the gate at this HP,
with these units on the field.
-}
battle : Int -> List UnitSetup -> (Game -> Expectation) -> Expectation
battle hp fieldUnits test =
    Fixtures.build (gated hp) <|
        \level ->
            Game.assaultUnderWay
                { level = level
                , seed = Random.initialSeed 3
                , budget = 0
                , keepHp = 120
                , units = fieldUnits
                , waiting = []
                , shots = []
                }
                |> test


gateHp : Game -> Maybe Int
gateHp =
    Game.gates >> List.head >> Maybe.map (.hp >> Hp.left)


isAttacking : Unit -> Bool
isAttacking unit =
    case unit.action of
        Attacking _ ->
            True

        Sapping _ ->
            False

        Walking ->
            False


{-| The unit is on the gate's lane and has walked beyond where it should
have stopped.
-}
isPast : Tile -> Unit -> Bool
isPast tile unit =
    case Lane.gateStop unit.lane tile of
        Just stop ->
            unit.progress |> Quantity.greaterThan stop

        Nothing ->
            False


{-| Up to 12 units of any kind, on either lane.
-}
armyFuzzer : Fuzzer (List ( UnitKind, Lane ))
armyFuzzer =
    Fuzz.listOfLengthBetween 0 12 (Fuzz.pair (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues [ north, south ]))


{-| The level the gate fuzz tests play: Two Roads with all its towers (so
sappers choose between the tower at (3, 6), before the gate, and the gate,
and catapults can shell both), the gate on the North lane, every unit
offered, and budget for any army the fuzzer makes.
-}
fuzzLevel : Int -> Level.Definition
fuzzLevel hp =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | units = Unit.all, budget = 1000, gates = [ { tile = gateTile, hp = hp } ] })


footmanAt : Float -> UnitSetup
footmanAt meters =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


ramAt : Float -> UnitSetup
ramAt meters =
    { kind = Ram, lane = north, progress = Length.meters meters, hp = (Unit.stats Ram).maxHp }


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
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })

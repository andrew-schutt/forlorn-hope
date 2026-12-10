module Game.GateTest exposing (suite)

{-| Gates: units stop at a gate and attack it; nobody passes until it falls.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Unit, UnitAction(..), UnitSetup)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "gates"
        [ Test.test "the test level really has its gate (guards the fallback below)" <|
            \_ ->
                Level.gates (gated 300)
                    |> Expect.equal [ { tile = gateTile, hp = 300 } ]
        , Test.test "a unit stops at the near edge of a gate's tile: half a tile before its center" <|
            \_ ->
                ( Level.gateStop north gateTile, Level.gateStop north ( 5, 5 ) )
                    |> Expect.equal ( Just (Length.meters 3.5), Nothing )
        , Test.test "a walking unit stops at the gate and goes no further while it stands" <|
            \_ ->
                battle 300 [ footmanAt 0 ]
                    |> Game.steps 600
                    |> Game.units
                    |> List.map (\unit -> ( Length.inMeters unit.progress, isAttacking unit ))
                    |> Expect.equal [ ( 3.5, True ) ]
        , Test.test "each hit takes the unit kind's gate damage off the gate" <|
            \_ ->
                -- Two hits: the first on arriving, the second one cooldown later.
                battle 300 [ footmanAt 3.5 ]
                    |> Game.steps (1 + (Unit.stats Footman).attackCooldownTicks)
                    |> gateHp
                    |> Expect.equal (Just (300 - 2 * (Unit.stats Footman).gateDamage))
        , Test.test "a ram breaks gates much faster than a footman: at least 5 times the damage per second" <|
            \_ ->
                let
                    perSecond : UnitKind -> Float
                    perSecond kind =
                        toFloat (Unit.stats kind).gateDamage * 60 / toFloat (Unit.stats kind).attackCooldownTicks
                in
                perSecond Ram
                    |> Expect.atLeast (5 * perSecond Footman)
        , Test.test "every unit kind damages gates, so no gate holds a unit forever" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> (Unit.stats kind).gateDamage < 1 || (Unit.stats kind).attackCooldownTicks < 1)
                    |> Expect.equal []
        , Test.test "when the gate falls it is gone, and the units walk on" <|
            \_ ->
                battle (Unit.stats Ram).gateDamage [ ramAt 3.5 ]
                    |> Game.steps 60
                    |> Expect.all
                        [ Game.gates >> Expect.equal []
                        , Game.units >> List.map (\unit -> ( isAttacking unit, unit.progress |> Quantity.greaterThan (Length.meters 3.5) )) >> Expect.equal [ ( False, True ) ]
                        ]
        , Test.test "a gate's HP stops at zero, never below, and the gate is removed" <|
            \_ ->
                battle 1 [ ramAt 3.5, ramAt 3.5, footmanAt 3.5 ]
                    |> Game.steps 1
                    |> Game.gates
                    |> Expect.equal []
        , Test.test "while planning, the level's gates stand at full HP" <|
            \_ ->
                Game.init (gated 300) (Random.initialSeed 1)
                    |> Game.gates
                    |> Expect.equal [ { tile = gateTile, hp = 300, maxHp = 300 } ]
        , Test.test "the test fixture won't place a unit past a standing gate: it stands at the gate instead" <|
            \_ ->
                battle 300 [ footmanAt 9 ]
                    |> Game.units
                    |> List.map (.progress >> Length.inMeters)
                    |> Expect.equal [ 3.5 ]
        , Test.test "a gate on one lane doesn't stop units on another" <|
            \_ ->
                battle 300 [ { kind = Footman, lane = south, progress = Length.meters 0, hp = 30 } ]
                    |> Game.steps 300
                    |> Game.units
                    |> List.map (.progress >> Quantity.greaterThan (Length.meters 3.5))
                    |> Expect.equal [ True ]
        , Test.fuzz2 armyFuzzer (Fuzz.intRange 0 900) "no unit is ever past a standing gate, and every standing gate has HP left" <|
            \army ticks ->
                let
                    game : Game
                    game =
                        army
                            |> List.foldl (\( kind, lane ) current -> Game.deploy kind lane current) (Game.init (gated 400) (Random.initialSeed 7))
                            |> Game.startAssault
                            |> Game.steps ticks
                in
                Expect.all
                    [ \_ ->
                        Game.units game
                            |> List.filter (\unit -> List.any (\gate -> isPast gate.tile unit) (Game.gates game))
                            |> List.map .id
                            |> Expect.equal []
                    , \_ ->
                        Game.gates game
                            |> List.filter (\gate -> gate.hp < 1 || gate.hp > gate.maxHp)
                            |> Expect.equal []
                    ]
                    ()
        , Test.fuzz2 armyFuzzer (Fuzz.intRange 1 600) "on a gated level, no unit's progress ever goes down from one tick to the next" <|
            \army ticks ->
                let
                    start : Game
                    start =
                        army
                            |> List.foldl (\( kind, lane ) current -> Game.deploy kind lane current) (Game.init (gated 150) (Random.initialSeed 7))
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



-- HELPERS


gateTile : ( Int, Int )
gateTile =
    ( 4, 7 )


{-| Today's level without towers, with one gate on the North lane at (4, 7),
the fifth tile from the spawn. Falls back to the plain level if rejected,
which the first test catches.
-}
gated : Int -> Level
gated hp =
    let
        base : Level.Definition
        base =
            Level.definition (Level.keepTowers (always False) Level.level)
    in
    Level.fromDefinition { base | gates = [ { tile = gateTile, hp = hp } ] }
        |> Result.withDefault Level.level


battle : Int -> List UnitSetup -> Game
battle hp fieldUnits =
    Game.assaultUnderWay
        { level = gated hp
        , seed = Random.initialSeed 3
        , budget = 0
        , keepHp = 120
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


gateHp : Game -> Maybe Int
gateHp =
    Game.gates >> List.head >> Maybe.map .hp


isAttacking : Unit -> Bool
isAttacking unit =
    case unit.action of
        Attacking _ ->
            True

        Walking ->
            False


{-| The unit is on the gate's lane and has walked beyond where it should
have stopped.
-}
isPast : ( Int, Int ) -> Unit -> Bool
isPast tile unit =
    case Level.gateStop unit.lane tile of
        Just stop ->
            unit.progress |> Quantity.greaterThan stop

        Nothing ->
            False


armyFuzzer : Fuzzer (List ( UnitKind, Lane ))
armyFuzzer =
    Fuzz.listOfLengthBetween 0 12 (Fuzz.pair (Fuzz.oneOfValues [ Footman, Ram ]) (Fuzz.oneOfValues [ north, south ]))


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
    Level.lanes Level.level
        |> List.filter (\lane -> lane.name == name)
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }

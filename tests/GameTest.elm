module GameTest exposing (suite)

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Battle, Game, Phase(..), Unit)
import Game.Clock as Clock
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Speed
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game"
        [ deploying
        , startingTheAssault
        , walking
        , invariants
        ]


deploying : Test
deploying =
    Test.describe "deploying"
        [ Test.test "a new game starts in planning with the starting budget and nothing ordered" <|
            \_ ->
                newGame
                    |> Expect.all
                        [ .budget >> Expect.equal Game.startingBudget
                        , .phase >> Expect.equal (Planning [])
                        ]
        , Test.test "deploying spends the unit's cost" <|
            \_ ->
                newGame
                    |> Game.deploy Ram north
                    |> .budget
                    |> Expect.equal (Game.startingBudget - (Unit.stats Ram).cost)
        , Test.test "deploying while planning queues the order; nothing walks yet" <|
            \_ ->
                newGame
                    |> Game.deploy Footman north
                    |> Game.deploy Ram south
                    |> Game.steps 30
                    |> .phase
                    |> Expect.equal
                        (Planning
                            [ { kind = Footman, lane = north }
                            , { kind = Ram, lane = south }
                            ]
                        )
        , Test.test "a unit the player can't afford is not deployed and costs nothing" <|
            \_ ->
                let
                    broke : Game
                    broke =
                        { newGame | budget = (Unit.stats Ram).cost - 1 }
                in
                Game.deploy Ram north broke
                    |> Expect.equal broke
        , Test.test "deploying to a lane that isn't in the level does nothing" <|
            \_ ->
                newGame
                    |> Game.deploy Footman { name = "Nowhere", start = ( 0, 0 ), legs = [ ( Level.East, 3 ) ] }
                    |> Expect.equal newGame
        , Test.test "canAfford compares the unit's cost with the budget" <|
            \_ ->
                ( Game.canAfford Ram { newGame | budget = 30 }
                , Game.canAfford Ram { newGame | budget = 29 }
                )
                    |> Expect.equal ( True, False )
        , Test.test "canDeploy is false once the game is over, even with budget left" <|
            \_ ->
                let
                    over : Game
                    over =
                        { newGame | phase = Game.Over Game.Victory { units = [], waiting = [], nextUnitId = 0, towers = [], shots = [], keepHp = 0 } }
                in
                ( Game.canDeploy Footman newGame, Game.canDeploy Footman over )
                    |> Expect.equal ( True, False )
        , Test.test "restarting gives a fresh game on the same level, seeded from the old game" <|
            \_ ->
                let
                    played : Game
                    played =
                        newGame |> Game.deploy Ram north |> Game.startAssault |> Game.steps 600
                in
                Game.restart played
                    |> Expect.equal (Game.init played.level played.seed)
        , Test.test "deploying during the assault also works" <|
            \_ ->
                newGame
                    |> Game.startAssault
                    |> Game.deploy Footman south
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.kind, unit.lane.name ))
                    |> Expect.equal [ ( Footman, "South" ) ]
        ]


startingTheAssault : Test
startingTheAssault =
    Test.describe "starting the assault"
        [ Test.test "queued orders enter the field on the first tick, one per lane" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.deploy Footman north
                    |> Game.deploy Ram south
                    |> Game.startAssault
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.kind, unit.lane.name ))
                    |> Expect.equal [ ( Footman, "North" ), ( Ram, "South" ) ]
        , Test.test "a second unit on the same lane waits until the first has walked the spawn spacing" <|
            \_ ->
                let
                    ticksToClear : Int
                    ticksToClear =
                        ceiling (Length.inMeters Game.spawnSpacing / metersPerTick Footman)
                in
                quietGame
                    |> Game.deploy Footman north
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Expect.all
                        [ Game.steps ticksToClear >> units >> List.length >> Expect.equal 1
                        , Game.steps (ticksToClear + 1) >> units >> List.length >> Expect.equal 2
                        ]
        , Test.test "new units start at the beginning of their lane with full health" <|
            \_ ->
                quietGame
                    |> Game.deploy Ram north
                    |> Game.startAssault
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( Length.inMeters unit.progress, unit.hp ))
                    |> Expect.equal [ ( 0, (Unit.stats Ram).maxHp ) ]
        , Test.test "starting twice changes nothing the second time" <|
            \_ ->
                let
                    started : Game
                    started =
                        quietGame |> Game.deploy Ram north |> Game.startAssault |> Game.steps 10
                in
                Game.startAssault started
                    |> Expect.equal started
        ]


walking : Test
walking =
    Test.describe "walking"
        [ Test.test "each tick a unit walks speed × tick duration along its lane" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 11
                    |> units
                    |> List.head
                    |> Maybe.map (.progress >> Length.inMeters)
                    |> Maybe.withDefault -1
                    |> Expect.within (Expect.Absolute 1.0e-9) (10 * metersPerTick Footman)
        , Test.test "a unit that reaches the end of its lane leaves the field (it has hit the keep)" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 5000
                    |> units
                    |> Expect.equal []
        ]


invariants : Test
invariants =
    Test.describe "invariants under any sequence of player actions and ticks"
        [ Test.fuzz actionsFuzzer "the budget never goes negative" <|
            \actions ->
                history actions
                    |> List.all (\game -> game.budget >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "unit health never goes negative" <|
            \actions ->
                history actions
                    |> List.concatMap units
                    |> List.all (\unit -> unit.hp >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "a unit's progress along its lane never decreases" <|
            \actions ->
                let
                    states : List Game
                    states =
                        history actions
                in
                List.map2 progressNeverDecreases states (List.drop 1 states)
                    |> List.all identity
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "live tower bolts never exceed the cap" <|
            \actions ->
                history actions
                    |> List.all (\game -> liveShots game <= Game.maxShots)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "keep HP never goes negative" <|
            \actions ->
                history actions
                    |> List.filterMap keepHpOf
                    |> List.all (\hp -> hp >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "once the game is over it stays over" <|
            \actions ->
                history actions
                    |> List.map isOver
                    |> List.foldl (\over ( seenOver, ok ) -> ( seenOver || over, ok && (over || not seenOver) )) ( False, True )
                    |> Tuple.second
                    |> Expect.equal True
        , Test.fuzz2 Fuzz.int actionsFuzzer "the simulation is deterministic: same seed and same actions, same state" <|
            \seed actions ->
                run (Random.initialSeed seed) actions
                    |> Expect.equal (run (Random.initialSeed seed) actions)
        ]



-- HELPERS


type Action
    = Deploy UnitKind Lane
    | Start
    | Tick Int


actionsFuzzer : Fuzzer (List Action)
actionsFuzzer =
    Fuzz.listOfLengthBetween 0
        40
        (Fuzz.oneOf
            [ Fuzz.map2 Deploy (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues Level.level.lanes)
            , Fuzz.constant Start
            , Fuzz.map Tick (Fuzz.intRange 0 300)
            ]
        )


apply : Action -> Game -> Game
apply action game =
    case action of
        Deploy kind lane ->
            Game.deploy kind lane game

        Start ->
            Game.startAssault game

        Tick n ->
            Game.steps n game


{-| Every state the game passes through, one entry per tick or action.
-}
history : List Action -> List Game
history actions =
    actions
        |> List.concatMap
            (\action ->
                case action of
                    Tick n ->
                        List.repeat n (Tick 1)

                    _ ->
                        [ action ]
            )
        |> List.foldl (\action states -> apply action (List.head states |> Maybe.withDefault newGame) :: states) [ newGame ]
        |> List.reverse


run : Random.Seed -> List Action -> Game
run seed actions =
    List.foldl apply (Game.init Level.level seed) actions


progressNeverDecreases : Game -> Game -> Bool
progressNeverDecreases before after =
    units after
        |> List.all
            (\later ->
                case List.filter (\earlier -> earlier.id == later.id) (units before) of
                    earlier :: _ ->
                        later.progress |> Quantity.greaterThanOrEqualTo earlier.progress

                    [] ->
                        True
            )


liveShots : Game -> Int
liveShots game =
    battleOf game |> Maybe.map (.shots >> List.length) |> Maybe.withDefault 0


keepHpOf : Game -> Maybe Int
keepHpOf game =
    battleOf game |> Maybe.map .keepHp


isOver : Game -> Bool
isOver game =
    case game.phase of
        Over _ _ ->
            True

        _ ->
            False


battleOf : Game -> Maybe Battle
battleOf game =
    case game.phase of
        Planning _ ->
            Nothing

        Assault battle ->
            Just battle

        Over _ battle ->
            Just battle


{-| The real level, with its towers.
-}
newGame : Game
newGame =
    Game.init Level.level (Random.initialSeed 7)


{-| The real level without towers, for tests about walking and spawning.
-}
quietGame : Game
quietGame =
    let
        level : Level
        level =
            Level.level
    in
    Game.init { level | towers = [] } (Random.initialSeed 7)


units : Game -> List Unit
units game =
    battleOf game |> Maybe.map .units |> Maybe.withDefault []


metersPerTick : UnitKind -> Float
metersPerTick kind =
    Speed.inMetersPerSecond (Unit.stats kind).speed * Clock.tickMs / 1000


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


laneNamed : String -> Lane
laneNamed name =
    Level.level.lanes
        |> List.filter (\lane -> lane.name == name)
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }

module GameTest exposing (suite)

import Expect
import Game exposing (Game, Status(..))
import Game.Battle as Battle exposing (Unit)
import Game.Clock as Clock
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Speed
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game"
        [ deploying
        , startingTheAssault
        , walking
        ]


deploying : Test
deploying =
    Test.describe "deploying"
        [ Test.test "a new game starts in planning with the starting budget and nothing ordered" <|
            \_ ->
                newGame
                    |> Expect.all
                        [ Game.budget >> Expect.equal (Level.budget Levels.twoRoads)
                        , Game.status >> Expect.equal Planning
                        , Game.waiting >> Expect.equal []
                        ]
        , Test.test "the starting budget comes from the level" <|
            \_ ->
                Game.init (Level.withBudget 55 Levels.twoRoads) (Random.initialSeed 1)
                    |> Game.budget
                    |> Expect.equal 55
        , Test.test "deploying spends the unit's cost" <|
            \_ ->
                newGame
                    |> Game.deploy Ram north
                    |> Game.budget
                    |> Expect.equal (Level.budget Levels.twoRoads - (Unit.stats Ram).cost)
        , Test.test "deploying while planning queues the order; nothing walks yet" <|
            \_ ->
                newGame
                    |> Game.deploy Footman north
                    |> Game.deploy Ram south
                    |> Game.steps 30
                    |> Expect.all
                        [ Game.status >> Expect.equal Planning
                        , Game.waiting
                            >> Expect.equal
                                [ { kind = Footman, lane = north }
                                , { kind = Ram, lane = south }
                                ]
                        , units >> Expect.equal []
                        ]
        , Test.test "a unit the player can't afford is not deployed and costs nothing" <|
            \_ ->
                let
                    broke : Game
                    broke =
                        gameWithBudget ((Unit.stats Ram).cost - 1)
                in
                Game.deploy Ram north broke
                    |> Expect.equal broke
        , Test.test "deploying to a lane that isn't in the level does nothing" <|
            \_ ->
                newGame
                    |> Game.deploy Footman (Lane.fromDefinition { name = "Nowhere", start = { column = 0, row = 0 }, legs = [ ( Lane.East, 3 ) ] })
                    |> Expect.equal newGame
        , Test.test "canAfford compares the unit's cost with the budget" <|
            \_ ->
                ( Game.canAfford Ram (gameWithBudget 30)
                , Game.canAfford Ram (gameWithBudget 29)
                )
                    |> Expect.equal ( True, False )
        , Test.test "canDeploy is false once the game is over, even with budget left" <|
            \_ ->
                let
                    -- One footman a step from the keep, which has 1 HP left.
                    over : Game
                    over =
                        Game.assaultUnderWay
                            { level = Levels.twoRoads
                            , seed = Random.initialSeed 7
                            , budget = Level.budget Levels.twoRoads
                            , keepHp = 1
                            , units = [ { kind = Footman, lane = north, progress = Lane.length north, hp = 1 } ]
                            , waiting = []
                            , shots = []
                            }
                            |> Game.steps 1
                in
                ( Game.canDeploy Footman newGame, Game.canDeploy Footman over, Game.status over )
                    |> Expect.equal ( True, False, Over Game.Victory )
        , Test.test "restarting gives a fresh game on the same level, seeded from the old game" <|
            \_ ->
                let
                    played : Game
                    played =
                        newGame |> Game.deploy Ram north |> Game.startAssault |> Game.steps 600
                in
                Game.restart played
                    |> Expect.equal (Game.init (Game.level played) (Game.seed played))
        , Test.test "deploying during the assault also works" <|
            \_ ->
                newGame
                    |> Game.startAssault
                    |> Game.deploy Footman south
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.kind, Lane.name unit.lane ))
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
                    |> List.map (\unit -> ( unit.kind, Lane.name unit.lane ))
                    |> Expect.equal [ ( Footman, "North" ), ( Ram, "South" ) ]
        , Test.test "while the field holds maxUnitsOnField units, waiting orders keep waiting" <|
            \_ ->
                let
                    level : Level
                    level =
                        Level.keepTowers (always False) Levels.twoRoads
                in
                Game.assaultUnderWay
                    { level = level
                    , seed = Random.initialSeed 1
                    , budget = 0
                    , keepHp = Level.keepHp level
                    , units = List.repeat Battle.maxUnitsOnField { kind = Footman, lane = north, progress = Length.meters 5, hp = 30 }
                    , waiting = [ { kind = Footman, lane = south } ]
                    , shots = []
                    }
                    |> Game.steps 1
                    |> Expect.all
                        [ units >> List.length >> Expect.equal Battle.maxUnitsOnField
                        , Game.waiting >> Expect.equal [ { kind = Footman, lane = south } ]
                        ]
        , Test.test "a second unit on the same lane waits until the first has walked the spawn spacing" <|
            \_ ->
                let
                    ticksToClear : Int
                    ticksToClear =
                        ceiling (Length.inMeters Battle.spawnSpacing / metersPerTick Footman)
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
                    |> List.map (\unit -> ( Length.inMeters unit.progress, Hp.left unit.hp ))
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


{-| The real level, with its towers.
-}
newGame : Game
newGame =
    Game.init Levels.twoRoads (Random.initialSeed 7)


{-| The real level without towers, for tests about walking and spawning.
-}
quietGame : Game
quietGame =
    Game.init (Level.keepTowers (always False) Levels.twoRoads) (Random.initialSeed 7)


units : Game -> List Unit
units =
    Game.units


{-| The real level with a different starting budget.
-}
gameWithBudget : Int -> Game
gameWithBudget amount =
    Game.init (Level.withBudget amount Levels.twoRoads) (Random.initialSeed 7)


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
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })

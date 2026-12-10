module Game.OutcomeTest exposing (suite)

import Expect
import Game exposing (Battle, Game, Outcome(..), Phase(..), Unit)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "winning and losing"
        [ Test.test "a unit that reaches the end of its lane hits the keep and leaves the field" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep 1 ] }
                    |> Game.steps 2
                    |> Expect.all
                        [ keepHp >> Expect.equal (Just (Level.level.keepHp - (Unit.stats Footman).keepDamage))
                        , units >> Expect.equal []
                        ]
        , Test.test "a ram hits the keep harder than a footman" <|
            \_ ->
                (Unit.stats Ram).keepDamage
                    |> Expect.greaterThan (Unit.stats Footman).keepDamage
        , Test.test "when the keep's HP reaches zero the assault is won" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep 1 ], keepHp = 3 }
                    |> Game.steps 2
                    |> .phase
                    |> isOver Victory
                    |> Expect.equal True
        , Test.test "keep HP stops at zero, never below" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep 1, footmanNearKeep 2 ], keepHp = 3 }
                    |> Game.steps 2
                    |> keepHp
                    |> Expect.equal (Just 0)
        , Test.test "with no units left, none waiting and too little budget for any unit, the assault is lost" <|
            \_ ->
                battle emptyBattle
                    |> withBudget (cheapestCost - 1)
                    |> Game.steps 1
                    |> .phase
                    |> isOver Defeat
                    |> Expect.equal True
        , Test.test "not lost while the player can still afford a unit" <|
            \_ ->
                battle emptyBattle
                    |> withBudget cheapestCost
                    |> Game.steps 1
                    |> .phase
                    |> isAssault
                    |> Expect.equal True
        , Test.test "not lost while units are still on the field" <|
            \_ ->
                battle { emptyBattle | units = [ footmanAt 1 0 ] }
                    |> withBudget 0
                    |> Game.steps 1
                    |> .phase
                    |> isAssault
                    |> Expect.equal True
        , Test.test "not lost while orders are still waiting to enter" <|
            \_ ->
                battle { emptyBattle | waiting = [ { kind = Footman, lane = north } ] }
                    |> withBudget 0
                    |> Game.steps 1
                    |> .phase
                    |> isAssault
                    |> Expect.equal True
        , Test.test "once the game is over, ticks and deploys change nothing" <|
            \_ ->
                let
                    over : Game
                    over =
                        battle { emptyBattle | units = [ footmanNearKeep 1 ], keepHp = 3 } |> Game.steps 2
                in
                over
                    |> Game.steps 100
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Expect.equal over
        , Test.test "the keep starts the assault at the level's keep HP" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 1)
                    |> Game.startAssault
                    |> keepHp
                    |> Expect.equal (Just Level.level.keepHp)
        ]



-- HELPERS


{-| The real level without towers.
-}
quiet : Level
quiet =
    let
        base : Level
        base =
            Level.level
    in
    { base | towers = [] }


emptyBattle : Battle
emptyBattle =
    { units = []
    , waiting = []
    , nextUnitId = 100
    , towers = []
    , shots = []
    , keepHp = Level.level.keepHp
    }


battle : Battle -> Game
battle b =
    let
        game : Game
        game =
            Game.init quiet (Random.initialSeed 3)
    in
    { game | phase = Assault b }


withBudget : Int -> Game -> Game
withBudget budget game =
    { game | budget = budget }


cheapestCost : Int
cheapestCost =
    Unit.all |> List.map (Unit.stats >> .cost) |> List.minimum |> Maybe.withDefault 0


footmanAt : Int -> Float -> Unit
footmanAt id meters =
    { id = id, kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


{-| A footman one centimeter from the end of the North lane.
-}
footmanNearKeep : Int -> Unit
footmanNearKeep id =
    footmanAt id (Length.inMeters (Level.laneLength north) - 0.01)


north : Lane
north =
    Level.level.lanes
        |> List.filter (\lane -> lane.name == "North")
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }


battleOf : Game -> Maybe Battle
battleOf game =
    case game.phase of
        Assault b ->
            Just b

        Over _ b ->
            Just b

        Planning _ ->
            Nothing


units : Game -> List Unit
units =
    battleOf >> Maybe.map .units >> Maybe.withDefault []


keepHp : Game -> Maybe Int
keepHp =
    battleOf >> Maybe.map .keepHp


isOver : Outcome -> Phase -> Bool
isOver expected phase =
    case phase of
        Over outcome _ ->
            outcome == expected

        _ ->
            False


isAssault : Phase -> Bool
isAssault phase =
    case phase of
        Assault _ ->
            True

        _ ->
            False

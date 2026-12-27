module Game.UnitAbilityTest exposing (suite)

{-| A unit's ability carries its own timer: the catapult's shell and the
priest's heal count down to their next use, and a unit whose ability has
no timer (or who has no ability) has no cooldown to read.
-}

import Expect
import Game exposing (Game)
import Game.Battle exposing (AbilityState(..))
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "a unit's ability and its timer"
        [ Test.test "set up on the field, only the catapult and the priest have a timer, and it starts ready" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        onTheField quietLevel
                            |> Game.units
                            |> List.map (\unit -> ( unit.kind, unit.ability ))
                            |> Expect.equal expected
        , Test.test "sent from the orders, only the catapult and the priest have a timer, and it starts ready" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        List.foldl (\kind -> Game.deploy kind (firstLane quietLevel)) (Game.init quietLevel (Random.initialSeed 1)) Unit.all
                            |> Game.startAssault
                            |> runUntilAllEntered
                            |> Game.units
                            |> List.map (\unit -> ( unit.kind, unit.ability ))
                            |> Expect.equal expected
        ]


expected : List ( UnitKind, AbilityState )
expected =
    [ ( Footman, NoTimedAbility )
    , ( Ram, NoTimedAbility )
    , ( Scout, NoTimedAbility )
    , ( Shieldbearer, NoTimedAbility )
    , ( Sapper, NoTimedAbility )
    , ( Catapult
      , Unit.ranged (Unit.stats Catapult)
            |> Maybe.map (\shell -> Shells shell Ticks.zero)
            |> Maybe.withDefault NoTimedAbility
      )
    , ( Priest
      , Unit.healing (Unit.stats Priest)
            |> Maybe.map (\heal -> Heals heal Ticks.zero)
            |> Maybe.withDefault NoTimedAbility
      )
    ]


{-| Two Roads with no towers and no gates, so nothing uses a timer,
offering every unit, with money for one of each.
-}
quietLevelDefinition : Level.Definition
quietLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | towers = [], gates = [], units = Unit.all, budget = 1000, unitLimits = Level.noLimits })


onTheField : Level -> Game
onTheField level =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 1
        , budget = 0
        , keepHp = 100
        , units = List.indexedMap (\i kind -> { kind = kind, lane = firstLane level, progress = Length.meters (toFloat i * 0.1), hp = 1000 }) Unit.all
        , waiting = []
        , shots = []
        }


{-| The level's first lane. Two Roads has two, so the fallback (a lane the
level doesn't have, where nothing can be sent) would show up as no units.
-}
firstLane : Level -> Lane.Lane
firstLane level =
    List.head (Level.lanes level)
        |> Maybe.withDefault (Lane.fromDefinition { name = "Nowhere", start = { column = 0, row = 0 }, legs = [] })


{-| Step until every order has entered the field (at most 2 000 ticks).
-}
runUntilAllEntered : Game -> Game
runUntilAllEntered =
    let
        go : Int -> Game -> Game
        go ticksLeft game =
            if ticksLeft <= 0 || List.isEmpty (Game.waiting game) then
                game

            else
                go (ticksLeft - 1) (Game.steps 1 game)
    in
    go 2000

module Game.TakeBackTest exposing (suite)

{-| Taking back an order (Phase 10, the owner's "undo"): an order not yet
on the field leaves the queue, its cost comes back, and it no longer
counts against the level's limit. It names the order by its place in the
queue and the order itself, so a queue that moved on (units entering the
field) can't take back the wrong one.
-}

import Expect
import Game exposing (Game)
import Game.Battle exposing (Order)
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (noLimits)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "taking back an order"
        [ Test.test "while planning, the order at that place leaves the queue, the rest keep their order, and its cost comes back" <|
            \_ ->
                let
                    ordered : Game
                    ordered =
                        planned [ ( Ram, north ), ( Footman, south ), ( Footman, north ) ]

                    after : Game
                    after =
                        Game.takeBack 1 { kind = Footman, lane = south } ordered
                in
                ( Game.waiting after |> List.map describe
                , Game.budget after - Game.budget ordered
                )
                    |> Expect.equal ( [ "Ram North", "Footman North" ], (Unit.stats Footman).cost )
        , Test.test "a taken-back unit no longer counts against the level's limit" <|
            \_ ->
                Fixtures.build fourRamsDefinition <|
                    \limited ->
                        let
                            fourRams : Game
                            fourRams =
                                List.foldl (\( kind, lane ) -> Game.deploy kind lane)
                                    (Game.init limited (Random.initialSeed 1))
                                    (List.repeat 4 ( Ram, north ))
                        in
                        ( Game.remaining Ram fourRams
                        , Game.remaining Ram (Game.takeBack 3 { kind = Ram, lane = north } fourRams)
                        )
                            |> Expect.equal ( Just 0, Just 1 )
        , Test.test "nothing happens if the order at that place isn't the one named" <|
            \_ ->
                let
                    ordered : Game
                    ordered =
                        planned [ ( Ram, north ), ( Footman, south ) ]
                in
                [ Game.takeBack 0 { kind = Footman, lane = south } ordered
                , Game.takeBack 1 { kind = Footman, lane = north } ordered
                , Game.takeBack 2 { kind = Footman, lane = south } ordered
                , Game.takeBack -1 { kind = Ram, lane = north } ordered
                ]
                    |> List.filter ((/=) ordered)
                    |> Expect.equal []
        , Test.test "during the assault, an order still waiting to enter can be taken back; the units on the field can't" <|
            \_ ->
                let
                    underWay : Game
                    underWay =
                        planned [ ( Footman, north ), ( Footman, north ), ( Ram, north ) ]
                            |> Game.startAssault
                            |> Game.steps 1

                    after : Game
                    after =
                        Game.takeBack 1 { kind = Ram, lane = north } underWay
                in
                ( ( List.map describe (Game.waiting underWay), List.length (Game.units underWay) )
                , ( List.map describe (Game.waiting after), List.length (Game.units after) )
                , Game.budget after - Game.budget underWay
                )
                    |> Expect.equal
                        ( ( [ "Footman North", "Ram North" ], 1 )
                        , ( [ "Footman North" ], 1 )
                        , (Unit.stats Ram).cost
                        )
        , Test.test "between waves, the next wave's orders can be taken back" <|
            \_ ->
                let
                    between : Game
                    between =
                        Game.init waveLevel (Random.initialSeed 1)
                            |> Game.startAssault
                            |> Game.steps 1
                            |> Game.deploy Footman north
                            |> Game.deploy Ram north
                in
                ( Game.status between
                , Game.takeBack 0 { kind = Footman, lane = north } between |> Game.waiting |> List.map describe
                )
                    |> Expect.equal ( Game.BetweenWaves, [ "Ram North" ] )
        , Test.test "nothing happens once the game is over" <|
            \_ ->
                let
                    over : Game
                    over =
                        Game.assaultUnderWay
                            { level = Levels.twoRoads, seed = Random.initialSeed 1, budget = 0, keepHp = 1, units = [], waiting = [], shots = [] }
                            |> Game.steps 1
                in
                ( Game.status over, Game.takeBack 0 { kind = Footman, lane = north } over == over )
                    |> Expect.equal ( Game.Over Game.Defeat, True )
        ]



-- HELPERS


planned : List ( UnitKind, Lane ) -> Game
planned orders =
    List.foldl (\( kind, lane ) -> Game.deploy kind lane) (Game.init Levels.twoRoads (Random.initialSeed 1)) orders


{-| Two Roads with at most 4 rams.
-}
fourRamsDefinition : Level.Definition
fourRamsDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Four Rams", unitLimits = { noLimits | ram = Just 4 } })


describe : Order -> String
describe order =
    (Unit.stats order.kind).name ++ " " ++ Lane.name order.lane


{-| Two Roads with a second wave that brings only money.
-}
waveLevel : Level.Level
waveLevel =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Two Waves", waves = [ { budget = 50, reserve = [], towers = [] } ] })
        |> Level.fromDefinition
        |> Result.withDefault Levels.twoRoads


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

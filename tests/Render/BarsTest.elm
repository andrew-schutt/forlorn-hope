module Render.BarsTest exposing (suite)

import Expect exposing (Expectation)
import Game exposing (Game)
import Game.Battle as Battle
import Game.Board as Board
import Game.Hp as Hp
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Length
import Point2d
import Point3d
import Random
import Render.Bars
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Bars (health bars: over hurt units, towers and gates, as the owner chose)"
        [ fixturesAccepted
        , Test.test "while planning nothing is hurt, so there are no bars" <|
            \_ ->
                Fixtures.build gatedDefinition <|
                    \gatedLevel ->
                        Game.init gatedLevel (Random.initialSeed 1)
                            |> Render.Bars.bars
                            |> Expect.equal []
        , Test.test "a unit at full HP has no bar" <|
            \_ ->
                withFootmen [ 30 ]
                    |> Render.Bars.bars
                    |> Expect.equal []
        , Test.test "a hurt unit has a bar over it, as full as its share of HP left" <|
            \_ ->
                let
                    game : Game
                    game =
                        withFootmen [ 30, 12 ]

                    hurt : List { x : Float, y : Float }
                    hurt =
                        Game.units game |> List.filter (\unit -> Hp.left unit.hp == 12) |> List.map (Battle.unitPosition >> Point2d.toMeters)
                in
                Render.Bars.bars game
                    |> List.map (\bar -> ( groundOf bar, bar.fraction ))
                    |> Expect.equal (List.map (\at -> ( ( at.x, at.y ), 0.4 )) hurt)
        , Test.test "a unit's bar floats above it" <|
            \_ ->
                withFootmen [ 12 ]
                    |> Render.Bars.bars
                    |> List.map (\bar -> (Point3d.toMeters bar.center).z > 0.5)
                    |> Expect.equal [ True ]
        , Test.test "a damaged tower has a bar over its tile, as full as its share of HP left, above the tower" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp { column = 7, row = 4 } 37
                    |> Render.Bars.bars
                    |> List.map (\bar -> ( groundOf bar, bar.fraction, (Point3d.toMeters bar.center).z > 1.55 ))
                    |> Expect.equal [ ( tileCenter { column = 7, row = 4 }, 0.37, True ) ]
        , Test.test "rubble has no bar" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp { column = 7, row = 4 } 0
                    |> Render.Bars.bars
                    |> Expect.equal []
        , Test.test "a gate that has been hit has a bar over it, as full as its share of HP left" <|
            \_ ->
                withRamAtGate <|
                    \ramAtGate ->
                        let
                            game : Game
                            game =
                                ramAtGate |> Game.steps 120

                            gateHp : List Float
                            gateHp =
                                Game.gates game |> List.map (\gate -> toFloat (Hp.left gate.hp) / toFloat (Hp.most gate.hp))
                        in
                        ( List.all (\share -> share < 1) gateHp
                        , Render.Bars.bars game
                            |> List.filter (\bar -> groundOf bar == tileCenter { column = 4, row = 7 })
                            |> List.map .fraction
                        )
                            |> Expect.equal ( True, gateHp )
        , Test.test "a gate at full HP has no bar" <|
            \_ ->
                withRamAtGate <|
                    \ramAtGate ->
                        ramAtGate
                            |> Render.Bars.bars
                            |> List.filter (\bar -> groundOf bar == tileCenter { column = 4, row = 7 })
                            |> Expect.equal []
        ]


groundOf : Render.Bars.Bar -> ( Float, Float )
groundOf bar =
    Point3d.toMeters bar.center |> (\at -> ( at.x, at.y ))


tileCenter : Board.Tile -> ( Float, Float )
tileCenter tile =
    Point2d.toMeters (Board.tileCenter tile) |> (\at -> ( at.x, at.y ))


{-| Today's level with no towers and footmen with these HP (of 30) on
the South lane, 1 m apart.
-}
withFootmen : List Int -> Game
withFootmen hps =
    let
        level : Level
        level =
            Level.keepTowers (always False) Levels.twoRoads

        south : Lane.Lane
        south =
            Level.lanes level |> List.drop 1 |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })
    in
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 1
        , budget = 0
        , keepHp = 100
        , units = List.indexedMap (\i hp -> { kind = Footman, lane = south, progress = Length.meters (toFloat i + 1), hp = hp }) hps
        , waiting = []
        , shots = []
        }


{-| Today's level with no towers and a 300 HP gate at (4, 7) on the North
lane, with a ram just short of it, for the test.
-}
withRamAtGate : (Game -> Expectation) -> Expectation
withRamAtGate test =
    Fixtures.build gatedDefinition <|
        \gatedLevel ->
            let
                north : Lane.Lane
                north =
                    Level.lanes gatedLevel |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })
            in
            Game.assaultUnderWay
                { level = gatedLevel
                , seed = Random.initialSeed 1
                , budget = 0
                , keepHp = 100
                , units = [ { kind = Ram, lane = north, progress = Length.meters 3.3, hp = 120 } ]
                , waiting = []
                , shots = []
                }
                |> test


gatedDefinition : Level.Definition
gatedDefinition =
    let
        base : Level.Definition
        base =
            Level.definition (Level.keepTowers (always False) Levels.twoRoads)
    in
    { base | name = "Gated", gates = [ { tile = { column = 4, row = 7 }, hp = 300 } ] }


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ gatedDefinition ]

module Render.BarsTest exposing (suite)

import Expect
import Game exposing (Game)
import Game.Board as Board
import Game.Level as Level exposing (Level)
import Game.Unit exposing (UnitKind(..))
import Length
import Point2d
import Point3d
import Random
import Render.Bars
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Bars (health bars: over hurt units, towers and gates, as the owner chose)"
        [ fixturesAccepted
        , Test.test "while planning nothing is hurt, so there are no bars" <|
            \_ ->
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
                        Game.units game |> List.filter (\unit -> unit.hp == 12) |> List.map (Game.unitPosition >> Point2d.toMeters)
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
                Game.init Level.level (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp ( 7, 4 ) 37
                    |> Render.Bars.bars
                    |> List.map (\bar -> ( groundOf bar, bar.fraction, (Point3d.toMeters bar.center).z > 1.55 ))
                    |> Expect.equal [ ( tileCenter ( 7, 4 ), 0.37, True ) ]
        , Test.test "rubble has no bar" <|
            \_ ->
                Game.init Level.level (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Game.setTowerHp ( 7, 4 ) 0
                    |> Render.Bars.bars
                    |> Expect.equal []
        , Test.test "a gate that has been hit has a bar over it, as full as its share of HP left" <|
            \_ ->
                let
                    game : Game
                    game =
                        ramAtGate |> Game.steps 120

                    gateHp : List Float
                    gateHp =
                        Game.gates game |> List.map (\gate -> toFloat gate.hp / toFloat gate.maxHp)
                in
                ( List.all (\share -> share < 1) gateHp
                , Render.Bars.bars game
                    |> List.filter (\bar -> groundOf bar == tileCenter ( 4, 7 ))
                    |> List.map .fraction
                )
                    |> Expect.equal ( True, gateHp )
        , Test.test "a gate at full HP has no bar" <|
            \_ ->
                ramAtGate
                    |> Render.Bars.bars
                    |> List.filter (\bar -> groundOf bar == tileCenter ( 4, 7 ))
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
            Level.keepTowers (always False) Level.level

        south : Level.Lane
        south =
            Level.lanes level |> List.drop 1 |> List.head |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }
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
lane, with a ram just short of it.
-}
ramAtGate : Game
ramAtGate =
    let
        north : Level.Lane
        north =
            Level.lanes gatedLevel |> List.head |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }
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


gatedLevel : Level
gatedLevel =
    let
        base : Level.Definition
        base =
            Level.definition (Level.keepTowers (always False) Level.level)
    in
    Level.fromDefinition { base | name = "Gated", gates = [ { tile = ( 4, 7 ), hp = 300 } ] }
        |> Result.withDefault Level.level


{-| Every fixture level built here was accepted by `Level.fromDefinition`.
A rejected one falls back to a shipped level (`Result.withDefault`), and
the tests using it could then pass for the wrong reason (Phase 8 review).
An accepted fixture always differs from its fallback, because it changes
something.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here was accepted (none fell back to the level it was built from)" <|
        \_ ->
            [ ( "gatedLevel", gatedLevel /= Level.level )
            ]
                |> List.filter (Tuple.second >> not)
                |> List.map Tuple.first
                |> Expect.equal []

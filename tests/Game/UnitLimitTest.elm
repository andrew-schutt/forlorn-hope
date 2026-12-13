module Game.UnitLimitTest exposing (suite)

{-| A level can cap how many units of a kind the player may use in one
game (the owner's answer to ram spam). Every unit bought counts, including
units that have since died or reached the keep. The budget still pays for
everything; a cap only stops buying more of that kind.
-}

import Expect
import Game exposing (Game, Outcome(..), Status(..))
import Game.Level as Level exposing (Lane, Level)
import Game.Unit exposing (UnitKind(..))
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "unit limits"
        [ fixturesAccepted
        , Test.test "the test level offers footmen and rams, limits rams to 2 and footmen to 1 (the fallback isn't used)" <|
            \_ ->
                ( Level.units limited, Level.unitLimit Ram limited, Level.unitLimit Footman limited )
                    |> Expect.equal ( [ Footman, Ram ], Just 2, Just 1 )
        , Test.test "how many are left starts at the limit; a unit without a limit has none" <|
            \_ ->
                ( Game.remaining Ram fresh, Game.remaining Footman (Game.init Level.level (Random.initialSeed 1)) )
                    |> Expect.equal ( Just 2, Nothing )
        , Test.test "each unit bought counts down, and at the limit no more can be bought" <|
            \_ ->
                fresh
                    |> Expect.all
                        [ Game.deploy Ram north >> Game.remaining Ram >> Expect.equal (Just 1)
                        , Game.deploy Ram north >> Game.deploy Ram north >> Game.remaining Ram >> Expect.equal (Just 0)
                        , Game.deploy Ram north >> Game.deploy Ram north >> Game.canDeploy Ram >> Expect.equal False
                        , Game.deploy Ram north >> Game.canDeploy Ram >> Expect.equal True
                        ]
        , Test.test "deploying past the limit does nothing: no payment, no order" <|
            \_ ->
                let
                    atLimit : Game
                    atLimit =
                        fresh |> Game.deploy Ram north |> Game.deploy Ram north
                in
                Game.deploy Ram north atLimit
                    |> (\game -> ( Game.budget game, List.length (Game.waiting game) ))
                    |> Expect.equal ( Game.budget atLimit, List.length (Game.waiting atLimit) )
        , Test.test "a limit on one kind doesn't stop another" <|
            \_ ->
                fresh
                    |> Game.deploy Ram north
                    |> Game.deploy Ram north
                    |> Game.canDeploy Footman
                    |> Expect.equal True
        , Test.test "units bought during the assault count too" <|
            \_ ->
                fresh
                    |> Game.deploy Ram north
                    |> Game.startAssault
                    |> Game.deploy Ram north
                    |> Game.remaining Ram
                    |> Expect.equal (Just 0)
        , Test.test "units that died still count: the cap is on units used in the game, not units alive" <|
            \_ ->
                fresh
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 2000
                    |> (\game -> ( Game.units game, Game.remaining Footman game ))
                    |> Expect.equal ( [], Just 0 )
        , Test.test "restarting gives the full limit again" <|
            \_ ->
                fresh
                    |> Game.deploy Ram north
                    |> Game.deploy Ram north
                    |> Game.restart
                    |> Game.remaining Ram
                    |> Expect.equal (Just 2)
        , Test.test "with money left but every affordable unit at its limit, the assault is lost once the field is empty" <|
            \_ ->
                -- Budget 200: after 1 footman and 2 rams, 130 is left, but
                -- nothing more may be bought. The three die to the towers.
                fresh
                    |> Game.deploy Footman north
                    |> Game.deploy Ram north
                    |> Game.deploy Ram north
                    |> Game.startAssault
                    |> Game.steps 6000
                    |> (\game -> ( Game.status game, Game.budget game ))
                    |> Expect.equal ( Over Defeat, 130 )
        , Test.test "with money left and a unit still under its limit, an empty field is a stall, not a defeat" <|
            \_ ->
                fresh
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 2000
                    |> (\game -> ( Game.status game, Game.isStalled game ))
                    |> Expect.equal ( Assault, True )
        ]



-- HELPERS


{-| Two Roads offering footmen and rams, with at most 1 footman and 2 rams.
-}
limited : Level
limited =
    Level.definition Level.level
        |> (\definition -> Level.fromDefinition { definition | units = [ Footman, Ram ], unitLimits = [ ( Ram, 2 ), ( Footman, 1 ) ] })
        |> Result.withDefault Level.level


fresh : Game
fresh =
    Game.init limited (Random.initialSeed 7)


north : Lane
north =
    Level.lanes limited |> List.head |> Maybe.withDefault { name = "", start = ( 0, 0 ), legs = [] }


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
            [ ( "limited", limited /= Level.level )
            ]
                |> List.filter (Tuple.second >> not)
                |> List.map Tuple.first
                |> Expect.equal []

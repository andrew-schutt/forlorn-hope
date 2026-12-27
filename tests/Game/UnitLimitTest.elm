module Game.UnitLimitTest exposing (suite)

{-| A level can cap how many units of a kind the player may use in one
game (the owner's answer to ram spam). Every unit bought counts, including
units that have since died or reached the keep. The budget still pays for
everything; a cap only stops buying more of that kind.
-}

import Expect
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level, noLimits)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "unit limits"
        [ fixturesAccepted
        , Test.test "the test level offers footmen and rams, limits rams to 2 and footmen to 1" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        ( Level.units limited, Level.unitLimit Ram limited, Level.unitLimit Footman limited )
                            |> Expect.equal ( [ Footman, Ram ], Just 2, Just 1 )
        , Test.test "how many are left starts at the limit; a unit without a limit has none" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        ( Game.remaining Ram (fresh limited), Game.remaining Footman (Game.init Levels.twoRoads (Random.initialSeed 1)) )
                            |> Expect.equal ( Just 2, Nothing )
        , Test.test "each unit bought counts down, and at the limit no more can be bought" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Expect.all
                                [ Game.deploy Ram (north limited) >> Game.remaining Ram >> Expect.equal (Just 1)
                                , Game.deploy Ram (north limited) >> Game.deploy Ram (north limited) >> Game.remaining Ram >> Expect.equal (Just 0)
                                , Game.deploy Ram (north limited) >> Game.deploy Ram (north limited) >> Game.canDeploy Ram >> Expect.equal False
                                , Game.deploy Ram (north limited) >> Game.canDeploy Ram >> Expect.equal True
                                ]
        , Test.test "deploying past the limit does nothing: no payment, no order" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        let
                            atLimit : Game
                            atLimit =
                                fresh limited |> Game.deploy Ram (north limited) |> Game.deploy Ram (north limited)
                        in
                        Game.deploy Ram (north limited) atLimit
                            |> (\game -> ( Game.budget game, List.length (Game.waiting game) ))
                            |> Expect.equal ( Game.budget atLimit, List.length (Game.waiting atLimit) )
        , Test.test "a limit on one kind doesn't stop another" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Game.deploy Ram (north limited)
                            |> Game.deploy Ram (north limited)
                            |> Game.canDeploy Footman
                            |> Expect.equal True
        , Test.test "units bought during the assault count too" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Game.deploy Ram (north limited)
                            |> Game.startAssault
                            |> Game.deploy Ram (north limited)
                            |> Game.remaining Ram
                            |> Expect.equal (Just 0)
        , Test.test "units that died still count: the cap is on units used in the game, not units alive" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Game.deploy Footman (north limited)
                            |> Game.startAssault
                            |> Game.steps 2000
                            |> (\game -> ( Game.units game, Game.remaining Footman game ))
                            |> Expect.equal ( [], Just 0 )
        , Test.test "restarting gives the full limit again" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Game.deploy Ram (north limited)
                            |> Game.deploy Ram (north limited)
                            |> Game.restart
                            |> Game.remaining Ram
                            |> Expect.equal (Just 2)
        , Test.test "with money left but every affordable unit at its limit, the assault is lost once the field is empty" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        -- Budget 240: after 1 footman and 2 rams, 170 is left, but
                        -- nothing more may be bought. The three die to the towers.
                        fresh limited
                            |> Game.deploy Footman (north limited)
                            |> Game.deploy Ram (north limited)
                            |> Game.deploy Ram (north limited)
                            |> Game.startAssault
                            |> Game.steps 6000
                            |> (\game -> ( Game.status game, Game.budget game ))
                            |> Expect.equal ( Over Defeat, 170 )
        , Test.test "with money left and a unit still under its limit, an empty field is a stall, not a defeat" <|
            \_ ->
                Fixtures.build limitedDefinition <|
                    \limited ->
                        fresh limited
                            |> Game.deploy Footman (north limited)
                            |> Game.startAssault
                            |> Game.steps 2000
                            |> Game.status
                            |> Expect.equal (Assault Stalled)
        ]



-- HELPERS


{-| Two Roads offering footmen and rams, with at most 1 footman and 2 rams.
-}
limitedDefinition : Level.Definition
limitedDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | units = [ Footman, Ram ], unitLimits = { noLimits | ram = Just 2, footman = Just 1 } })


fresh : Level -> Game
fresh limited =
    Game.init limited (Random.initialSeed 7)


north : Level -> Lane
north limited =
    Level.lanes limited |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ limitedDefinition ]

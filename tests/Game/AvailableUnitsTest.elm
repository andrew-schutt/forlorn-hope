module Game.AvailableUnitsTest exposing (suite)

{-| A level lists the units the player may deploy. The game must keep to
that list: no deploying anything else, and defeat is judged by what the
level offers, not by every unit in the game.
-}

import Expect
import Fuzz
import Game exposing (Outcome(..), Status(..))
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "units a level offers"
        [ fixturesAccepted
        , Test.test "the test level really offers only rams (guards the fallback below)" <|
            \_ ->
                Level.units ramsOnly
                    |> Expect.equal [ Ram ]
        , Test.test "a unit the level doesn't offer can't be deployed: nothing is ordered or paid" <|
            \_ ->
                Game.init ramsOnly (Random.initialSeed 1)
                    |> Game.deploy Footman north
                    |> Expect.all
                        [ Game.budget >> Expect.equal (Level.budget ramsOnly)
                        , Game.waiting >> Expect.equal []
                        ]
        , Test.test "canDeploy is false for a unit the level doesn't offer, even when affordable" <|
            \_ ->
                let
                    game : Game.Game
                    game =
                        Game.init ramsOnly (Random.initialSeed 1)
                in
                ( Game.canDeploy Footman game, Game.canDeploy Ram game )
                    |> Expect.equal ( False, True )
        , Test.test "with only rams offered, a budget that buys a footman but not a ram means defeat" <|
            \_ ->
                Game.assaultUnderWay { emptyBattle | budget = (Unit.stats Ram).cost - 1 }
                    |> Game.steps 1
                    |> Game.status
                    |> Expect.equal (Over Defeat)
        , Test.test "the test fixture drops units and orders of kinds the level doesn't offer" <|
            \_ ->
                Game.assaultUnderWay
                    { emptyBattle
                        | units = [ { kind = Footman, lane = north, progress = Length.meters 1, hp = 30 } ]
                        , waiting = [ { kind = Footman, lane = north }, { kind = Ram, lane = north } ]
                    }
                    |> Expect.all
                        [ Game.units >> List.map .kind >> Expect.equal []
                        , Game.waiting >> List.map .kind >> Expect.equal [ Ram ]
                        ]
        , Test.fuzz (Fuzz.listOfLengthBetween 0 10 (Fuzz.oneOfValues Unit.all)) "whatever the player tries, only offered units are ordered" <|
            \kinds ->
                kinds
                    |> List.foldl (\kind game -> Game.deploy kind north game) (Game.init ramsOnly (Random.initialSeed 1))
                    |> Game.startAssault
                    |> Game.steps 120
                    |> (\game -> List.map .kind (Game.waiting game) ++ List.map .kind (Game.units game))
                    |> List.filter (\kind -> kind /= Ram)
                    |> Expect.equal []
        ]


{-| Today's level, without towers, offering only rams.
-}
ramsOnly : Level
ramsOnly =
    Level.keepTowers (always False) Level.level
        |> Level.definition
        |> (\definition -> Level.fromDefinition { definition | units = [ Ram ] })
        |> Result.withDefault Level.level


emptyBattle : Game.Setup
emptyBattle =
    { level = ramsOnly
    , seed = Random.initialSeed 3
    , budget = Level.budget ramsOnly
    , keepHp = Level.keepHp ramsOnly
    , units = []
    , waiting = []
    , shots = []
    }


north : Lane
north =
    Level.lanes ramsOnly
        |> List.filter (\lane -> lane.name == "North")
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }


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
            [ ( "ramsOnly", ramsOnly /= Level.level )
            ]
                |> List.filter (Tuple.second >> not)
                |> List.map Tuple.first
                |> Expect.equal []

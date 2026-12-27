module Game.AvailableUnitsTest exposing (suite)

{-| A level lists the units the player may deploy. The game must keep to
that list: no deploying anything else, and defeat is judged by what the
level offers, not by every unit in the game.
-}

import Expect
import Fuzz
import Game exposing (Outcome(..), Status(..))
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "units a level offers"
        [ fixturesAccepted
        , Test.test "the test level really offers only rams" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        Level.units ramsOnly
                            |> Expect.equal [ Ram ]
        , Test.test "a unit the level doesn't offer can't be deployed: nothing is ordered or paid" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        Game.init ramsOnly (Random.initialSeed 1)
                            |> Game.deploy Footman (north ramsOnly)
                            |> Expect.all
                                [ Game.budget >> Expect.equal (Level.budget ramsOnly)
                                , Game.waiting >> Expect.equal []
                                ]
        , Test.test "canDeploy is false for a unit the level doesn't offer, even when affordable" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        let
                            game : Game.Game
                            game =
                                Game.init ramsOnly (Random.initialSeed 1)
                        in
                        ( Game.canDeploy Footman game, Game.canDeploy Ram game )
                            |> Expect.equal ( False, True )
        , Test.test "with only rams offered, a budget that buys a footman but not a ram means defeat" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        let
                            battle : Game.Setup
                            battle =
                                emptyBattle ramsOnly
                        in
                        Game.assaultUnderWay { battle | budget = (Unit.stats Ram).cost - 1 }
                            |> Game.steps 1
                            |> Game.status
                            |> Expect.equal (Over Defeat)
        , Test.test "the test fixture drops units and orders of kinds the level doesn't offer" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        let
                            battle : Game.Setup
                            battle =
                                emptyBattle ramsOnly
                        in
                        Game.assaultUnderWay
                            { battle
                                | units = [ { kind = Footman, lane = north ramsOnly, progress = Length.meters 1, hp = 30 } ]
                                , waiting = [ { kind = Footman, lane = north ramsOnly }, { kind = Ram, lane = north ramsOnly } ]
                            }
                            |> Expect.all
                                [ Game.units >> List.map .kind >> Expect.equal []
                                , Game.waiting >> List.map .kind >> Expect.equal [ Ram ]
                                ]
        , Test.fuzz (Fuzz.listOfLengthBetween 0 10 (Fuzz.oneOfValues Unit.all)) "whatever the player tries, only offered units are ordered" <|
            \kinds ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        kinds
                            |> List.foldl (\kind game -> Game.deploy kind (north ramsOnly) game) (Game.init ramsOnly (Random.initialSeed 1))
                            |> Game.startAssault
                            |> Game.steps 120
                            |> (\game -> List.map .kind (Game.waiting game) ++ List.map .kind (Game.units game))
                            |> List.filter (\kind -> kind /= Ram)
                            |> Expect.equal []
        ]


{-| Today's level, without towers, offering only rams.
-}
ramsOnlyDefinition : Level.Definition
ramsOnlyDefinition =
    Level.keepTowers (always False) Levels.twoRoads
        |> Level.definition
        |> (\definition -> { definition | units = [ Ram ] })


emptyBattle : Level -> Game.Setup
emptyBattle ramsOnly =
    { level = ramsOnly
    , seed = Random.initialSeed 3
    , budget = Level.budget ramsOnly
    , keepHp = Level.keepHp ramsOnly
    , units = []
    , waiting = []
    , shots = []
    }


north : Level -> Lane
north ramsOnly =
    Level.lanes ramsOnly
        |> List.filter (\lane -> Lane.name lane == "North")
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ ramsOnlyDefinition ]

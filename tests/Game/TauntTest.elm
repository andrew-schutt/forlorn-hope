module Game.TauntTest exposing (suite)

{-| The shieldbearer's taunt: a tower with a shieldbearer in range must shoot
a shieldbearer (the nearest one), even when other units are nearer.
Otherwise towers shoot the nearest unit in range, as before.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle exposing (Unit)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Point2d
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the shieldbearer's taunt"
        [ fixturesAccepted
        , Test.test "the test level offers shieldbearers and has its one tower" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        ( Level.units oneTower, List.map .tile (Level.towers oneTower) )
                            |> Expect.equal ( [ Footman, Ram, Shieldbearer ], [ { column = 3, row = 6 } ] )
        , Test.test "a tower shoots a shieldbearer in range even when a footman is nearer" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        -- Tower at (3.5, 6.5). Progress 3 m is (3.5, 7.5), 1 m away;
                        -- progress 1.5 m is (2.0, 7.5), about 1.8 m away.
                        duel oneTower [ at Footman 3, at Shieldbearer 1.5 ]
                            |> Game.steps 1
                            |> hit
                            |> Expect.equal [ ( Footman, False ), ( Shieldbearer, True ) ]
        , Test.test "with two shieldbearers in range, the tower shoots the nearer one" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        duel oneTower [ at Shieldbearer 1.5, at Footman 3.2, at Shieldbearer 3 ]
                            |> Game.steps 1
                            |> hit
                            |> Expect.equal [ ( Shieldbearer, False ), ( Footman, False ), ( Shieldbearer, True ) ]
        , Test.test "a shieldbearer out of range doesn't taunt: the tower shoots the footman in range" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        -- Progress 0.3 m is (0.8, 7.5), about 2.9 m away: out of range.
                        duel oneTower [ at Shieldbearer 0.3, at Footman 3 ]
                            |> Game.steps 1
                            |> hit
                            |> Expect.equal [ ( Shieldbearer, False ), ( Footman, True ) ]
        , Test.test "without a shieldbearer in range, the nearest unit is still shot" <|
            \_ ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        duel oneTower [ at Footman 1.5, at Ram 3 ]
                            |> Game.steps 1
                            |> hit
                            |> Expect.equal [ ( Footman, False ), ( Ram, True ) ]
        , Test.fuzz unitsFuzzer "whenever a shieldbearer is in range of a ready tower, the unit hit is a shieldbearer" <|
            \fieldUnits ->
                Fixtures.build oneTowerDefinition <|
                    \oneTower ->
                        let
                            before : Game
                            before =
                                duel oneTower fieldUnits

                            tauntInRange : Bool
                            tauntInRange =
                                Game.units before |> List.any (\unit -> unit.kind == Shieldbearer && inRange unit)

                            struck : List UnitKind
                            struck =
                                hitKinds before (Game.steps 1 before)
                        in
                        if tauntInRange then
                            struck |> Expect.equal [ Shieldbearer ]

                        else
                            struck |> List.member Shieldbearer |> Expect.equal False
        ]



-- HELPERS


{-| Two Roads with only the tower at (3, 6), next to the North lane's first
leg, offering footmen, rams and shieldbearers.
-}
oneTowerDefinition : Level.Definition
oneTowerDefinition =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads
        |> Level.definition
        |> (\definition -> { definition | units = [ Footman, Ram, Shieldbearer ] })


duel : Level -> List UnitSetup -> Game
duel oneTower fieldUnits =
    Game.assaultUnderWay
        { level = oneTower
        , seed = Random.initialSeed 42
        , budget = Level.budget oneTower
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


north : Lane
north =
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


{-| Each unit's kind, and whether it has lost HP.
-}
hit : Game -> List ( UnitKind, Bool )
hit game =
    Game.units game |> List.map (\unit -> ( unit.kind, Hp.left unit.hp < (Unit.stats unit.kind).maxHp ))


{-| The kinds of the units that lost HP (or died) between two states.
-}
hitKinds : Game -> Game -> List UnitKind
hitKinds before after =
    Game.units before
        |> List.filter
            (\unit ->
                case List.filter (\later -> later.id == unit.id) (Game.units after) of
                    later :: _ ->
                        Hp.left later.hp < Hp.left unit.hp

                    [] ->
                        True
            )
        |> List.map .kind


{-| Within the archer's 2.5 m of the tower at (3.5, 6.5).
-}
inRange : Unit -> Bool
inRange unit =
    let
        { x, y } =
            Point2d.toMeters (Battle.unitPosition unit)
    in
    sqrt ((x - 3.5) ^ 2 + (y - 6.5) ^ 2) <= 2.5


{-| Up to six units on the North lane near the tower. A unit is in range
from about 0.71 m to 5.29 m of progress. Positions within 0.2 m of either
edge are left out, because units walk a few centimeters before the tower
fires, so "in range" before the tick is still in range when it fires. All
are far from the keep, so a unit only leaves the field by dying.
-}
unitsFuzzer : Fuzzer (List UnitSetup)
unitsFuzzer =
    Fuzz.listOfLengthBetween 1
        6
        (Fuzz.map2 at
            (Fuzz.oneOfValues [ Footman, Ram, Shieldbearer ])
            (Fuzz.oneOf [ Fuzz.floatRange 0 0.5, Fuzz.floatRange 0.9 5.1, Fuzz.floatRange 5.5 7 ])
        )


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ oneTowerDefinition ]

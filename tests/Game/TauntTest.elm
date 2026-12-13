module Game.TauntTest exposing (suite)

{-| The shieldbearer's taunt: a tower with a shieldbearer in range must shoot
a shieldbearer (the nearest one), even when other units are nearer.
Otherwise towers shoot the nearest unit in range, as before.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Unit, UnitSetup)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Point2d
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the shieldbearer's taunt"
        [ fixturesAccepted
        , Test.test "the test level offers shieldbearers and has its one tower (the fallback isn't used)" <|
            \_ ->
                ( Level.units oneTower, List.map .tile (Level.towers oneTower) )
                    |> Expect.equal ( [ Footman, Ram, Shieldbearer ], [ ( 3, 6 ) ] )
        , Test.test "a tower shoots a shieldbearer in range even when a footman is nearer" <|
            \_ ->
                -- Tower at (3.5, 6.5). Progress 3 m is (3.5, 7.5), 1 m away;
                -- progress 1.5 m is (2.0, 7.5), about 1.8 m away.
                duel [ at Footman 3, at Shieldbearer 1.5 ]
                    |> Game.steps 1
                    |> hit
                    |> Expect.equal [ ( Footman, False ), ( Shieldbearer, True ) ]
        , Test.test "with two shieldbearers in range, the tower shoots the nearer one" <|
            \_ ->
                duel [ at Shieldbearer 1.5, at Footman 3.2, at Shieldbearer 3 ]
                    |> Game.steps 1
                    |> hit
                    |> Expect.equal [ ( Shieldbearer, False ), ( Footman, False ), ( Shieldbearer, True ) ]
        , Test.test "a shieldbearer out of range doesn't taunt: the tower shoots the footman in range" <|
            \_ ->
                -- Progress 0.3 m is (0.8, 7.5), about 2.9 m away: out of range.
                duel [ at Shieldbearer 0.3, at Footman 3 ]
                    |> Game.steps 1
                    |> hit
                    |> Expect.equal [ ( Shieldbearer, False ), ( Footman, True ) ]
        , Test.test "without a shieldbearer in range, the nearest unit is still shot" <|
            \_ ->
                duel [ at Footman 1.5, at Ram 3 ]
                    |> Game.steps 1
                    |> hit
                    |> Expect.equal [ ( Footman, False ), ( Ram, True ) ]
        , Test.fuzz unitsFuzzer "whenever a shieldbearer is in range of a ready tower, the unit hit is a shieldbearer" <|
            \fieldUnits ->
                let
                    before : Game
                    before =
                        duel fieldUnits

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
oneTower : Level
oneTower =
    Level.keepTowers (\site -> site.tile == ( 3, 6 )) Level.level
        |> Level.definition
        |> (\definition -> Level.fromDefinition { definition | units = [ Footman, Ram, Shieldbearer ] })
        |> Result.withDefault Level.level


duel : List UnitSetup -> Game
duel fieldUnits =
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
    Level.lanes Level.level |> List.head |> Maybe.withDefault { name = "", start = ( 0, 0 ), legs = [] }


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


{-| Each unit's kind, and whether it has lost HP.
-}
hit : Game -> List ( UnitKind, Bool )
hit game =
    Game.units game |> List.map (\unit -> ( unit.kind, unit.hp < (Unit.stats unit.kind).maxHp ))


{-| The kinds of the units that lost HP (or died) between two states.
-}
hitKinds : Game -> Game -> List UnitKind
hitKinds before after =
    Game.units before
        |> List.filter
            (\unit ->
                case List.filter (\later -> later.id == unit.id) (Game.units after) of
                    later :: _ ->
                        later.hp < unit.hp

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
            Point2d.toMeters (Game.unitPosition unit)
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
            [ ( "oneTower", oneTower /= Level.level )
            ]
                |> List.filter (Tuple.second >> not)
                |> List.map Tuple.first
                |> Expect.equal []

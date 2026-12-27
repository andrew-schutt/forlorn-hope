module Game.BallistaTest exposing (suite)

{-| The ballista: an anti-ram tower. It reaches further than the archer
tower and fires more slowly. Each bolt takes half the target's maximum HP
(rounded up), so every unit falls to two bolts and the costliest lose the
most (the owner's choice; see DECISIONS, Phase 5). It shoots the unit in
range with the most HP left (ties go to the nearer unit, then the lower
id).
A shieldbearer in range still taunts it (the owner's choice; see
DECISIONS, Phase 5).
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle exposing (Unit)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Damage(..), Targeting(..), TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Point2d
import Quantity
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the ballista"
        [ fixturesAccepted
        , Test.test "the test level has its one tower, a ballista, and offers every unit" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        ( Level.units oneBallista, List.map (\site -> ( site.tile, site.kind )) (Level.towers oneBallista) )
                            |> Expect.equal ( Unit.all, [ ( { column = 3, row = 6 }, Ballista ) ] )
        , Test.describe "its numbers fit its role"
            [ Test.test "it reaches further than the archer tower" <|
                \_ ->
                    ballista.range |> Quantity.greaterThan archer.range |> Expect.equal True
            , Test.test "each bolt takes half the target's maximum HP" <|
                \_ ->
                    (shootingOf Ballista).damage |> Expect.equal (ShareOfMaxHp { percent = 50 })
            , Test.test "it fires more slowly than the archer tower" <|
                \_ ->
                    Ticks.toInt (shootingOf Ballista).cooldownTicks |> Expect.greaterThan (Ticks.toInt (shootingOf Archer).cooldownTicks)
            , Test.test "it targets the unit with the most HP" <|
                \_ ->
                    (shootingOf Ballista).targeting |> Expect.equal MostHp
            ]
        , Test.describe "it is anti-ram: a bolt takes half a unit's maximum HP, rounded up, so the costliest units lose the most"
            (Unit.all
                |> List.map
                    (\kind ->
                        Test.test ("a bolt on a " ++ (Unit.stats kind).name ++ " at full HP") <|
                            \_ ->
                                Fixtures.build oneBallistaDefinition <|
                                    \oneBallista ->
                                        struckHp oneBallista [ at kind 3 (Unit.stats kind).maxHp ]
                                            |> Expect.equal [ ( kind, (Unit.stats kind).maxHp // 2 ) ]
                    )
            )
        , Test.test "a bolt does 60 to a ram (an archer's best hit is 12) but only 15 to a footman" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        ( struckHp oneBallista [ at Ram 3 120 ], struckHp oneBallista [ at Footman 3 30 ] )
                            |> Expect.equal ( [ ( Ram, 60 ) ], [ ( Footman, 15 ) ] )
        , Test.test "the bolt's damage goes by the kind's maximum HP, not the HP left: a wounded ram still loses 60" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        struckHp oneBallista [ at Ram 3 100 ]
                            |> Expect.equal [ ( Ram, 40 ) ]
        , Test.test "two bolts kill a ram at full HP, and a footman" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        -- Two seconds of walking keeps both in range: the ram to
                        -- 4.6 m, the footman (from 1 m) to 4.2 m.
                        ( duel oneBallista [ at Ram 3 120 ], duel oneBallista [ at Footman 1 30 ] )
                            |> Tuple.mapBoth (Game.steps (Ticks.toInt (shootingOf Ballista).cooldownTicks + 1) >> Game.units) (Game.steps (Ticks.toInt (shootingOf Ballista).cooldownTicks + 1) >> Game.units)
                            |> Expect.equal ( [], [] )
        , Test.test "it shoots a ram in range even when a footman is nearer" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        -- Tower at (3.5, 6.5). Progress 3 m is (3.5, 7.5), 1 m away;
                        -- progress 1 m is (1.5, 7.5), about 2.2 m away.
                        struck oneBallista [ at Ram 1 (Unit.stats Ram).maxHp, at Footman 3 (Unit.stats Footman).maxHp ]
                            |> Expect.equal [ ( Ram, True ), ( Footman, False ) ]
        , Test.test "it goes by HP left, not by kind: a wounded ram with less HP than a footman isn't the target" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        struck oneBallista [ at Ram 1 20, at Footman 3 30 ]
                            |> Expect.equal [ ( Ram, False ), ( Footman, True ) ]
        , Test.test "with two units on equal HP, it shoots the nearer one" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        struck oneBallista [ at Footman 1 30, at Footman 3 30 ]
                            |> Expect.equal [ ( Footman, False ), ( Footman, True ) ]
        , Test.test "it reaches a unit beyond the archer's range" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        -- Progress 0.3 m is (0.8, 7.5), about 2.9 m away: beyond
                        -- 2.5 m, within the ballista's reach.
                        struck oneBallista [ at Footman 0.3 30 ]
                            |> Expect.equal [ ( Footman, True ) ]
        , Test.test "a shieldbearer in range taunts it: shot instead of a ram with more HP" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        struck oneBallista [ at Ram 1 (Unit.stats Ram).maxHp, at Shieldbearer 3 (Unit.stats Shieldbearer).maxHp ]
                            |> Expect.equal [ ( Ram, False ), ( Shieldbearer, True ) ]
        , Test.test "with several shieldbearers in range, it shoots the one with the most HP" <|
            \_ ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        struck oneBallista [ at Shieldbearer 3 40, at Shieldbearer 1.5 70, at Ram 2 120 ]
                            |> Expect.equal [ ( Shieldbearer, False ), ( Shieldbearer, True ), ( Ram, False ) ]
        , Test.fuzz unitsFuzzer "without a shieldbearer in range, the unit hit has the most HP of the units in range" <|
            \fieldUnits ->
                Fixtures.build oneBallistaDefinition <|
                    \oneBallista ->
                        let
                            before : Game
                            before =
                                duel oneBallista fieldUnits

                            targets : List Unit
                            targets =
                                Game.units before |> List.filter inRange
                        in
                        case hitUnits before (Game.steps 1 before) of
                            [ target ] ->
                                let
                                    mostHp : Int
                                    mostHp =
                                        targets |> List.map (.hp >> Hp.left) |> List.maximum |> Maybe.withDefault 0
                                in
                                ( Hp.left target.hp, List.isEmpty targets ) |> Expect.equal ( mostHp, False )

                            others ->
                                ( List.length others, List.isEmpty targets ) |> Expect.equal ( 0, True )
        ]



-- HELPERS


ballista : Tower.Stats
ballista =
    Tower.stats Ballista


archer : Tower.Stats
archer =
    Tower.stats Archer


{-| A tower kind's shooting numbers. The fallback (cooldown 0, an
impossible roll, nearest first) makes every test that reads it fail.
-}
shootingOf : TowerKind -> Tower.Shooting
shootingOf kind =
    Tower.shooting kind
        |> Maybe.withDefault { cooldownTicks = Ticks.fromInt 0, damage = Roll { min = 1, max = 0 }, targeting = Nearest }


{-| Two Roads with only the tower at (3, 6), next to the North lane's
first leg, made a ballista; every unit on offer.
-}
oneBallistaDefinition : Level.Definition
oneBallistaDefinition =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads
        |> Level.definition
        |> (\definition ->
                { definition
                    | units = Unit.all
                    , towers = List.map (\site -> { site | kind = Ballista }) definition.towers
                }
           )


duel : Level -> List UnitSetup -> Game
duel oneBallista fieldUnits =
    Game.assaultUnderWay
        { level = oneBallista
        , seed = Random.initialSeed 42
        , budget = Level.budget oneBallista
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


north : Lane
north =
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


at : UnitKind -> Float -> Int -> UnitSetup
at kind meters hp =
    { kind = kind, lane = north, progress = Length.meters meters, hp = hp }


{-| Run one tick of a duel oneBallista; each unit's kind, and whether it lost HP (or
died) in that tick.
-}
struck : Level -> List UnitSetup -> List ( UnitKind, Bool )
struck oneBallista fieldUnits =
    let
        before : Game
        before =
            duel oneBallista fieldUnits

        hitIds : List Int
        hitIds =
            hitUnits before (Game.steps 1 before) |> List.map .id
    in
    Game.units before |> List.map (\unit -> ( unit.kind, List.member unit.id hitIds ))


{-| Run one tick of a duel oneBallista; each surviving unit's kind and HP left.
-}
struckHp : Level -> List UnitSetup -> List ( UnitKind, Int )
struckHp oneBallista fieldUnits =
    duel oneBallista fieldUnits |> Game.steps 1 |> Game.units |> List.map (\unit -> ( unit.kind, Hp.left unit.hp ))


{-| The units that lost HP (or died) between two states, as they were
before.
-}
hitUnits : Game -> Game -> List Unit
hitUnits before after =
    Game.units before
        |> List.filter
            (\unit ->
                case List.filter (\later -> later.id == unit.id) (Game.units after) of
                    later :: _ ->
                        Hp.left later.hp < Hp.left unit.hp

                    [] ->
                        True
            )


{-| Within the ballista's range of the tower at (3.5, 6.5).
-}
inRange : Unit -> Bool
inRange unit =
    let
        { x, y } =
            Point2d.toMeters (Battle.unitPosition unit)
    in
    sqrt ((x - 3.5) ^ 2 + (y - 6.5) ^ 2) <= Length.inMeters ballista.range


{-| Up to six footmen and rams on the North lane, with any HP (kept to
each kind's maximum). A unit is in the ballista's range up to about
6.35 m of progress; positions within 0.2 m of that edge are left out,
because units walk a few centimeters before the tower fires. All are far
from the keep.
-}
unitsFuzzer : Fuzzer (List UnitSetup)
unitsFuzzer =
    Fuzz.listOfLengthBetween 1
        6
        (Fuzz.map3 at
            (Fuzz.oneOfValues [ Footman, Ram ])
            (Fuzz.oneOf [ Fuzz.floatRange 0 6.15, Fuzz.floatRange 6.55 9 ])
            (Fuzz.intRange 1 120)
        )


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ oneBallistaDefinition ]

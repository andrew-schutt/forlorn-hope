module Game.CauldronTest exposing (suite)

{-| The oil cauldron: an anti-swarm tower. It reaches only a short way
and pours slowly, but each pour hits every living unit within its range,
each for its damage. A shieldbearer's taunt changes nothing: the pour
hits everyone in range anyway (the owner's choice; see DECISIONS, Phase
5). A pour shows one bolt, however many units it hits, so area damage
can't flood the bolt cap.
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
    Test.describe "the oil cauldron"
        [ fixturesAccepted
        , Test.test "the test level has its one tower, a cauldron, and offers every unit" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        ( Level.units oneCauldron, List.map (\site -> ( site.tile, site.kind )) (Level.towers oneCauldron) )
                            |> Expect.equal ( Unit.all, [ ( { column = 3, row = 6 }, Cauldron ) ] )
        , Test.describe "its numbers fit its role"
            [ Test.test "it reaches less far than the archer tower" <|
                \_ ->
                    cauldron.range |> Quantity.lessThan archer.range |> Expect.equal True
            , Test.test "it pours more slowly than the archer tower shoots" <|
                \_ ->
                    Ticks.toInt (shootingOf Cauldron).cooldownTicks |> Expect.greaterThan (Ticks.toInt (shootingOf Archer).cooldownTicks)
            , Test.test "it hits every unit in range" <|
                \_ ->
                    (shootingOf Cauldron).targeting |> Expect.equal Everyone
            , Test.test "each pour does a fixed amount to each unit, without drawing on the seed" <|
                \_ ->
                    case (shootingOf Cauldron).damage of
                        Fixed _ ->
                            Expect.pass

                        _ ->
                            Expect.fail "expected a fixed amount"
            ]
        , Test.test "one pour hits every unit in range, each for the pour's damage, and none out of range" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        -- Tower at (3.5, 6.5), 1 m from the lane. In range from
                        -- about 1.9 m to 4.1 m of progress.
                        lostHp oneCauldron [ at Footman 2.5, at Ram 3, at Footman 3.5, at Footman 1, at Footman 5 ]
                            |> Expect.equal [ pour, pour, pour, 0, 0 ]
        , Test.test "a shieldbearer in range doesn't change it: everyone in range is hit" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        lostHp oneCauldron [ at Shieldbearer 2.5, at Footman 3.5 ]
                            |> Expect.equal [ pour, pour ]
        , Test.test "a pour kills a scout outright when it does at least a scout's HP" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        duel oneCauldron [ at Scout 3 ]
                            |> Game.steps 1
                            |> Game.units
                            |> List.length
                            |> Expect.equal
                                (if pour >= (Unit.stats Scout).maxHp then
                                    0

                                 else
                                    1
                                )
        , Test.test "it waits, ready, while nobody is in range, and pours the tick someone arrives" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        -- From 1.8 m, a footman (1.6 m/s) is in range after about
                        -- 4 ticks.
                        duel oneCauldron [ at Footman 1.8 ]
                            |> Game.steps 10
                            |> Game.units
                            |> List.map (.hp >> Hp.left)
                            |> Expect.equal [ (Unit.stats Footman).maxHp - pour ]
        , Test.test "after a pour it waits its cooldown before the next" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        -- A ram at 2 m walks 0.8 m/s: still in range after 3 s.
                        ( duel oneCauldron [ at Ram 2 ] |> Game.steps (Ticks.toInt (shootingOf Cauldron).cooldownTicks) |> Game.units |> List.map (.hp >> Hp.left)
                        , duel oneCauldron [ at Ram 2 ] |> Game.steps (Ticks.toInt (shootingOf Cauldron).cooldownTicks + 1) |> Game.units |> List.map (.hp >> Hp.left)
                        )
                            |> Expect.equal ( [ 120 - pour ], [ 120 - 2 * pour ] )
        , Test.test "a pour on six units shows one bolt" <|
            \_ ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        duel oneCauldron (List.map (at Footman) [ 2, 2.4, 2.8, 3.2, 3.6, 4 ])
                            |> Game.steps 1
                            |> Game.shots
                            |> List.length
                            |> Expect.equal 1
        , Test.fuzz unitsFuzzer "with a ready cauldron, every unit in range loses the pour's damage (or dies) and no other unit loses HP" <|
            \fieldUnits ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        let
                            before : Game
                            before =
                                duel oneCauldron fieldUnits

                            after : Game
                            after =
                                Game.steps 1 before

                            expected : Unit -> Int
                            expected unit =
                                if inRange unit then
                                    max 0 (Hp.left unit.hp - pour)

                                else
                                    Hp.left unit.hp

                            hpAfter : Unit -> Int
                            hpAfter unit =
                                Game.units after |> List.filter (\later -> later.id == unit.id) |> List.head |> Maybe.map (.hp >> Hp.left) |> Maybe.withDefault 0
                        in
                        Game.units before
                            |> List.map (\unit -> ( unit.id, hpAfter unit ))
                            |> Expect.equal (Game.units before |> List.map (\unit -> ( unit.id, expected unit )))
        , Test.fuzz (Fuzz.intRange 1 60) "however many units a pour hits, it adds exactly one bolt" <|
            \count ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        duel oneCauldron (List.map (\i -> at Footman (2 + toFloat (modBy 20 i) / 10)) (List.range 1 count))
                            |> Game.steps 1
                            |> Game.shots
                            |> List.length
                            |> Expect.equal 1
        , Test.fuzz (Fuzz.intRange 1 60) "with the bolt cap already full, a pour on any number of units keeps it full: the oldest bolt makes way for the pour's one" <|
            \count ->
                Fixtures.build oneCauldronDefinition <|
                    \oneCauldron ->
                        Game.assaultUnderWay
                            { level = oneCauldron
                            , seed = Random.initialSeed 42
                            , budget = Level.budget oneCauldron
                            , keepHp = 100
                            , units = List.map (\i -> at Footman (2 + toFloat (modBy 20 i) / 10)) (List.range 1 count)
                            , waiting = []
                            , shots = List.repeat Battle.maxShots { from = Point2d.meters 0 0, to = Point2d.meters 1 1, ticksLeft = Ticks.fromInt 8, look = Battle.Arrow }
                            }
                            |> Game.steps 1
                            |> Game.shots
                            |> (\shots -> ( List.length shots, List.filter (\shot -> shot.from == Point2d.meters 3.5 6.5) shots |> List.length ))
                            |> Expect.equal ( Battle.maxShots, 1 )
        ]



-- HELPERS


cauldron : Tower.Stats
cauldron =
    Tower.stats Cauldron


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


{-| What one pour does to each unit it hits.
-}
pour : Int
pour =
    case (shootingOf Cauldron).damage of
        Fixed amount ->
            amount

        _ ->
            0


{-| Two Roads with only the tower at (3, 6), next to the North lane's
first leg, made a cauldron; every unit on offer.
-}
oneCauldronDefinition : Level.Definition
oneCauldronDefinition =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads
        |> Level.definition
        |> (\definition ->
                { definition
                    | units = Unit.all
                    , towers = List.map (\site -> { site | kind = Cauldron }) definition.towers
                }
           )


duel : Level -> List UnitSetup -> Game
duel oneCauldron fieldUnits =
    Game.assaultUnderWay
        { level = oneCauldron
        , seed = Random.initialSeed 42
        , budget = Level.budget oneCauldron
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


{-| Run one tick of a duel oneCauldron; the HP each unit lost (all of it if it died),
in the order given.
-}
lostHp : Level -> List UnitSetup -> List Int
lostHp oneCauldron fieldUnits =
    let
        before : Game
        before =
            duel oneCauldron fieldUnits

        after : Game
        after =
            Game.steps 1 before
    in
    Game.units before
        |> List.map
            (\unit ->
                Hp.left unit.hp - (Game.units after |> List.filter (\later -> later.id == unit.id) |> List.head |> Maybe.map (.hp >> Hp.left) |> Maybe.withDefault 0)
            )


{-| Within the cauldron's range of the tower at (3.5, 6.5).
-}
inRange : Unit -> Bool
inRange unit =
    let
        { x, y } =
            Point2d.toMeters (Battle.unitPosition unit)
    in
    sqrt ((x - 3.5) ^ 2 + (y - 6.5) ^ 2) <= Length.inMeters cauldron.range


{-| Up to eight footmen and rams on the North lane, with any HP. A unit is
in range from about 1.88 m to 4.12 m of progress; positions within 0.1 m
of either edge are left out, because units walk a few centimeters before
the tower pours. Units start where they are, so a unit placed in range
is still in range when the cauldron pours that tick.
-}
unitsFuzzer : Fuzzer (List UnitSetup)
unitsFuzzer =
    Fuzz.listOfLengthBetween 1
        8
        (Fuzz.map3 (\kind meters hp -> { kind = kind, lane = north, progress = Length.meters meters, hp = hp })
            (Fuzz.oneOfValues [ Footman, Ram ])
            (Fuzz.oneOf [ Fuzz.floatRange 0 1.75, Fuzz.floatRange 2 4, Fuzz.floatRange 4.25 7 ])
            (Fuzz.intRange 1 120)
        )


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ oneCauldronDefinition ]

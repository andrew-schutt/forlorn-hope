module Game.PriestTest exposing (suite)

{-| The war priest heals every other living unit within its reach, as it
walks, whenever its ability cooldown is ready and someone near is hurt.
It never heals itself, two priests' heals stack, and nobody is healed
above their kind's maximum HP.
-}

import Expect
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the war priest"
        [ Test.test "the test levels offer every unit and have the towers they say" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        Fixtures.build archerLevelDefinition <|
                            \archerLevel ->
                                [ quietLevel, archerLevel ]
                                    |> List.map (\level -> ( Level.units level, List.map .tile (Level.towers level) ))
                                    |> Expect.equal [ ( Unit.all, [] ), ( Unit.all, [ { column = 3, row = 6 } ] ) ]
        , Test.test "the starting numbers: cost 30, 50 HP, 1.2 m/s, 5 to the keep, heals within 1 m" <|
            \_ ->
                let
                    stats : Unit.Stats
                    stats =
                        Unit.stats Priest
                in
                ( ( stats.name, stats.cost, stats.maxHp )
                , ( stats.speed, stats.keepDamage )
                , Maybe.map .range (Unit.healing (Unit.stats Priest))
                )
                    |> Expect.equal
                        ( ( "War priest", 30, 50 )
                        , ( (Unit.stats Shieldbearer).speed, 5 )
                        , Just (Length.meters 1)
                        )
        , Test.test "the heal is sensible: at least 1 HP, a cooldown of at least one tick, and less than a footman's HP" <|
            \_ ->
                Unit.healing (Unit.stats Priest)
                    |> Maybe.map (\numbers -> numbers.amount >= 1 && Ticks.toInt numbers.cooldownTicks >= 1 && numbers.amount < (Unit.stats Footman).maxHp)
                    |> Expect.equal (Just True)
        , Test.test "only the priest heals" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> Unit.healing (Unit.stats kind) /= Nothing)
                    |> Expect.equal [ Priest ]
        , Test.test "a hurt footman beside a priest gains the heal amount on the first tick" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, footmanAt 2.5 10 ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 50, 10 + heal.amount ]
        , Test.test "nobody is healed above their kind's max HP" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, footmanAt 2.5 (footmanMax - 1) ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 50, footmanMax ]
        , Test.test "a priest never heals itself" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ { kind = Priest, lane = north, progress = Length.meters 2, hp = 20 } ]
                            |> Game.steps (Ticks.toInt heal.cooldownTicks * 3)
                            |> hps
                            |> Expect.equal [ 20 ]
        , Test.test "a unit more than 1 m away isn't healed" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, footmanAt 3.3 10 ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 50, 10 ]
        , Test.test "a unit on another lane, far away, isn't healed" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, { kind = Footman, lane = south, progress = Length.meters 2, hp = 10 } ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 50, 10 ]
        , Test.test "one heal reaches every hurt unit in range at once, behind and ahead" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ footmanAt 1.5 10, priestAt 2, footmanAt 2.5 12, { kind = Ram, lane = north, progress = Length.meters 2.8, hp = 40 } ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 10 + heal.amount, 50, 12 + heal.amount, 40 + heal.amount ]
        , Test.test "two priests' heals stack, and they heal each other" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel
                            [ { kind = Priest, lane = north, progress = Length.meters 2, hp = 20 }
                            , { kind = Priest, lane = north, progress = Length.meters 2.4, hp = 20 }
                            , footmanAt 2.2 5
                            ]
                            |> Game.steps 1
                            |> hps
                            |> Expect.equal [ 20 + heal.amount, 20 + heal.amount, 5 + 2 * heal.amount ]
        , Test.test "it heals again only after its cooldown: twice in cooldown + 1 ticks, once in cooldown ticks" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        ( quiet quietLevel [ priestAt 2, footmanAt 2.3 2 ] |> Game.steps (Ticks.toInt heal.cooldownTicks) |> hps
                        , quiet quietLevel [ priestAt 2, footmanAt 2.3 2 ] |> Game.steps (Ticks.toInt heal.cooldownTicks + 1) |> hps
                        )
                            |> Expect.equal ( [ 50, 2 + heal.amount ], [ 50, 2 + 2 * heal.amount ] )
        , Test.test "with nobody hurt it doesn't spend its heal: it stays ready" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, footmanAt 2.3 footmanMax ]
                            |> Game.steps 10
                            |> Game.units
                            |> List.map .ability
                            |> Expect.equal [ Battle.Heals heal Ticks.zero, Battle.NoTimedAbility ]
        , Test.test "it keeps walking while it heals" <|
            \_ ->
                Fixtures.build quietLevelDefinition <|
                    \quietLevel ->
                        quiet quietLevel [ priestAt 2, footmanAt 2.2 5 ]
                            |> Game.steps 30
                            |> Game.units
                            |> List.map (.progress >> Quantity.greaterThan (Length.meters 2.4))
                            |> Expect.equal [ True, True ]
        , Test.test "a heal comes before the towers fire: a footman at 8 HP beside a priest survives an archer's hit (8-12) that kills it alone" <|
            \_ ->
                Fixtures.build archerLevelDefinition <|
                    \archerLevel ->
                        -- The archer shoots the nearest unit, the footman. Healed
                        -- first, it has 8 + amount (more than 12, for any heal of
                        -- 5 or more) when the hit lands.
                        ( heal.amount >= 5
                        , onArcherLevel archerLevel [ priestAt 2.8, footmanAt 3 8 ] |> Game.steps 1 |> Game.units |> List.map .kind
                        , onArcherLevel archerLevel [ footmanAt 3 8 ] |> Game.steps 1 |> Game.units |> List.map .kind
                        )
                            |> Expect.equal ( True, [ Priest, Footman ], [] )
        ]



-- HELPERS


heal : { range : Length.Length, amount : Int, cooldownTicks : Ticks.Ticks }
heal =
    Unit.healing (Unit.stats Priest)
        |> Maybe.withDefault { range = Length.meters 0, amount = 0, cooldownTicks = Ticks.fromInt 1 }


footmanMax : Int
footmanMax =
    (Unit.stats Footman).maxHp


{-| An assault on a level with these units on the field.
-}
battleOn : Level -> List UnitSetup -> Game
battleOn level units =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 42
        , budget = 0
        , keepHp = 100
        , units = units
        , waiting = []
        , shots = []
        }


offeringEveryUnit : Level.Definition -> Level.Definition
offeringEveryUnit definition =
    { definition | units = Unit.all }


{-| Two Roads with no towers, so only healing changes HP.
-}
quietLevelDefinition : Level.Definition
quietLevelDefinition =
    Level.keepTowers (\_ -> False) Levels.twoRoads
        |> Level.definition
        |> offeringEveryUnit


{-| Two Roads with only the archer tower at (3, 6), beside the North lane.
-}
archerLevelDefinition : Level.Definition
archerLevelDefinition =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads
        |> Level.definition
        |> offeringEveryUnit


quiet : Level -> List UnitSetup -> Game
quiet quietLevel units =
    battleOn quietLevel units


onArcherLevel : Level -> List UnitSetup -> Game
onArcherLevel archerLevel units =
    battleOn archerLevel units


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


priestAt : Float -> UnitSetup
priestAt meters =
    { kind = Priest, lane = north, progress = Length.meters meters, hp = (Unit.stats Priest).maxHp }


footmanAt : Float -> Int -> UnitSetup
footmanAt meters hp =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = hp }


hps : Game -> List Int
hps =
    Game.units >> List.map (.hp >> Hp.left)

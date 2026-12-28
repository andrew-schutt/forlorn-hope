module Game.ArmoryTest exposing (suite)

{-| The armory: what each upgrade changes, what training costs, and that a
trained unit fights with its upgraded numbers.
-}

import Expect exposing (Expectation)
import Fuzz
import Game exposing (Game)
import Game.Armory as Armory exposing (Change(..), Choice(..), Step(..), Training(..), Upgrades)
import Game.Battle as Battle
import Game.Hp as Hp
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.Unit as Unit exposing (Ability(..), Stats, UnitKind(..))
import Length
import Random
import Set
import Speed
import Support.Armory exposing (everyTraining, trainedIn, upgradesFuzzer)
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Armory"
        [ stats, buying, inBattle ]


stats : Test
stats =
    Test.describe "what upgrades change"
        [ Test.test "an untrained army has every kind's own numbers" <|
            \_ ->
                List.map (Armory.stats Armory.untrained) Unit.all
                    |> Expect.equal (List.map Unit.stats Unit.all)
        , Test.test "every upgrade makes its unit better at exactly the one thing it says, by as much as it says" <|
            \_ ->
                everyUpgrade
                    |> List.filterMap
                        (\( kind, step, choice ) ->
                            let
                                before : Upgrades
                                before =
                                    case step of
                                        First ->
                                            Armory.untrained

                                        Second ->
                                            trainedIn kind (OneStep Former)

                                measured : List ( String, Float )
                                measured =
                                    List.map2 (\( name, old ) ( _, new ) -> ( name, toFloat (round ((new - old) * 1000)) / 1000 ))
                                        (measures (Armory.stats before kind))
                                        (measures (Armory.stats (Armory.choose kind step choice before) kind))
                                        |> List.filter (\( _, difference ) -> difference /= 0)
                            in
                            if measured == [ promised (Armory.upgrade kind step choice).change ] then
                                Nothing

                            else
                                Just ( (Armory.upgrade kind step choice).name, measured )
                        )
                    |> Expect.equal []
        , Test.test "a step's two upgrades change different things" <|
            \_ ->
                List.concatMap (\kind -> [ ( kind, First ), ( kind, Second ) ]) Unit.all
                    |> List.filter
                        (\( kind, step ) ->
                            Tuple.first (promised (Armory.upgrade kind step Former).change)
                                == Tuple.first (promised (Armory.upgrade kind step Latter).change)
                        )
                    |> Expect.equal []
        , Test.test "every upgrade has a name of its own" <|
            \_ ->
                let
                    names : List String
                    names =
                        List.map (\( kind, step, choice ) -> (Armory.upgrade kind step choice).name) everyUpgrade
                in
                names
                    |> List.filter (\name -> List.length (List.filter ((==) name) names) /= 1 || String.isEmpty name)
                    |> Expect.equal []
        , Test.fuzz upgradesFuzzer "no training changes a unit's name or cost, or makes any number worse" <|
            \upgrades ->
                Unit.all
                    |> List.filter
                        (\kind ->
                            let
                                trained : Stats
                                trained =
                                    Armory.stats upgrades kind
                            in
                            (trained.name /= (Unit.stats kind).name)
                                || (trained.cost /= (Unit.stats kind).cost)
                                || List.any identity (List.map2 (\( _, old ) ( _, new ) -> new < old) (measures (Unit.stats kind)) (measures trained))
                        )
                    |> Expect.equal []
        , Test.test "training one kind changes no other" <|
            \_ ->
                Unit.all
                    |> List.concatMap (\kind -> List.map (Tuple.pair kind) everyTraining)
                    |> List.filter
                        (\( kind, training ) ->
                            List.any (\other -> other /= kind && Armory.stats (trainedIn kind training) other /= Unit.stats other) Unit.all
                        )
                    |> Expect.equal []
        , Test.test "the priest's description follows its training" <|
            \_ ->
                Unit.describe (Armory.stats (trainedIn Priest (OneStep Former)) Priest)
                    |> Expect.equal "Heals the units just ahead and behind (within 1 m) by 9 HP a second."
        ]


buying : Test
buying =
    Test.describe "choosing and giving up steps"
        [ Test.test "the second step needs the first" <|
            \_ ->
                Armory.choose Ram Second Former Armory.untrained
                    |> Expect.equal Armory.untrained
        , Test.test "swapping the first step keeps the second" <|
            \_ ->
                trainedIn Ram (TwoSteps Former Latter)
                    |> Armory.choose Ram First Latter
                    |> Armory.training Ram
                    |> Expect.equal (TwoSteps Latter Latter)
        , Test.test "swapping the second step keeps the first" <|
            \_ ->
                trainedIn Ram (TwoSteps Former Latter)
                    |> Armory.choose Ram Second Former
                    |> Armory.training Ram
                    |> Expect.equal (TwoSteps Former Former)
        , Test.test "giving up the second step keeps the first; giving up the first gives up both" <|
            \_ ->
                [ Second, First ]
                    |> List.map (\step -> trainedIn Ram (TwoSteps Former Latter) |> Armory.undo Ram step |> Armory.training Ram)
                    |> Expect.equal [ OneStep Former, Untrained ]
        , Test.test "a first step costs 3 and a second 5, whichever upgrade is chosen; no training costs nothing" <|
            \_ ->
                List.map (\training -> Armory.cost (trainedIn Scout training)) everyTraining
                    |> Expect.equal [ 0, 3, 3, 8, 8, 8, 8 ]
        , Test.test "every step of every kind costs 13 less than the campaign can pay (3 a level)" <|
            \_ ->
                List.foldl (\kind -> Armory.withTraining kind (TwoSteps Former Former)) Armory.untrained Unit.all
                    |> Armory.cost
                    |> Expect.equal (3 * List.length Levels.all - 13)
        , Test.fuzz (Fuzz.map3 (\upgrades kind step -> ( upgrades, kind, step )) upgradesFuzzer (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues [ First, Second ])) "giving up a step never costs renown, and neither does swapping one already had" <|
            \( upgrades, kind, step ) ->
                Expect.all
                    [ \_ -> Armory.cost (Armory.undo kind step upgrades) |> Expect.atMost (Armory.cost upgrades)
                    , \_ ->
                        Armory.choose kind step Former upgrades
                            |> Armory.choose kind step Latter
                            |> Armory.cost
                            |> Expect.equal (Armory.cost (Armory.choose kind step Former upgrades))
                    ]
                    ()
        ]


{-| Behaviour, not only numbers: each of these fails if the battle reads a
kind's own numbers where it should read the unit's.
-}
inBattle : Test
inBattle =
    Test.describe "a trained unit in battle"
        [ Test.test "HP: a footman in padded coats enters with 40 HP" <|
            \_ ->
                onLevel identity <|
                    \level ->
                        sent (OneStep Former) Footman level
                            |> Game.steps 1
                            |> Game.units
                            |> List.map (\unit -> ( Hp.left unit.hp, Hp.most unit.hp ))
                            |> Expect.equal [ ( 40, 40 ) ]
        , Test.test "speed: a footman with a light pack walks 1.9 m in a second" <|
            \_ ->
                onLevel identity <|
                    \level ->
                        sent (OneStep Latter) Footman level
                            |> Game.steps 1
                            |> Game.steps 60
                            |> Game.units
                            |> List.map (\unit -> round (Length.inMeters unit.progress * 1000))
                            |> Expect.equal [ 1900 ]
        , Test.test "keep damage: a footman with a sharp sword takes 13 HP off the keep" <|
            \_ ->
                onLevel identity <|
                    \level ->
                        sent (TwoSteps Former Former) Footman level
                            |> Game.steps 1000
                            |> Game.keepHp
                            |> Expect.equal (Level.keepHp level - 13)
        , Test.test "gate damage: a ram with an iron head hits a gate for 45" <|
            \_ ->
                onLevel (\definition -> { definition | gates = [ { tile = { column = 3, row = 3 }, hp = 500 } ] }) <|
                    \level ->
                        sent (OneStep Former) Ram level
                            |> untilChanged (Game.gates >> List.map (.hp >> Hp.left))
                            |> Expect.equal [ 455 ]
        , Test.test "strikes: a ram with long ropes hits a gate again after 45 ticks, not 60" <|
            \_ ->
                onLevel (\definition -> { definition | gates = [ { tile = { column = 3, row = 3 }, hp = 500 } ] }) <|
                    \level ->
                        sent (TwoSteps Latter Latter) Ram level
                            |> stepUntil (\game -> List.any (\gate -> Hp.left gate.hp == 470) (Game.gates game))
                            |> Game.steps 44
                            |> (\game -> List.map (Game.gates >> List.map (.hp >> Hp.left)) [ game, Game.steps 1 game ])
                            |> Expect.equal [ [ 470 ], [ 440 ] ]
        , Test.test "tower damage: a sapper with a steel pick hits a tower for 35" <|
            \_ ->
                onLevel withLookout <|
                    \level ->
                        sent (OneStep Former) Sapper level
                            |> towerHpLost
                            |> Expect.equal 35
        , Test.test "shell damage: heavy stones hit a tower for 35" <|
            \_ ->
                onLevel withLookout <|
                    \level ->
                        sent (OneStep Former) Catapult level
                            |> towerHpLost
                            |> Expect.equal 35
        , Test.test "shell range: a catapult with a long arm hits from 4.25 m, not 3.5 m" <|
            \_ ->
                onLevel withLookout <|
                    \level ->
                        [ OneStep Latter, Untrained ]
                            |> List.map (\training -> firstHitAt (sent training Catapult level))
                            |> List.map2 (\range distance -> distance <= range && distance > range - 0.02) [ 4.25, 3.5 ]
                            |> Expect.equal [ True, True ]
        , Test.test "reload: a drilled crew's next shell comes 66 ticks after the last, not 90" <|
            \_ ->
                onLevel withLookout <|
                    \level ->
                        sent (TwoSteps Latter Former) Catapult level
                            |> stepUntil (\game -> towerHpOf game /= Nothing && towerHpOf game /= Just (fullTowerHp level))
                            |> Game.units
                            |> List.map
                                (\unit ->
                                    case unit.ability of
                                        Battle.Shells _ reload ->
                                            Ticks.toInt reload

                                        _ ->
                                            0
                                )
                            |> Expect.equal [ 66 ]
        , Test.test "healing: a priest with strong prayers heals for 9" <|
            \_ ->
                onLevel withArcher <|
                    \level ->
                        -- The first heal lands on the shieldbearer the archer
                        -- hurt: its HP goes up by 9, or to full.
                        Game.initWith (trainedIn Priest (OneStep Former)) level (Random.initialSeed 1)
                            |> deployAll [ Shieldbearer, Priest ]
                            |> Game.startAssault
                            |> biggestRise 1200
                            |> Expect.equal 9
        , Test.test "healing range: a priest with loud prayers heals a footman pulling ahead of it, out of reach of the usual 1 m" <|
            \_ ->
                onLevel withArcher <|
                    \level ->
                        [ OneStep Latter, Untrained ]
                            |> List.map
                                (\given ->
                                    Game.initWith (trainedIn Priest given) level (Random.initialSeed 1)
                                        |> deployAll [ Footman, Priest ]
                                        |> Game.startAssault
                                        |> biggestRise 1200
                                )
                            |> Expect.equal [ 6, 0 ]
        , Test.test "a ballista takes half of the upgraded maximum: 60 more HP off a ram with a covered roof is 70, not 60" <|
            \_ ->
                onLevel (\definition -> { definition | towers = [ { tile = { column = 3, row = 5 }, kind = Ballista, rank = RankOne } ] }) <|
                    \level ->
                        sent (OneStep Latter) Ram level
                            |> untilChanged (Game.units >> List.map (.hp >> Hp.left))
                            |> Expect.equal [ 70 ]
        , Test.test "the player reads what each upgrade adds, and the number before and after" <|
            \_ ->
                [ ( Ram, First, Former ), ( Ram, Second, Latter ), ( Shieldbearer, First, Latter ), ( Sapper, First, Former ), ( Catapult, First, Former ), ( Catapult, First, Latter ), ( Catapult, Second, Former ), ( Priest, First, Former ), ( Priest, First, Latter ) ]
                    |> List.map (\( kind, step, choice ) -> Armory.describe kind (Armory.upgrade kind step choice).change)
                    |> Expect.equal
                        [ "+15 damage to gates (30 → 45)"
                        , "Less time between strikes (1 s → 0.75 s)"
                        , "+0.3 speed (1.2 → 1.5)"
                        , "+10 damage to towers (25 → 35)"
                        , "+10 damage a shell (25 → 35)"
                        , "Shells reach further (3.5 m → 4.25 m)"
                        , "Less time between shells (1.5 s → 1.1 s)"
                        , "+3 HP a heal (6 → 9)"
                        , "Heals further away (1 m → 1.5 m)"
                        ]
        , Test.test "no two of a kind's upgrades change the same number, so a before and after is right whatever else is chosen" <|
            \_ ->
                Unit.all
                    |> List.filter
                        (\kind ->
                            everyUpgrade
                                |> List.filter (\( of_, _, _ ) -> of_ == kind)
                                |> List.map (\( of_, step, choice ) -> Tuple.first (promised (Armory.upgrade of_ step choice).change))
                                |> (\changed -> Set.size (Set.fromList changed) /= 4)
                        )
                    |> Expect.equal []
        , Test.test "restarting keeps the army's training" <|
            \_ ->
                onLevel identity <|
                    \level ->
                        Game.initWith (trainedIn Footman (OneStep Former)) level (Random.initialSeed 1)
                            |> Game.restart
                            |> Game.unitStats Footman
                            |> .maxHp
                            |> Expect.equal 40
        ]



-- HELPERS


everyUpgrade : List ( UnitKind, Step, Choice )
everyUpgrade =
    Unit.all
        |> List.concatMap (\kind -> List.map (Tuple.pair kind) [ First, Second ])
        |> List.concatMap (\( kind, step ) -> [ ( kind, step, Former ), ( kind, step, Latter ) ])


{-| Everything about a unit an upgrade could change, bigger being better.
-}
measures : Stats -> List ( String, Float )
measures given =
    [ ( "HP", toFloat given.maxHp )
    , ( "speed", Speed.inMetersPerSecond given.speed )
    , ( "keep", toFloat given.keepDamage )
    , ( "gate", toFloat given.gateDamage )
    , ( "strikes", negate (toFloat (Ticks.toInt given.attackCooldownTicks)) )
    ]
        ++ (case given.ability of
                NoAbility ->
                    []

                Taunt ->
                    []

                Sap sap ->
                    [ ( "tower", toFloat sap.towerDamage ) ]

                Shell shell ->
                    [ ( "shell", toFloat shell.damage ), ( "shell range", Length.inMeters shell.range ), ( "reload", negate (toFloat (Ticks.toInt shell.cooldownTicks)) ) ]

                Heal heal ->
                    [ ( "heal", toFloat heal.amount ), ( "heal range", Length.inMeters heal.range ), ( "heal wait", negate (toFloat (Ticks.toInt heal.cooldownTicks)) ) ]
           )


promised : Change -> ( String, Float )
promised change =
    case change of
        MoreHp more ->
            ( "HP", toFloat more )

        MoreSpeed more ->
            ( "speed", more )

        MoreKeepDamage more ->
            ( "keep", toFloat more )

        MoreGateDamage more ->
            ( "gate", toFloat more )

        FasterStrikes fewer ->
            ( "strikes", toFloat fewer )

        MoreTowerDamage more ->
            ( "tower", toFloat more )

        MoreShellDamage more ->
            ( "shell", toFloat more )

        MoreShellRange more ->
            ( "shell range", more )

        FasterReload fewer ->
            ( "reload", toFloat fewer )

        MoreHealing more ->
            ( "heal", toFloat more )

        MoreHealingRange more ->
            ( "heal range", more )


{-| The Approach (one straight road, 9 m long) with no towers, offering
every unit, changed as given.
-}
onLevel : (Level.Definition -> Level.Definition) -> (Level -> Expectation) -> Expectation
onLevel change =
    let
        approach : Level.Definition
        approach =
            Level.definition Levels.approach
    in
    Fixtures.build (change { approach | towers = [], units = Unit.all, budget = 1000 })


{-| A lookout beside the road: it stands there and never shoots.
-}
withLookout : Level.Definition -> Level.Definition
withLookout definition =
    { definition | towers = [ { tile = { column = 6, row = 4 }, kind = Lookout, rank = RankOne } ] }


withArcher : Level.Definition -> Level.Definition
withArcher definition =
    { definition | towers = [ { tile = { column = 5, row = 4 }, kind = Archer, rank = RankOne } ] }


{-| One unit of this kind, its kind trained this far, on its way.
-}
sent : Training -> UnitKind -> Level -> Game
sent training kind level =
    Game.initWith (trainedIn kind training) level (Random.initialSeed 1)
        |> deployAll [ kind ]
        |> Game.startAssault


deployAll : List UnitKind -> Game -> Game
deployAll kinds game =
    List.foldl (\kind -> Game.deploy kind (Level.firstLane (Game.level game))) game kinds


stepUntil : (Game -> Bool) -> Game -> Game
stepUntil done =
    let
        go : Int -> Game -> Game
        go left game =
            if left <= 0 || done game then
                game

            else
                go (left - 1) (Game.steps 1 game)
    in
    go 2000


{-| What `look` shows as soon as it differs from its first look with a unit
on the field.
-}
untilChanged : (Game -> List Int) -> Game -> List Int
untilChanged look game =
    let
        entered : Game
        entered =
            Game.steps 1 game
    in
    stepUntil (\now -> look now /= look entered) entered |> look


towerHpOf : Game -> Maybe Int
towerHpOf game =
    case List.map .condition (Game.towers game) of
        [ Battle.Standing standing ] ->
            Just (Hp.left standing.hp)

        _ ->
            Nothing


fullTowerHp : Level -> Int
fullTowerHp level =
    towerHpOf (Game.init level (Random.initialSeed 1)) |> Maybe.withDefault 0


towerHpLost : Game -> Int
towerHpLost game =
    fullTowerHp (Game.level game)
        - (stepUntil (\now -> towerHpOf now /= towerHpOf game) game |> towerHpOf |> Maybe.withDefault 0)


{-| How far from the lookout's tile the lone unit is when it first hits it.
-}
firstHitAt : Game -> Float
firstHitAt game =
    stepUntil (\now -> towerHpOf now /= towerHpOf game) game
        |> Game.units
        |> List.map (\unit -> sqrt ((6 - Length.inMeters unit.progress) ^ 2 + 1))
        |> List.sum


{-| The most any unit's HP rises in one tick, over this many ticks.
-}
biggestRise : Int -> Game -> Int
biggestRise ticks game =
    let
        go : Int -> Int -> Game -> Int
        go left best now =
            if left <= 0 then
                best

            else
                let
                    next : Game
                    next =
                        Game.steps 1 now

                    rises : List Int
                    rises =
                        List.concatMap
                            (\unit ->
                                Game.units now
                                    |> List.filter (\earlier -> earlier.id == unit.id)
                                    |> List.map (\earlier -> Hp.left unit.hp - Hp.left earlier.hp)
                            )
                            (Game.units next)
                in
                go (left - 1) (max best (Maybe.withDefault 0 (List.maximum rises))) next
    in
    go ticks 0 game

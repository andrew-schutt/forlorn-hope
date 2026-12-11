module GameTest exposing (suite)

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Status(..), Unit)
import Game.Clock as Clock
import Game.Level as Level exposing (Lane, Level)
import Game.Tower
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Speed
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "Game"
        [ deploying
        , startingTheAssault
        , walking
        , invariants
        , waveInvariants
        ]


deploying : Test
deploying =
    Test.describe "deploying"
        [ Test.test "a new game starts in planning with the starting budget and nothing ordered" <|
            \_ ->
                newGame
                    |> Expect.all
                        [ Game.budget >> Expect.equal (Level.budget Level.level)
                        , Game.status >> Expect.equal Planning
                        , Game.waiting >> Expect.equal []
                        ]
        , Test.test "the starting budget comes from the level" <|
            \_ ->
                Game.init (Level.withBudget 55 Level.level) (Random.initialSeed 1)
                    |> Game.budget
                    |> Expect.equal 55
        , Test.test "deploying spends the unit's cost" <|
            \_ ->
                newGame
                    |> Game.deploy Ram north
                    |> Game.budget
                    |> Expect.equal (Level.budget Level.level - (Unit.stats Ram).cost)
        , Test.test "deploying while planning queues the order; nothing walks yet" <|
            \_ ->
                newGame
                    |> Game.deploy Footman north
                    |> Game.deploy Ram south
                    |> Game.steps 30
                    |> Expect.all
                        [ Game.status >> Expect.equal Planning
                        , Game.waiting
                            >> Expect.equal
                                [ { kind = Footman, lane = north }
                                , { kind = Ram, lane = south }
                                ]
                        , units >> Expect.equal []
                        ]
        , Test.test "a unit the player can't afford is not deployed and costs nothing" <|
            \_ ->
                let
                    broke : Game
                    broke =
                        gameWithBudget ((Unit.stats Ram).cost - 1)
                in
                Game.deploy Ram north broke
                    |> Expect.equal broke
        , Test.test "deploying to a lane that isn't in the level does nothing" <|
            \_ ->
                newGame
                    |> Game.deploy Footman { name = "Nowhere", start = ( 0, 0 ), legs = [ ( Level.East, 3 ) ] }
                    |> Expect.equal newGame
        , Test.test "canAfford compares the unit's cost with the budget" <|
            \_ ->
                ( Game.canAfford Ram (gameWithBudget 30)
                , Game.canAfford Ram (gameWithBudget 29)
                )
                    |> Expect.equal ( True, False )
        , Test.test "canDeploy is false once the game is over, even with budget left" <|
            \_ ->
                let
                    -- One footman a step from the keep, which has 1 HP left.
                    over : Game
                    over =
                        Game.assaultUnderWay
                            { level = Level.level
                            , seed = Random.initialSeed 7
                            , budget = Level.budget Level.level
                            , keepHp = 1
                            , units = [ { kind = Footman, lane = north, progress = Level.laneLength north, hp = 1 } ]
                            , waiting = []
                            , shots = []
                            }
                            |> Game.steps 1
                in
                ( Game.canDeploy Footman newGame, Game.canDeploy Footman over, Game.status over )
                    |> Expect.equal ( True, False, Over Game.Victory )
        , Test.test "restarting gives a fresh game on the same level, seeded from the old game" <|
            \_ ->
                let
                    played : Game
                    played =
                        newGame |> Game.deploy Ram north |> Game.startAssault |> Game.steps 600
                in
                Game.restart played
                    |> Expect.equal (Game.init (Game.level played) (Game.seed played))
        , Test.test "deploying during the assault also works" <|
            \_ ->
                newGame
                    |> Game.startAssault
                    |> Game.deploy Footman south
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.kind, unit.lane.name ))
                    |> Expect.equal [ ( Footman, "South" ) ]
        ]


startingTheAssault : Test
startingTheAssault =
    Test.describe "starting the assault"
        [ Test.test "queued orders enter the field on the first tick, one per lane" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.deploy Footman north
                    |> Game.deploy Ram south
                    |> Game.startAssault
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.kind, unit.lane.name ))
                    |> Expect.equal [ ( Footman, "North" ), ( Ram, "South" ) ]
        , Test.test "while the field holds maxUnitsOnField units, waiting orders keep waiting" <|
            \_ ->
                let
                    level : Level
                    level =
                        Level.keepTowers (always False) Level.level
                in
                Game.assaultUnderWay
                    { level = level
                    , seed = Random.initialSeed 1
                    , budget = 0
                    , keepHp = Level.keepHp level
                    , units = List.repeat Game.maxUnitsOnField { kind = Footman, lane = north, progress = Length.meters 5, hp = 30 }
                    , waiting = [ { kind = Footman, lane = south } ]
                    , shots = []
                    }
                    |> Game.steps 1
                    |> Expect.all
                        [ units >> List.length >> Expect.equal Game.maxUnitsOnField
                        , Game.waiting >> Expect.equal [ { kind = Footman, lane = south } ]
                        ]
        , Test.test "a second unit on the same lane waits until the first has walked the spawn spacing" <|
            \_ ->
                let
                    ticksToClear : Int
                    ticksToClear =
                        ceiling (Length.inMeters Game.spawnSpacing / metersPerTick Footman)
                in
                quietGame
                    |> Game.deploy Footman north
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Expect.all
                        [ Game.steps ticksToClear >> units >> List.length >> Expect.equal 1
                        , Game.steps (ticksToClear + 1) >> units >> List.length >> Expect.equal 2
                        ]
        , Test.test "new units start at the beginning of their lane with full health" <|
            \_ ->
                quietGame
                    |> Game.deploy Ram north
                    |> Game.startAssault
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( Length.inMeters unit.progress, unit.hp ))
                    |> Expect.equal [ ( 0, (Unit.stats Ram).maxHp ) ]
        , Test.test "starting twice changes nothing the second time" <|
            \_ ->
                let
                    started : Game
                    started =
                        quietGame |> Game.deploy Ram north |> Game.startAssault |> Game.steps 10
                in
                Game.startAssault started
                    |> Expect.equal started
        ]


walking : Test
walking =
    Test.describe "walking"
        [ Test.test "each tick a unit walks speed × tick duration along its lane" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 11
                    |> units
                    |> List.head
                    |> Maybe.map (.progress >> Length.inMeters)
                    |> Maybe.withDefault -1
                    |> Expect.within (Expect.Absolute 1.0e-9) (10 * metersPerTick Footman)
        , Test.test "a unit that reaches the end of its lane leaves the field (it has hit the keep)" <|
            \_ ->
                quietGame
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 5000
                    |> units
                    |> Expect.equal []
        ]


invariants : Test
invariants =
    Test.describe "invariants under any sequence of player actions and ticks"
        [ Test.test "the fuzzed level offers every unit and has its two tar pits (the fallback isn't used)" <|
            \_ ->
                ( Level.units fuzzLevel, Level.tarPits fuzzLevel )
                    |> Expect.equal ( Unit.all, [ ( 4, 7 ), ( 5, 2 ) ] )
        , Test.fuzz actionsFuzzer "the budget never goes negative" <|
            \actions ->
                history actions
                    |> List.all (\game -> Game.budget game >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "unit health never goes negative" <|
            \actions ->
                history actions
                    |> List.concatMap units
                    |> List.all (\unit -> unit.hp >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "unit health never goes above its kind's maximum (the priest's heal is capped)" <|
            \actions ->
                history actions
                    |> List.concatMap units
                    |> List.filter (\unit -> unit.hp > (Unit.stats unit.kind).maxHp)
                    |> Expect.equal []
        , Test.fuzz actionsFuzzer "a unit's progress along its lane never decreases" <|
            \actions ->
                let
                    states : List Game
                    states =
                        history actions
                in
                List.map2 progressNeverDecreases states (List.drop 1 states)
                    |> List.all identity
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "live tower bolts never exceed the cap" <|
            \actions ->
                history actions
                    |> List.all (\game -> liveShots game <= Game.maxShots)
                    |> Expect.equal True
        , Test.fuzzWith { runs = 100, distribution = endingDistribution } campaignFuzzer "in games played to the end: keep HP, unit HP and budget never go negative, and once over the game stays over" <|
            \campaign ->
                campaignHistory campaign
                    |> Expect.all
                        [ List.map Game.keepHp >> List.all (\hp -> hp >= 0) >> Expect.equal True >> Expect.onFail "keep HP went negative"
                        , List.all (\game -> Game.budget game >= 0 && List.all (\unit -> unit.hp >= 0) (units game)) >> Expect.equal True >> Expect.onFail "budget or unit HP went negative"
                        , List.map isOver
                            >> List.foldl (\over ( seenOver, ok ) -> ( seenOver || over, ok && (over || not seenOver) )) ( False, True )
                            >> Tuple.second
                            >> Expect.equal True
                            >> Expect.onFail "the game left the Over phase"
                        , \states ->
                            List.map2 towersNeverRecover states (List.drop 1 states)
                                |> List.all identity
                                |> Expect.equal True
                                |> Expect.onFail "a destroyed tower stood again, or a standing tower gained HP"
                        ]
        , Test.fuzz actionsFuzzer "the budget bounds the army: never more units on the field than the starting budget buys" <|
            \actions ->
                history actions
                    |> List.all (\game -> List.length (units game) <= Level.budget fuzzLevel // cheapestCost)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "money is never made: what's left plus the cost of every unit on the field or waiting never exceeds the starting budget" <|
            \actions ->
                history actions
                    |> List.filter
                        (\game ->
                            Game.budget game
                                + List.sum (List.map (\unit -> (Unit.stats unit.kind).cost) (units game))
                                + List.sum (List.map (\order -> (Unit.stats order.kind).cost) (Game.waiting game))
                                > Level.budget fuzzLevel
                        )
                    |> List.length
                    |> Expect.equal 0
        , Test.fuzz2 Fuzz.int actionsFuzzer "the simulation is deterministic: same seed and same actions, same state" <|
            \seed actions ->
                run (Random.initialSeed seed) actions
                    |> Expect.equal (run (Random.initialSeed seed) actions)
        ]


{-| The invariants again, on a level with three waves, in games that
cross the breaks between them (Phase 6 review, 3.4.1). The two that
count money count each wave's budget once that wave has begun.
-}
waveInvariants : Test
waveInvariants =
    let
        check : String -> (List Game -> Expect.Expectation) -> Test
        check description expectation =
            Test.fuzzWith { runs = 30, distribution = wavesReached } waveCampaignFuzzer description <|
                \campaign -> expectation (waveHistory campaign)

        eachPair : (Game -> Game -> Bool) -> List Game -> Bool
        eachPair holds states =
            List.map2 holds states (List.drop 1 states) |> List.all identity
    in
    Test.describe "invariants across waves"
        [ Test.test "the fuzzed wave level has three waves, offers every unit and keeps its tar (the fallback isn't used)" <|
            \_ ->
                ( List.length (Level.waves waveFuzzLevel), Level.units waveFuzzLevel, Level.tarPits waveFuzzLevel )
                    |> Expect.equal ( 2, Unit.all, [ ( 4, 7 ), ( 5, 2 ) ] )
        , check "the budget, keep HP and unit HP never go negative, and unit HP never goes above its kind's maximum" <|
            List.all
                (\game ->
                    Game.budget game
                        >= 0
                        && Game.keepHp game
                        >= 0
                        && List.all (\unit -> unit.hp >= 0 && unit.hp <= (Unit.stats unit.kind).maxHp) (units game)
                )
                >> Expect.equal True
        , check "the wave is always from 1 to the level's count, and never goes back" <|
            \states ->
                ( List.all (\game -> Game.wave game >= 1 && Game.wave game <= Game.waveCount game) states
                , eachPair (\before after -> Game.wave after >= Game.wave before) states
                )
                    |> Expect.equal ( True, True )
        , check "between waves nothing is on the field or in the air, and every tower of the waves begun stands or lies on its site" <|
            List.filter (\game -> Game.status game == BetweenWaves)
                >> List.all
                    (\game ->
                        List.isEmpty (units game)
                            && List.isEmpty (Game.shots game)
                            && (List.map .tile (Game.towers game) == List.map .tile (sitesBegun game))
                    )
                >> Expect.equal True
        , check "a destroyed tower never stands again and a standing tower never gains HP, across the breaks too" <|
            eachPair towersNeverRecover
                >> Expect.equal True
        , check "a unit's progress along its lane never decreases" <|
            eachPair progressNeverDecreases
                >> Expect.equal True
        , check "live tower bolts never exceed the cap" <|
            List.all (\game -> liveShots game <= Game.maxShots)
                >> Expect.equal True
        , check "once over, the game stays over" <|
            List.map isOver
                >> List.foldl (\over ( seenOver, ok ) -> ( seenOver || over, ok && (over || not seenOver) )) ( False, True )
                >> Tuple.second
                >> Expect.equal True
        , check "money is never made: what's left plus the cost of every unit on the field or waiting never exceeds the level's budget plus the budgets of the waves begun" <|
            List.filter
                (\game ->
                    Game.budget game
                        + List.sum (List.map (\unit -> (Unit.stats unit.kind).cost) (units game))
                        + List.sum (List.map (\order -> (Unit.stats order.kind).cost) (Game.waiting game))
                        > moneyBegun game
                )
                >> List.length
                >> Expect.equal 0
        , check "the budget bounds the army: never more units on the field than the money of the waves begun buys" <|
            List.all (\game -> List.length (units game) <= moneyBegun game // cheapestCost)
                >> Expect.equal True
        , Test.fuzz2 Fuzz.int waveCampaignFuzzer "the simulation is deterministic across waves: same seed and same actions, same state" <|
            \seed campaign ->
                List.foldl apply (Game.init waveFuzzLevel (Random.initialSeed seed)) (waveCampaignActions campaign)
                    |> Expect.equal (List.foldl apply (Game.init waveFuzzLevel (Random.initialSeed seed)) (waveCampaignActions campaign))
        ]


{-| The fuzzed level with two more waves: a ballista at (1, 4) and an
archer at (12, 4) with 80 more budget, then an archer at (13, 7) with 40
more. All three tiles are off both lanes.
-}
waveFuzzLevel : Level
waveFuzzLevel =
    Level.definition fuzzLevel
        |> (\definition ->
                Level.fromDefinition
                    { definition
                        | waves =
                            [ { budget = 80, towers = [ { tile = ( 1, 4 ), kind = Game.Tower.Ballista }, { tile = ( 12, 4 ), kind = Game.Tower.Archer } ] }
                            , { budget = 40, towers = [ { tile = ( 13, 7 ), kind = Game.Tower.Archer } ] }
                            ]
                    }
           )
        |> Result.withDefault fuzzLevel


{-| The level's budget plus the budgets of every wave begun so far.
-}
moneyBegun : Game -> Int
moneyBegun game =
    Level.budget (Game.level game)
        + List.sum (List.map .budget (List.take (Game.wave game - 1) (Level.waves (Game.level game))))


{-| The tower sites of the first wave and every later wave begun so far,
in order.
-}
sitesBegun : Game -> List Level.TowerSite
sitesBegun game =
    Level.towers (Game.level game) ++ List.concatMap .towers (List.take (Game.wave game - 1) (Level.waves (Game.level game)))


{-| One army per wave (bought, then the wave started and run long enough
for its field to clear), then a few random actions.
-}
type alias WaveCampaign =
    { armies : List (List ( UnitKind, Lane ))
    , afterwards : List Action
    }


waveCampaignFuzzer : Fuzzer WaveCampaign
waveCampaignFuzzer =
    Fuzz.map2 WaveCampaign
        (Fuzz.listOfLength 3 (Fuzz.listOfLengthBetween 0 12 (Fuzz.pair (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Level.level)))))
        (Fuzz.listOfLengthBetween 0 4 actionFuzzer)


waveCampaignActions : WaveCampaign -> List Action
waveCampaignActions campaign =
    List.concatMap (\army -> List.map (\( kind, lane ) -> Deploy kind lane) army ++ [ Start, Tick 2500 ]) campaign.armies
        ++ campaign.afterwards


waveHistory : WaveCampaign -> List Game
waveHistory campaign =
    historyFrom (Game.init waveFuzzLevel (Random.initialSeed 11)) (waveCampaignActions campaign)


{-| So the wave invariants are really exercised: most games must cross
both breaks. (Measured over 200 games: 99% reach wave 3.)
-}
wavesReached : Test.Distribution WaveCampaign
wavesReached =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 80, "reaches wave 2", reachesWave 2 )
        , ( Test.Distribution.atLeast 80, "reaches wave 3", reachesWave 3 )
        ]


reachesWave : Int -> WaveCampaign -> Bool
reachesWave n campaign =
    List.foldl apply (Game.init waveFuzzLevel (Random.initialSeed 11)) (waveCampaignActions campaign)
        |> Game.wave
        |> (\reached -> reached >= n)



-- HELPERS


{-| A whole game: a tower setup, orders that spend the budget, then the
assault run long enough to finish, then some more random actions.
-}
type alias Campaign =
    { level : Level
    , orders : List ( UnitKind, Lane )
    , afterwards : List Action
    }


campaignFuzzer : Fuzzer Campaign
campaignFuzzer =
    let
        -- 230, not the level's 200: since the priest joined the fuzzed
        -- units (slow, 5 keep damage), random armies at 200 won only about
        -- 19% of games, under the 20% victory floor of
        -- `endingDistribution`. The owner approved this (DECISIONS,
        -- Phase 6); it restores the old mix (about 34% victory).
        level : Level
        level =
            Level.withBudget 230 fuzzLevel

        everyOther : List a -> List a
        everyOther items =
            List.indexedMap Tuple.pair items |> List.filter (\( i, _ ) -> modBy 2 i == 0) |> List.map Tuple.second
    in
    Fuzz.map3 Campaign
        (Fuzz.oneOfValues
            [ level
            , Level.keepTowers (always False) level
            , Level.keepTowers (\site -> List.member site.tile (everyOther (List.map .tile (Level.towers level)))) level
            ]
        )
        (Fuzz.listOfLength 25 (Fuzz.pair (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Level.level))))
        (Fuzz.listOfLengthBetween 0 6 actionFuzzer)


campaignActions : Campaign -> List Action
campaignActions campaign =
    List.map (\( kind, lane ) -> Deploy kind lane) campaign.orders
        ++ [ Start, Tick 3000 ]
        ++ campaign.afterwards


campaignStart : Campaign -> Game
campaignStart campaign =
    Game.init campaign.level (Random.initialSeed 11)


campaignHistory : Campaign -> List Game
campaignHistory campaign =
    historyFrom (campaignStart campaign) (campaignActions campaign)


endingDistribution : Test.Distribution Campaign
endingDistribution =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 20, "ends in victory", endsIn Game.Victory )
        , ( Test.Distribution.atLeast 20, "ends in defeat", endsIn Game.Defeat )
        , ( Test.Distribution.atLeast 10, "destroys a tower", destroysATower )
        ]


{-| So the tower invariants are really exercised: some games must see a
tower fall.
-}
destroysATower : Campaign -> Bool
destroysATower campaign =
    Game.towers (List.foldl apply (campaignStart campaign) (campaignActions campaign))
        |> List.any (\tower -> tower.condition == Game.Destroyed)


endsIn : Game.Outcome -> Campaign -> Bool
endsIn expected campaign =
    case Game.status (List.foldl apply (campaignStart campaign) (campaignActions campaign)) of
        Over outcome ->
            outcome == expected

        _ ->
            False


{-| The cheapest unit the fuzzed level offers. (It offers every unit, but a
level's own list is what decides what can be bought.)
-}
cheapestCost : Int
cheapestCost =
    Level.units fuzzLevel |> List.map (Unit.stats >> .cost) |> List.minimum |> Maybe.withDefault 1


type Action
    = Deploy UnitKind Lane
    | Start
    | Tick Int


actionsFuzzer : Fuzzer (List Action)
actionsFuzzer =
    Fuzz.listOfLengthBetween 0 40 actionFuzzer


actionFuzzer : Fuzzer Action
actionFuzzer =
    Fuzz.oneOf
        [ Fuzz.map2 Deploy (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Level.level))
        , Fuzz.constant Start
        , Fuzz.map Tick (Fuzz.intRange 0 300)
        ]


apply : Action -> Game -> Game
apply action game =
    case action of
        Deploy kind lane ->
            Game.deploy kind lane game

        Start ->
            Game.startAssault game

        Tick n ->
            Game.steps n game


{-| Every state the game passes through, one entry per tick or action.
-}
history : List Action -> List Game
history =
    historyFrom (Game.init fuzzLevel (Random.initialSeed 7))


historyFrom : Game -> List Action -> List Game
historyFrom start actions =
    actions
        |> List.concatMap
            (\action ->
                case action of
                    Tick n ->
                        List.repeat n (Tick 1)

                    _ ->
                        [ action ]
            )
        |> List.foldl (\action states -> apply action (List.head states |> Maybe.withDefault start) :: states) [ start ]
        |> List.reverse


run : Random.Seed -> List Action -> Game
run seed actions =
    List.foldl apply (Game.init fuzzLevel seed) actions


{-| A destroyed tower never stands again, and a standing tower's HP never
goes up. (Only the test fixture `Game.setTowerHp` can do either.)
-}
towersNeverRecover : Game -> Game -> Bool
towersNeverRecover before after =
    Game.towers after
        |> List.all
            (\later ->
                case ( List.filter (\earlier -> earlier.tile == later.tile) (Game.towers before), later.condition ) of
                    ( { condition } :: _, Game.Standing now ) ->
                        case condition of
                            Game.Standing earlier ->
                                now.hp <= earlier.hp

                            Game.Destroyed ->
                                False

                    _ ->
                        True
            )


progressNeverDecreases : Game -> Game -> Bool
progressNeverDecreases before after =
    units after
        |> List.all
            (\later ->
                case List.filter (\earlier -> earlier.id == later.id) (units before) of
                    earlier :: _ ->
                        later.progress |> Quantity.greaterThanOrEqualTo earlier.progress

                    [] ->
                        True
            )


liveShots : Game -> Int
liveShots game =
    List.length (Game.shots game)


isOver : Game -> Bool
isOver game =
    case Game.status game of
        Over _ ->
            True

        _ ->
            False


{-| The level the fuzzers play: Two Roads, offering every unit in the game,
so random orders are never refused for their kind and every unit's rules
are fuzzed, with a tar pit on each lane (North at (4, 7), within the first
tower's range; South at (5, 2), on its first corner) so the invariants
cover slowed units too.
-}
fuzzLevel : Level
fuzzLevel =
    Level.definition Level.level
        |> (\definition -> Level.fromDefinition { definition | units = Unit.all, tarPits = [ ( 4, 7 ), ( 5, 2 ) ] })
        |> Result.withDefault Level.level


{-| The real level, with its towers.
-}
newGame : Game
newGame =
    Game.init Level.level (Random.initialSeed 7)


{-| The real level without towers, for tests about walking and spawning.
-}
quietGame : Game
quietGame =
    Game.init (Level.keepTowers (always False) Level.level) (Random.initialSeed 7)


units : Game -> List Unit
units =
    Game.units


{-| The real level with a different starting budget.
-}
gameWithBudget : Int -> Game
gameWithBudget amount =
    Game.init (Level.withBudget amount Level.level) (Random.initialSeed 7)


metersPerTick : UnitKind -> Float
metersPerTick kind =
    Speed.inMetersPerSecond (Unit.stats kind).speed * Clock.tickMs / 1000


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Level.level
        |> List.filter (\lane -> lane.name == name)
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }

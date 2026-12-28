module GameFuzzTest exposing (suite)

{-| The game's invariants under random play on the fuzz level (Two Roads
with every unit and two tar pits), in one wave and across three. Moved
out of `GameTest` unchanged in Phase 7, so the quick local check
(`npm run check:quick`) can leave these slow tests out; the full check
still runs them.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Status(..))
import Game.Battle as Battle exposing (Unit)
import Game.Board exposing (Tile)
import Game.Command as Command exposing (Command)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Tower
import Game.Unit as Unit exposing (UnitKind)
import Quantity
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "Game"
        [ fixturesAccepted
        , Fixtures.describe "on the fuzzed level" fuzzLevelDefinition (\fuzzLevel -> [ invariants fuzzLevel ])
        , Fixtures.describe "on the fuzzed wave level" waveFuzzLevelDefinition (\waveFuzzLevel -> [ waveInvariants waveFuzzLevel ])
        ]


invariants : Level -> Test
invariants fuzzLevel =
    Test.describe "invariants under any sequence of player actions and ticks"
        [ Test.test "the fuzzed level offers every unit and every command, and has its two tar pits" <|
            \_ ->
                ( Level.units fuzzLevel, Level.commands fuzzLevel, Level.tarPits fuzzLevel )
                    |> Expect.equal ( Unit.all, Command.all, [ { column = 4, row = 7 }, { column = 5, row = 2 } ] )
        , Test.fuzz actionsFuzzer "the budget never goes negative" <|
            \actions ->
                history fuzzLevel actions
                    |> List.all (\game -> Game.budget game >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "unit health never goes negative" <|
            \actions ->
                history fuzzLevel actions
                    |> List.concatMap units
                    |> List.all (\unit -> Hp.left unit.hp >= 0)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "unit health never goes above its kind's maximum (the priest's heal is capped)" <|
            \actions ->
                history fuzzLevel actions
                    |> List.concatMap units
                    |> List.filter (\unit -> Hp.left unit.hp > (Unit.stats unit.kind).maxHp)
                    |> Expect.equal []
        , Test.fuzz actionsFuzzer "a unit's progress along its lane never decreases" <|
            \actions ->
                let
                    states : List Game
                    states =
                        history fuzzLevel actions
                in
                List.map2 progressNeverDecreases states (List.drop 1 states)
                    |> List.all identity
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "live tower bolts never exceed the cap" <|
            \actions ->
                history fuzzLevel actions
                    |> List.all (\game -> liveShots game <= Battle.maxShots)
                    |> Expect.equal True
        , Test.fuzzWith { runs = 100, distribution = endingDistribution } (campaignFuzzer fuzzLevel) "in games played to the end: keep HP, unit HP and budget never go negative, and once over the game stays over" <|
            \campaign ->
                campaignHistory campaign
                    |> Expect.all
                        [ List.map Game.keepHp >> List.all (\hp -> hp >= 0) >> Expect.equal True >> Expect.onFail "keep HP went negative"
                        , List.all (\game -> Game.budget game >= 0 && List.all (\unit -> Hp.left unit.hp >= 0) (units game)) >> Expect.equal True >> Expect.onFail "budget or unit HP went negative"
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
                history fuzzLevel actions
                    |> List.all (\game -> List.length (units game) <= Level.budget fuzzLevel // cheapestCost fuzzLevel)
                    |> Expect.equal True
        , Test.fuzz actionsFuzzer "money is never made: what's left plus the cost of every unit on the field or waiting never exceeds the starting budget" <|
            \actions ->
                history fuzzLevel actions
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
                run fuzzLevel (Random.initialSeed seed) actions
                    |> Expect.equal (run fuzzLevel (Random.initialSeed seed) actions)
        ]


{-| The invariants again, on a level with three waves, in games that
cross the breaks between them (Phase 6 review, 3.4.1). The two that
count money count each wave's budget once that wave has begun.
-}
waveInvariants : Level -> Test
waveInvariants waveFuzzLevel =
    let
        check : String -> (List Game -> Expect.Expectation) -> Test
        check description expectation =
            Test.fuzzWith { runs = 30, distribution = wavesReached waveFuzzLevel } waveCampaignFuzzer description <|
                \campaign -> expectation (waveHistory waveFuzzLevel campaign)

        eachPair : (Game -> Game -> Bool) -> List Game -> Bool
        eachPair holds states =
            List.map2 holds states (List.drop 1 states) |> List.all identity
    in
    Test.describe "invariants across waves"
        [ Test.test "the fuzzed wave level has three waves, offers every unit and keeps its tar" <|
            \_ ->
                ( List.length (Level.waves waveFuzzLevel), Level.units waveFuzzLevel, Level.tarPits waveFuzzLevel )
                    |> Expect.equal ( 2, Unit.all, [ { column = 4, row = 7 }, { column = 5, row = 2 } ] )
        , check "the budget, keep HP and unit HP never go negative, and unit HP never goes above its kind's maximum" <|
            List.all
                (\game ->
                    Game.budget game
                        >= 0
                        && Game.keepHp game
                        >= 0
                        && List.all (\unit -> Hp.left unit.hp >= 0 && Hp.left unit.hp <= (Unit.stats unit.kind).maxHp) (units game)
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
                            && (List.map .tile (Game.towers game) == List.map .tile (sitesBegun game) ++ reserveTiles game)
                    )
                >> Expect.equal True
        , check "a destroyed tower never stands again and a standing tower never gains HP, across the breaks too" <|
            eachPair towersNeverRecover
                >> Expect.equal True
        , check "a unit's progress along its lane never decreases" <|
            eachPair progressNeverDecreases
                >> Expect.equal True
        , check "live tower bolts never exceed the cap" <|
            List.all (\game -> liveShots game <= Battle.maxShots)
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
            List.all (\game -> List.length (units game) <= moneyBegun game // cheapestCost waveFuzzLevel)
                >> Expect.equal True
        , Test.fuzz2 Fuzz.int waveCampaignFuzzer "the simulation is deterministic across waves: same seed and same actions, same state" <|
            \seed campaign ->
                List.foldl apply (Game.init waveFuzzLevel (Random.initialSeed seed)) (waveCampaignActions campaign)
                    |> Expect.equal (List.foldl apply (Game.init waveFuzzLevel (Random.initialSeed seed)) (waveCampaignActions campaign))
        ]


{-| The fuzzed level with two more waves: a ballista at (1, 4) and an
archer at (12, 4) with 80 more budget, then an archer at (13, 7) and a
reserve archer beside the road used most with 40 more. All the tiles are
off both lanes.
-}
waveFuzzLevelDefinition : Level.Definition
waveFuzzLevelDefinition =
    fuzzLevelDefinition
        |> (\definition ->
                { definition
                    | waves =
                        [ { budget = 80, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Game.Tower.Ballista, rank = Game.Tower.RankTwo }, { tile = { column = 12, row = 4 }, kind = Game.Tower.Archer, rank = Game.Tower.RankThree } ] }
                        , { budget = 40, reserve = [ { kind = Game.Tower.Archer, rank = Game.Tower.RankTwo, tiles = [ ( "North", { column = 9, row = 7 } ), ( "South", { column = 7, row = 2 } ) ] } ], towers = [ { tile = { column = 13, row = 7 }, kind = Game.Tower.Archer, rank = Game.Tower.RankOne } ] }
                        ]
                }
           )


{-| The level's budget plus the budgets of every wave begun so far.
-}
moneyBegun : Game -> Int
moneyBegun game =
    Level.budget (Game.level game)
        + List.sum (List.map .budget (List.take (Game.wave game - 1) (Level.waves (Game.level game))))


{-| During the break before a wave with a reserve: the tiles its towers
went up on, beside the road or roads the game says it answered. (Whether
that is the right road is `Support.Invariants`' and `ReserveTest`'s to
check.)
-}
reserveTiles : Game -> List Tile
reserveTiles game =
    let
        answers : String -> Bool
        answers road =
            case Game.reserveAnswered game of
                Just Game.EveryLane ->
                    True

                Just (Game.Beside lane) ->
                    Lane.name lane == road

                Nothing ->
                    False
    in
    Game.comingWave game
        |> Maybe.map .reserve
        |> Maybe.withDefault []
        |> List.concatMap .tiles
        |> List.filter (Tuple.first >> answers)
        |> List.map Tuple.second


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
        (Fuzz.listOfLength 3 (Fuzz.listOfLengthBetween 0 12 (Fuzz.pair (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Levels.twoRoads)))))
        (Fuzz.listOfLengthBetween 0 4 actionFuzzer)


waveCampaignActions : WaveCampaign -> List Action
waveCampaignActions campaign =
    List.concatMap (\army -> List.map (\( kind, lane ) -> Deploy kind lane) army ++ [ Start, Tick 2500 ]) campaign.armies
        ++ campaign.afterwards


waveHistory : Level -> WaveCampaign -> List Game
waveHistory waveFuzzLevel campaign =
    historyFrom (Game.init waveFuzzLevel (Random.initialSeed 11)) (waveCampaignActions campaign)


{-| So the wave invariants are really exercised: most games must cross
both breaks. (Measured over 200 games: 99% reach wave 3.)
-}
wavesReached : Level -> Test.Distribution WaveCampaign
wavesReached waveFuzzLevel =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 80, "reaches wave 2", reachesWave waveFuzzLevel 2 )
        , ( Test.Distribution.atLeast 80, "reaches wave 3", reachesWave waveFuzzLevel 3 )
        ]


reachesWave : Level -> Int -> WaveCampaign -> Bool
reachesWave waveFuzzLevel n campaign =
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


campaignFuzzer : Level -> Fuzzer Campaign
campaignFuzzer fuzzLevel =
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
        (Fuzz.listOfLength 25 (Fuzz.pair (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))))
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
        |> List.any (\tower -> tower.condition == Battle.Destroyed)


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
cheapestCost : Level -> Int
cheapestCost level =
    Level.units level |> List.map (Unit.stats >> .cost) |> List.minimum |> Maybe.withDefault 1


type Action
    = Deploy UnitKind Lane
    | Start
    | Tick Int
    | Use Command Tile
    | TakeBack Int
      -- Any order named at any place, so mismatches are tried too.
    | TakeBackNamed Int UnitKind Lane
    | Hold Lane
    | Open Lane
    | Charge Lane


actionsFuzzer : Fuzzer (List Action)
actionsFuzzer =
    Fuzz.listOfLengthBetween 0 40 actionFuzzer


actionFuzzer : Fuzzer Action
actionFuzzer =
    Fuzz.oneOf
        [ Fuzz.map2 Deploy (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))
        , Fuzz.constant Start
        , Fuzz.map Tick (Fuzz.intRange 0 300)
        , Fuzz.map2 Use (Fuzz.oneOfValues Command.all) (Fuzz.map2 Tile (Fuzz.intRange -1 15) (Fuzz.intRange -1 9))
        , Fuzz.map TakeBack (Fuzz.intRange -1 20)
        , Fuzz.map3 TakeBackNamed (Fuzz.intRange -1 20) (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))
        , Fuzz.map Hold (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))
        , Fuzz.map Open (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))
        , Fuzz.map Charge (Fuzz.oneOfValues (Level.lanes Levels.twoRoads))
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

        Use given tile ->
            Game.command given tile game

        TakeBack place ->
            case List.head (List.drop place (Game.waiting game)) of
                Just order ->
                    Game.takeBack place order game

                Nothing ->
                    game

        TakeBackNamed place kind lane ->
            Game.takeBack place { kind = kind, lane = lane } game

        Hold lane ->
            Game.hold lane game

        Open lane ->
            Game.open lane game

        Charge lane ->
            Game.charge lane game


{-| Every state the game passes through, one entry per tick or action.
-}
history : Level -> List Action -> List Game
history fuzzLevel =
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


run : Level -> Random.Seed -> List Action -> Game
run fuzzLevel seed actions =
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
                    ( { condition } :: _, Battle.Standing now ) ->
                        case condition of
                            Battle.Standing earlier ->
                                Hp.left now.hp <= Hp.left earlier.hp

                            Battle.Destroyed ->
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
cover slowed units too. Its keep has 80 HP, not Two Roads' 120 (Phase 11:
with rams hitting it for 10, random armies never took the 120 HP keep,
and the endings test needs victories). At 80 about a third of random
games end in victory and three fifths in defeat, the old mix; at 50,
defeats fell to about 20%, on the test's floor, and elm-test played
games for over an hour to decide.
-}
fuzzLevelDefinition : Level.Definition
fuzzLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | units = Unit.all, tarPits = [ { column = 4, row = 7 }, { column = 5, row = 2 } ], commands = Command.all, keepHp = 80 })


units : Game -> List Unit
units =
    Game.units


{-| Every fixture level here is accepted by `Level.fromDefinition`. The
tests that use them are made with `Support.Fixtures.describe`, which turns
them into one failing test on a rejected definition; this names each
fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ fuzzLevelDefinition, waveFuzzLevelDefinition ]

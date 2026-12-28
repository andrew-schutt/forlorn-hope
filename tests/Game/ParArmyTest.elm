module Game.ParArmyTest exposing (suite)

{-| Each level must be winnable but not trivial. A "par army" that should win
must win on most seeds, and a naive army must lose. When balance numbers
change on purpose, these expectations may change too; say so in the commit.
-}

import Expect
import Game exposing (Outcome(..), Progress(..), Status(..))
import Game.Battle as Battle
import Game.Board as Board exposing (Tile)
import Game.Clock
import Game.Hp as Hp
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Point2d
import Quantity
import Random
import Speed
import Support.Fixtures as Fixtures
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "par armies"
        [ fixturesAccepted
        , Test.describe "each level" (List.map parArmyTests parArmies)
        , Test.test "The Gatehouse: 20 footmen never break the gate (it still stands at the end on all 20 seeds)" <|
            \_ ->
                seeds
                    |> List.filter
                        (\seed ->
                            Siege.playOut Levels.gatehouse (List.repeat 20 ( Footman, "Gated" )) (Random.initialSeed seed)
                                |> Game.gates
                                |> List.isEmpty
                        )
                    |> Expect.equal []
        , Test.describe "Two Roads: read the defence and commit to the weaker road"
            [ Test.test "the par army (24 footmen) down the South road, which more towers watch, wins on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.twoRoads (List.repeat 24 ( Footman, "South" ))
                        |> Expect.equal 0
            , Test.test "4 rams then 12 footmen win on at least 18 of 20 seeds on the North road, and on none split across both roads or down the South road" <|
                \_ ->
                    -- Phase 11: with rams hitting the keep for 10, Two Roads'
                    -- old army (4 rams, 8 footmen) can't take a 120 HP keep;
                    -- the moved tower makes the North road the weaker one.
                    ( Siege.winsOver seeds Levels.twoRoads (List.repeat 4 ( Ram, "North" ) ++ List.repeat 12 ( Footman, "North" )) >= 18
                    , Siege.winsOver seeds Levels.twoRoads (List.concat (List.repeat 2 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ List.concat (List.repeat 6 [ ( Footman, "North" ), ( Footman, "South" ) ]))
                    , Siege.winsOver seeds Levels.twoRoads (List.repeat 4 ( Ram, "South" ) ++ List.repeat 12 ( Footman, "South" ))
                    )
                        |> Expect.equal ( True, 0, 0 )
            ]
        , Test.describe "Kill Zone: rams in front take the arrows, on either road"
            [ Test.test "the par army (5 rams, then 18 footmen) wins on at least 18 of 20 seeds on the North road too, not only the South" <|
                \_ ->
                    -- The first player review lost here four times on the
                    -- North road, where the old par army won 8 of 20: the two
                    -- rows of towers were offset (Phase 7 retune).
                    Siege.winsOver seeds Levels.killZone (List.repeat 5 ( Ram, "North" ) ++ List.repeat 18 ( Footman, "North" ))
                        |> Expect.atLeast 18
            , Test.test "the par army's units with the footmen sent first win on none of 20 seeds, on either road" <|
                \_ ->
                    [ "North", "South" ]
                        |> List.map (\road -> Siege.winsOver seeds Levels.killZone (List.repeat 18 ( Footman, road ) ++ List.repeat 5 ( Ram, road )))
                        |> Expect.equal [ 0, 0 ]
            , Test.test "the par army's rams on one road and footmen on the other win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.killZone (List.repeat 5 ( Ram, "North" ) ++ List.repeat 18 ( Footman, "South" ))
                        |> Expect.equal 0
            , Test.test "one ram fewer (4 rams, then 18 footmen) wins on none of 20 seeds: the level takes the whole army" <|
                \_ ->
                    Siege.winsOver seeds Levels.killZone (List.repeat 4 ( Ram, "South" ) ++ List.repeat 18 ( Footman, "South" ))
                        |> Expect.equal 0

            -- Why 18: before the limit, 24 footmen split across both roads
            -- won 12 of 50 seeds once the tower rows were mirrored
            -- (DECISIONS, Kill Zone retune); in Phase 11, with a 90 HP keep
            -- and rams hitting it for 10, 20 footmen split won 4 of 20 and
            -- 18 won none. This test checks only the limit.
            , Test.test "footmen are limited to 18" <|
                \_ ->
                    Level.unitLimit Footman Levels.killZone
                        |> Expect.equal (Just 18)
            ]
        , Test.describe "Drawing Fire: scouts win by drawing fire, and only when they follow the footmen"
            [ Test.test "10 footmen alone win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.drawingFire (footmen 10)
                        |> Expect.equal 0
            , Test.test "the same 20 units with the scouts sent first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.drawingFire (scouts 10 ++ footmen 10)
                        |> Expect.equal 0
            , Test.test "30 scouts alone win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.drawingFire (scouts 30)
                        |> Expect.equal 0
            , Test.test "the par army gets at least 3 footmen to the keep on every one of 20 seeds; 10 footmen alone get none there" <|
                \_ ->
                    -- The decoy measured directly: the scouts get footmen
                    -- through who would otherwise all die.
                    ( seeds |> List.filter (\seed -> footmenAtKeep Levels.drawingFire (footmen 10 ++ scouts 10) (Random.initialSeed seed) < 3)
                    , seeds |> List.filter (\seed -> footmenAtKeep Levels.drawingFire (footmen 10) (Random.initialSeed seed) > 0)
                    )
                        |> Expect.equal ( [], [] )
            , Test.test "the par army's win needs footmen at the keep: its 10 scouts alone can't do the keep's damage" <|
                \_ ->
                    -- So when 10 footmen then 10 scouts win, footmen reached
                    -- the keep, which 10 footmen alone never do: the scouts
                    -- took arrows meant for them.
                    (10 * (Unit.stats Scout).keepDamage)
                        |> Expect.lessThan (Level.keepHp Levels.drawingFire)
            ]
        , Test.describe "Shield Wall: shieldbearers at the gate take the arrows while the rams break it"
            [ Test.test "the par army's units with the shieldbearers sent first win on none of 20 seeds" <|
                \_ ->
                    -- They reach the gate alone and die before the rams arrive.
                    Siege.winsOver seeds Levels.shieldWall (gateShields 4 ++ gateRams 4 ++ gateFootmen 6)
                        |> Expect.equal 0
            , Test.test "while a shieldbearer stands at the gate, no other unit loses HP (par army, seeds 1-5)" <|
                \_ ->
                    -- Every tower covers the gate, so a shieldbearer there
                    -- taunts them all. Only ticks the shieldbearer survives
                    -- count: once it dies, the next tower may shoot a ram.
                    List.range 1 5
                        |> List.concatMap (\seed -> shieldedTicks (Random.initialSeed seed))
                        |> Expect.all
                            [ List.filter (\( _, othersHurt ) -> othersHurt) >> Expect.equal []
                            , List.length >> Expect.atLeast 100 >> Expect.onFail "too few ticks with a shieldbearer at the gate to show anything"
                            ]
            ]
        , Test.describe "Sappers' Road: sappers tear down the towers so the footmen behind them get through"
            [ Test.test "the par army's sappers destroy at least 3 of the 6 towers on every one of 20 seeds" <|
                \_ ->
                    seeds
                        |> List.filter
                            (\seed ->
                                Siege.playOut Levels.sappersRoad sappersRoadPar (Random.initialSeed seed)
                                    |> Game.towers
                                    |> List.filter (\tower -> tower.condition == Battle.Destroyed)
                                    |> List.length
                                    |> (\destroyed -> destroyed < 3)
                            )
                        |> Expect.equal []
            , Test.test "the par army's units with the footmen sent first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.sappersRoad (footmen 10 ++ sappers 4)
                        |> Expect.equal 0
            , Test.test "8 sappers alone win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.sappersRoad (sappers 8)
                        |> Expect.equal 0
            , Test.test "Shield Wall's idea, 2 shieldbearers then 16 footmen, wins on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.sappersRoad (List.repeat 2 ( Shieldbearer, "Road" ) ++ footmen 16)
                        |> Expect.equal 0
            ]
        , Test.describe "Out of Reach: catapults outrange towers that sappers can't reach"
            [ Test.test "the par army's catapults destroy at least 3 of the 6 towers on every one of 20 seeds" <|
                \_ ->
                    seeds
                        |> List.filter
                            (\seed ->
                                Siege.playOut Levels.outOfReach outOfReachPar (Random.initialSeed seed)
                                    |> Game.towers
                                    |> List.filter (\tower -> tower.condition == Battle.Destroyed)
                                    |> List.length
                                    |> (\destroyed -> destroyed < 3)
                            )
                        |> Expect.equal []
            , Test.test "no tower stands beside the road, so sappers can't reach any" <|
                \_ ->
                    Level.towers Levels.outOfReach
                        |> List.filterMap (\site -> List.head (Level.lanes Levels.outOfReach) |> Maybe.andThen (\lane -> Lane.sapStop lane site.tile))
                        |> Expect.equal []
            , Test.test "the par army's units with the footmen sent first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.outOfReach (footmen 9 ++ ( Shieldbearer, "Road" ) :: catapults 3)
                        |> Expect.equal 0
            , Test.test "catapults alone, 5 for the whole budget, win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.outOfReach (catapults 5)
                        |> Expect.equal 0
            , Test.test "Sappers' Road's idea, 4 sappers then 15 footmen, wins on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.outOfReach (sappers 4 ++ footmen 15)
                        |> Expect.equal 0
            ]
        , Test.describe "Heavy Bolts: ballistas punish rams, so numbers win; the same layout with archers flips the lesson"
            [ Test.test "every tower on the level is a ballista" <|
                \_ ->
                    Level.towers Levels.heavyBolts
                        |> List.filter (\site -> site.kind /= Ballista)
                        |> Expect.equal []
            , Test.test "4 rams then 8 footmen win on none of 20 seeds, and on all 20 with archers in place of the ballistas" <|
                \_ ->
                    Fixtures.build heavyBoltsWithArchersDefinition <|
                        \heavyBoltsWithArchers ->
                            ( Siege.winsOver seeds Levels.heavyBolts (rams 4 ++ footmen 8)
                            , Siege.winsOver seeds heavyBoltsWithArchers (rams 4 ++ footmen 8)
                            )
                                |> Expect.equal ( 0, 20 )
            , Test.test "the par army, 20 footmen, wins on at most 1 of 20 seeds with archers in place of the ballistas" <|
                \_ ->
                    Fixtures.build heavyBoltsWithArchersDefinition <|
                        \heavyBoltsWithArchers ->
                            -- 1 in practice (seed-dependent arrow rolls); the par
                            -- army itself wins on at least 18 of the same seeds.
                            Siege.winsOver seeds heavyBoltsWithArchers (footmen 20)
                                |> Expect.atMost 1
            , Test.test "10 shieldbearers, as tough and costly as the rams, win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.heavyBolts (List.repeat 10 ( Shieldbearer, "Road" ))
                        |> Expect.equal 0
            ]
        , Test.describe "Boiling Oil: cauldrons over the gate boil everyone crowding there, so rams do the work; with archers the crowd wins"
            [ Test.test "every tower on the level is a cauldron, and every one covers the spot where units stop at the gate" <|
                \_ ->
                    -- Units stop half a tile before the gate's center.
                    Level.towers Levels.boilingOil
                        |> List.filter (\site -> site.kind /= Cauldron || not (coversGateStop site.tile))
                        |> Expect.equal []
            , Test.test "4 rams then 16 footmen (the whole budget) win on none of 20 seeds, and on at least 18 with archers in place of the cauldrons" <|
                \_ ->
                    Fixtures.build boilingOilWithArchersDefinition <|
                        \boilingOilWithArchers ->
                            ( Siege.winsOver seeds Levels.boilingOil (oilRams 4 ++ oilFootmen 16)
                            , Siege.winsOver seeds boilingOilWithArchers (oilRams 4 ++ oilFootmen 16) >= 18
                            )
                                |> Expect.equal ( 0, True )
            , Test.test "the par army's losing mix, 3 rams then 19 footmen, wins on at least 18 of 20 seeds with archers" <|
                \_ ->
                    Fixtures.build boilingOilWithArchersDefinition <|
                        \boilingOilWithArchers ->
                            Siege.winsOver seeds boilingOilWithArchers (oilRams 3 ++ oilFootmen 19)
                                |> Expect.atLeast 18
            , Test.test "the taunt doesn't stop oil: 3 rams, 5 shieldbearers, 9 footmen (the whole budget) win on none of 20 seeds, and on at least 18 with archers" <|
                \_ ->
                    Fixtures.build boilingOilWithArchersDefinition <|
                        \boilingOilWithArchers ->
                            ( Siege.winsOver seeds Levels.boilingOil (oilRams 3 ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ oilFootmen 9)
                            , Siege.winsOver seeds boilingOilWithArchers (oilRams 3 ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ oilFootmen 9) >= 18
                            )
                                |> Expect.equal ( 0, True )
            ]
        , Test.describe "Tar Road: tar holds walkers under the arrows, so the towers must come down first"
            [ Test.test "the tar covers the road from (5, 4) to (9, 4), between the towers, and every tower is beside the road" <|
                \_ ->
                    ( Level.tarPits Levels.tarRoad
                    , Level.towers Levels.tarRoad
                        |> List.filter (\site -> List.head (Level.lanes Levels.tarRoad) |> Maybe.andThen (\lane -> Lane.sapStop lane site.tile) |> (==) Nothing)
                    )
                        |> Expect.equal ( [ { column = 5, row = 4 }, { column = 6, row = 4 }, { column = 7, row = 4 }, { column = 8, row = 4 }, { column = 9, row = 4 } ], [] )
            , Test.test "10 shieldbearers win on none of 20 seeds, and on at least 18 without the tar" <|
                \_ ->
                    Fixtures.build tarRoadWithoutTarDefinition <|
                        \tarRoadWithoutTar ->
                            ( Siege.winsOver seeds Levels.tarRoad (List.repeat 10 ( Shieldbearer, "Road" ))
                            , Siege.winsOver seeds tarRoadWithoutTar (List.repeat 10 ( Shieldbearer, "Road" )) >= 18
                            )
                                |> Expect.equal ( 0, True )
            , Test.test "2 shieldbearers then 16 footmen win on none of 20 seeds, and on at least 17 without the tar" <|
                \_ ->
                    Fixtures.build tarRoadWithoutTarDefinition <|
                        \tarRoadWithoutTar ->
                            -- 17 of these 20 seeds without tar (47 of 50 in the
                            -- balance report).
                            ( Siege.winsOver seeds Levels.tarRoad (List.repeat 2 ( Shieldbearer, "Road" ) ++ footmen 16)
                            , Siege.winsOver seeds tarRoadWithoutTar (List.repeat 2 ( Shieldbearer, "Road" ) ++ footmen 16) >= 17
                            )
                                |> Expect.equal ( 0, True )
            , Test.test "the par army's units with the footmen first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.tarRoad (footmen 10 ++ sappers 4)
                        |> Expect.equal 0
            ]
        , Test.describe "The Lookout: towers near a standing lookout fire faster, so sappers knock it down first"
            [ Test.test "the lookout is the first tower beside the road, and three archers stand within its 2 m" <|
                \_ ->
                    ( Level.towers Levels.lookout |> List.head |> Maybe.map (\site -> ( site.tile, site.kind ))
                    , Level.towers Levels.lookout
                        |> List.filter (\site -> site.kind == Archer && distance site.tile { column = 5, row = 5 } <= 2)
                        |> List.length
                    )
                        |> Expect.equal ( Just ( { column = 5, row = 5 }, Lookout ), 3 )
            , Test.test "the par army's sappers destroy the lookout on every one of 20 seeds" <|
                \_ ->
                    seeds
                        |> List.filter
                            (\seed ->
                                Siege.playOut Levels.lookout (sappers 3 ++ footmen 12) (Random.initialSeed seed)
                                    |> Game.towers
                                    |> List.any (\tower -> tower.tile == { column = 5, row = 5 } && tower.condition /= Battle.Destroyed)
                            )
                        |> Expect.equal []
            , Test.test "2 shieldbearers then 16 footmen win on at most 1 of 20 seeds, and on at least 18 without the lookout" <|
                \_ ->
                    Fixtures.build lookoutRemovedDefinition <|
                        \lookoutRemoved ->
                            ( Siege.winsOver seeds Levels.lookout (List.repeat 2 ( Shieldbearer, "Road" ) ++ footmen 16) <= 1
                            , Siege.winsOver seeds lookoutRemoved (List.repeat 2 ( Shieldbearer, "Road" ) ++ footmen 16) >= 18
                            )
                                |> Expect.equal ( True, True )
            , Test.test "4 shieldbearers then 12 footmen win on at most 2 of 20 seeds, and on at least 18 without the lookout" <|
                \_ ->
                    Fixtures.build lookoutRemovedDefinition <|
                        \lookoutRemoved ->
                            ( Siege.winsOver seeds Levels.lookout (List.repeat 4 ( Shieldbearer, "Road" ) ++ footmen 12) <= 2
                            , Siege.winsOver seeds lookoutRemoved (List.repeat 4 ( Shieldbearer, "Road" ) ++ footmen 12) >= 18
                            )
                                |> Expect.equal ( True, True )
            , Test.test "the par army's units with the footmen first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.lookout (footmen 12 ++ sappers 3)
                        |> Expect.equal 0
            ]
        , Test.describe "The Gauntlet: priests walking among the shieldbearers keep them standing"
            [ Test.test "seven archer towers and nothing else: no gate, no tar" <|
                \_ ->
                    ( Level.towers Levels.gauntlet |> List.map .kind, Level.gates Levels.gauntlet, Level.tarPits Levels.gauntlet )
                        |> Expect.equal ( List.repeat 7 Archer, [], [] )
            , Test.test "the par army's priests heal on every one of 20 seeds" <|
                \_ ->
                    seeds
                        |> List.filter (\seed -> not (healsDuring Levels.gauntlet gauntletPar seed))
                        |> Expect.equal []
            , Test.test "the same column with every priest swapped for a shieldbearer wins on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.gauntlet (shields 1 ++ List.concat (List.repeat 3 (shields 2)) ++ footmen 7)
                        |> Expect.equal 0
            , Test.test "8 shieldbearers then 8 footmen win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Levels.gauntlet (shields 8 ++ footmen 8)
                        |> Expect.equal 0
            , Test.test "the same units with the priests in a block behind the shieldbearers win on at most 2 of 20 seeds" <|
                \_ ->
                    -- Measured: 1 of 20 (1 of 50 in the balance report).
                    Siege.winsOver seeds Levels.gauntlet (shields 4 ++ priests 3 ++ footmen 7)
                        |> Expect.atMost 2
            , Test.test "priests alone, and priests with footmen, win on none of 20 seeds" <|
                \_ ->
                    ( Siege.winsOver seeds Levels.gauntlet (priests 8), Siege.winsOver seeds Levels.gauntlet (priests 4 ++ footmen 12) )
                        |> Expect.equal ( 0, 0 )
            ]
        , Test.describe "Crossroads: two roads, two defences, several answers"
            [ Test.test "seven different armies win on at least 18 of 20 seeds, three of them down the West road and four down the North" <|
                \_ ->
                    [ down "West" [ ( 4, Ram ), ( 4, Shieldbearer ), ( 8, Footman ) ]
                    , down "West" [ ( 5, Shieldbearer ), ( 3, Sapper ), ( 10, Footman ) ]
                    , down "West" [ ( 2, Catapult ), ( 9, Shieldbearer ) ]
                    , down "North" [ ( 4, Sapper ), ( 16, Footman ) ]
                    , down "North" [ ( 2, Catapult ), ( 5, Sapper ), ( 6, Footman ) ]
                    , down "North" [ ( 2, Sapper ), ( 1, Priest ), ( 10, Shieldbearer ) ]
                    , down "North" [ ( 2, Catapult ), ( 5, Shieldbearer ), ( 9, Footman ) ]
                    ]
                        |> List.map (\army -> Siege.winsOver seeds Levels.crossroads army >= 18)
                        |> Expect.equal (List.repeat 7 True)
            , Test.test "the West road's par army wins on none of 20 seeds down the North road, or split evenly across both" <|
                \_ ->
                    [ down "North" [ ( 4, Ram ), ( 4, Shieldbearer ), ( 8, Footman ) ]
                    , List.concat (List.repeat 2 (List.concatMap (\road -> down road [ ( 1, Ram ) ]) [ "West", "North" ]))
                        ++ List.concat (List.repeat 2 (List.concatMap (\road -> down road [ ( 1, Shieldbearer ) ]) [ "West", "North" ]))
                        ++ List.concat (List.repeat 4 (List.concatMap (\road -> down road [ ( 1, Footman ) ]) [ "West", "North" ]))
                    ]
                        |> List.map (Siege.winsOver seeds Levels.crossroads)
                        |> Expect.equal [ 0, 0 ]
            , Test.test "no army of a single kind, as many as the budget and limits allow, wins on any of 20 seeds down either road or split" <|
                \_ ->
                    Level.units Levels.crossroads
                        |> List.concatMap
                            (\kind ->
                                let
                                    count : Int
                                    count =
                                        Level.budget Levels.crossroads // (Unit.stats kind).cost
                                in
                                [ down "West" [ ( count, kind ) ]
                                , down "North" [ ( count, kind ) ]
                                , List.concat (List.repeat (count // 2 + 1) [ ( kind, "West" ), ( kind, "North" ) ])
                                ]
                            )
                        |> List.filter (\army -> Siege.winsOver seeds Levels.crossroads army > 0)
                        |> Expect.equal []
            , Test.test "waiting costs: rams and shieldbearers, then the footmen, win on at least 18 of 20 seeds up to 6 s after the gate falls, and on none from 10 s, when it is about to close" <|
                \_ ->
                    [ 3, 6, 10, 20 ]
                        |> List.map (\wait -> Siege.winsOverSendingAfterTheGate seeds Levels.crossroads (down "West" [ ( 4, Ram ), ( 4, Shieldbearer ) ]) wait (down "West" [ ( 8, Footman ) ]))
                        |> List.map (\wins -> ( wins >= 18, wins == 0 ))
                        |> Expect.equal [ ( True, False ), ( True, False ), ( False, True ), ( False, True ) ]
            , Test.test "if the gate stayed broken, waiting 20 s would cost nothing: the same army wins on at least 18 of 20" <|
                \_ ->
                    Fixtures.build (Level.definition Levels.crossroads |> (\definition -> { definition | gateRepair = Level.StaysBroken })) <|
                        \staysBroken ->
                            Siege.winsOverSendingAfterTheGate seeds staysBroken (down "West" [ ( 4, Ram ), ( 4, Shieldbearer ) ]) 20 (down "West" [ ( 8, Footman ) ])
                                |> Expect.atLeast 18
            , Test.test "why catapults are limited to 2: without the limit, 6 alone win down either road" <|
                \_ ->
                    Fixtures.build crossroadsWithoutLimitsDefinition <|
                        \unlimited ->
                            [ "West", "North" ]
                                |> List.map (\road -> Siege.winsOver seeds unlimited (down road [ ( 6, Catapult ) ]) >= 18)
                                |> Expect.equal [ True, True ]
            ]
        , Test.describe "The Reserve: the defender answers the road you used most"
            [ Test.test "eight different plans win on at least 18 of 20 seeds: West then East, East then West, a feint in wave 1, and a wave of decoys" <|
                \_ ->
                    [ [ down "West" [ ( 2, Catapult ), ( 8, Footman ) ], down "East" [ ( 1, Ram ), ( 3, Priest ), ( 6, Footman ) ] ]
                    , [ down "West" [ ( 2, Catapult ), ( 8, Footman ) ], down "East" [ ( 2, Priest ), ( 4, Footman ), ( 3, Shieldbearer ) ] ]
                    , [ down "East" [ ( 16, Footman ) ], down "West" [ ( 3, Priest ), ( 3, Shieldbearer ), ( 4, Scout ) ] ]
                    , [ down "East" [ ( 2, Catapult ), ( 8, Footman ) ], down "West" reserveSecondWave ]
                    , [ down "East" [ ( 4, Sapper ), ( 7, Footman ) ], down "West" reserveSecondWave ]
                    , [ down "East" [ ( 8, Scout ) ] ++ down "West" [ ( 2, Catapult ), ( 4, Footman ) ], down "West" [ ( 3, Priest ), ( 11, Footman ) ] ]
                    , [ down "East" [ ( 10, Scout ) ], down "West" [ ( 10, Footman ), ( 3, Priest ), ( 8, Footman ) ] ]
                    , [ down "East" [ ( 10, Footman ) ], down "West" [ ( 2, Ram ), ( 3, Priest ), ( 8, Footman ), ( 2, Shieldbearer ) ] ]
                    ]
                        |> List.map (\armies -> Siege.winsOverWaves seeds Levels.theReserve armies >= 18)
                        |> Expect.equal (List.repeat 8 True)
            , Test.test "using the same road twice is what loses: three armies that win by turning win on none of 20 seeds down the road they came by, and on at least 18 if there were no reserve" <|
                \_ ->
                    Fixtures.build theReserveWithoutReserveDefinition <|
                        \withoutReserve ->
                            [ ( ( "East", [ ( 1, Shieldbearer ), ( 13, Footman ) ] ), ( "West", reserveSecondWave ) )
                            , ( ( "East", [ ( 2, Catapult ), ( 8, Footman ) ] ), ( "West", reserveSecondWave ) )
                            , ( ( "West", [ ( 2, Catapult ), ( 8, Footman ) ] ), ( "East", [ ( 1, Ram ), ( 3, Priest ), ( 6, Footman ) ] ) )
                            ]
                                |> List.map
                                    (\( ( road, first ), ( other, second ) ) ->
                                        ( Siege.winsOverWaves seeds Levels.theReserve [ down road first, down other second ] >= 18
                                        , Siege.winsOverWaves seeds Levels.theReserve [ down road first, down road second ]
                                        , Siege.winsOverWaves seeds withoutReserve [ down road first, down road second ] >= 18
                                        )
                                    )
                                |> Expect.equal (List.repeat 3 ( True, 0, True ))
            , Test.test "a feint works: 8 scouts sent East draw the reserve off the West road; sent West with the rest, the same units win on none of 20 seeds" <|
                \_ ->
                    [ "East", "West" ]
                        |> List.map (\scoutsTo -> Siege.winsOverWaves seeds Levels.theReserve [ down scoutsTo [ ( 8, Scout ) ] ++ down "West" [ ( 2, Catapult ), ( 4, Footman ) ], down "West" [ ( 3, Priest ), ( 11, Footman ) ] ])
                        |> Expect.equal [ 20, 0 ]
            , Test.test "one decoy isn't a feint: a scout or nobody in wave 1, then everything down the other road, wins on none of 20 seeds, and on at least 18 with no reserve" <|
                \_ ->
                    Fixtures.build theReserveWithoutReserveDefinition <|
                        \withoutReserve ->
                            [ [ [], down "West" [ ( 2, Catapult ), ( 3, Priest ), ( 18, Footman ) ] ]
                            , [ down "East" [ ( 1, Scout ) ], down "West" [ ( 3, Priest ), ( 3, Shieldbearer ), ( 18, Footman ) ] ]
                            , [ down "West" [ ( 1, Scout ) ], down "East" [ ( 4, Sapper ), ( 2, Catapult ), ( 16, Footman ) ] ]
                            ]
                                |> List.map (\armies -> ( Siege.winsOverWaves seeds Levels.theReserve armies, Siege.winsOverWaves seeds withoutReserve armies >= 18 ))
                                |> Expect.equal (List.repeat 3 ( 0, True ))
            , Test.test "no single kind of unit, as many as the money and limits allow in both waves, wins on any of 20 seeds, whichever roads the waves take" <|
                \_ ->
                    Level.units Levels.theReserve
                        |> List.concatMap (\kind -> List.map (\( first, second ) -> [ down first [ ( 40, kind ) ], down second [ ( 40, kind ) ] ]) [ ( "West", "West" ), ( "East", "East" ), ( "West", "East" ), ( "East", "West" ) ])
                        |> List.filter (\armies -> Siege.winsOverWaves seeds Levels.theReserve armies > 0)
                        |> Expect.equal []
            , Test.test "why footmen, scouts and priests are limited: three armies the limits forbid win on at least 18 of 20 seeds without them, and on none with them" <|
                \_ ->
                    Fixtures.build theReserveWithoutLimitsDefinition <|
                        \unlimited ->
                            [ [ down "East" [ ( 11, Footman ) ], down "West" [ ( 22, Footman ) ] ]
                            , [ down "East" [ ( 10, Scout ) ], down "West" [ ( 6, Priest ), ( 14, Footman ) ] ]
                            , [ down "West" [ ( 10, Scout ) ], down "East" [ ( 8, Scout ), ( 2, Catapult ), ( 18, Footman ) ] ]
                            ]
                                |> List.map (\armies -> ( Siege.winsOverWaves seeds unlimited armies >= 18, Siege.winsOverWaves seeds Levels.theReserve armies ))
                                |> Expect.equal (List.repeat 3 ( True, 0 ))
            ]
        , Test.describe "The Watch: each road's towers are driven by a lookout"
            [ Test.test "seven different armies win on at least 18 of 20 seeds, four down the South road and three down the East" <|
                \_ ->
                    [ [ down "South" [ ( 3, Sapper ), ( 2, Catapult ), ( 11, Footman ) ] ]
                    , [ down "South" [ ( 6, Sapper ), ( 13, Footman ) ] ]
                    , [ down "South" [ ( 1, Ram ), ( 5, Sapper ), ( 10, Footman ) ] ]
                    , [ down "South" [ ( 1, Ram ), ( 3, Sapper ), ( 4, Shieldbearer ), ( 5, Footman ), ( 4, Scout ) ] ]
                    , [ down "East" [ ( 2, Catapult ), ( 3, Sapper ), ( 3, Shieldbearer ), ( 5, Footman ) ] ]
                    , [ down "East" [ ( 2, Catapult ), ( 1, Sapper ), ( 8, Shieldbearer ) ] ]
                    , [ down "East" [ ( 2, Catapult ), ( 1, Sapper ), ( 6, Shieldbearer ), ( 1, Footman ), ( 1, Priest ) ] ]
                    ]
                        |> List.map (\armies -> Siege.winsOverWaves seeds Levels.watch armies >= 18)
                        |> Expect.equal (List.repeat 7 True)
            , Test.test "the lookouts matter: 2 catapults and 19 footmen down South win on at most 8 of 20 seeds, and on at least 18 with the lookouts gone" <|
                \_ ->
                    Fixtures.build watchWithoutLookoutsDefinition <|
                        \withoutLookouts ->
                            -- Measured: 6 and 20.
                            ( Siege.winsOver seeds Levels.watch (down "South" [ ( 2, Catapult ), ( 19, Footman ) ]) <= 8
                            , Siege.winsOver seeds withoutLookouts (down "South" [ ( 2, Catapult ), ( 19, Footman ) ]) >= 18
                            )
                                |> Expect.equal ( True, True )
            , Test.test "the par army takes the South lookout down on every one of 20 seeds" <|
                \_ ->
                    seeds
                        |> List.filter
                            (\seed ->
                                Siege.playOut Levels.watch (down "South" [ ( 6, Sapper ), ( 13, Footman ) ]) (Random.initialSeed seed)
                                    |> Game.towers
                                    |> List.any (\tower -> tower.tile == { column = 4, row = 2 } && tower.condition /= Battle.Destroyed)
                            )
                        |> Expect.equal []
            , Test.test "no army of a single kind, as many as the budget and limits allow, wins on any of 20 seeds down either road or split" <|
                \_ ->
                    Level.units Levels.watch
                        |> List.concatMap (\kind -> [ down "South" [ ( 60, kind ) ], down "East" [ ( 60, kind ) ], List.concat (List.repeat 30 (down "South" [ ( 1, kind ) ] ++ down "East" [ ( 1, kind ) ])) ])
                        |> List.filter (\army -> Siege.winsOver seeds Levels.watch army > 0)
                        |> Expect.equal []
            , Test.test "why catapults are limited to 2: without the limit, 4 catapults and 9 footmen win down the East road" <|
                \_ ->
                    Fixtures.build watchWithoutLimitsDefinition <|
                        \unlimited ->
                            ( Siege.winsOver seeds unlimited (down "East" [ ( 4, Catapult ), ( 9, Footman ) ]) >= 18
                            , Siege.winsOver seeds Levels.watch (down "East" [ ( 4, Catapult ), ( 9, Footman ) ])
                            )
                                |> Expect.equal ( True, 0 )
            ]
        , Test.describe "The Last Keep: three roads, and a reserve that can answer only one"
            [ Test.test "nine different plans win on at least 18 of 20 seeds, turning from one road to another in five of the six ways" <|
                \_ ->
                    [ [ down "East" [ ( 18, Footman ) ], down "South" [ ( 2, Catapult ), ( 2, Sapper ), ( 6, Footman ) ] ]
                    , [ down "East" [ ( 2, Scout ), ( 17, Footman ) ], down "South" [ ( 5, Priest ), ( 5, Footman ) ] ]
                    , [ down "East" [ ( 17, Footman ) ], down "South" [ ( 2, Catapult ), ( 1, Sapper ), ( 4, Shieldbearer ) ] ]
                    , [ down "East" [ ( 2, Scout ), ( 17, Footman ) ], down "West" [ ( 2, Catapult ), ( 2, Footman ), ( 3, Priest ) ] ]
                    , [ down "East" [ ( 10, Footman ) ], down "West" [ ( 2, Catapult ), ( 16, Footman ), ( 1, Ram ) ] ]
                    , [ down "South" [ ( 2, Catapult ), ( 9, Footman ) ], down "East" [ ( 12, Footman ), ( 4, Shieldbearer ) ] ]
                    , [ down "South" [ ( 2, Catapult ), ( 9, Footman ) ], down "East" [ ( 2, Footman ), ( 4, Sapper ), ( 4, Shieldbearer ) ] ]
                    , [ down "West" [ ( 2, Catapult ), ( 14, Scout ) ], down "East" [ ( 4, Sapper ), ( 12, Footman ) ] ]
                    , [ down "West" [ ( 15, Scout ) ], down "South" [ ( 4, Sapper ), ( 17, Footman ), ( 1, Priest ) ] ]
                    ]
                        |> List.map (\armies -> Siege.winsOverWaves seeds Levels.lastKeep armies >= 18)
                        |> Expect.equal (List.repeat 9 True)
            , Test.test "three plans that win by turning win on none of 20 seeds down the road they came by, and on at least 18 there if there were no reserve" <|
                \_ ->
                    Fixtures.build lastKeepWithoutReserveDefinition <|
                        \withoutReserve ->
                            [ ( ( "East", [ ( 18, Footman ) ] ), ( "South", [ ( 2, Catapult ), ( 2, Sapper ), ( 6, Footman ) ] ) )
                            , ( ( "East", [ ( 2, Scout ), ( 17, Footman ) ] ), ( "South", [ ( 5, Priest ), ( 5, Footman ) ] ) )
                            , ( ( "South", [ ( 2, Catapult ), ( 9, Footman ) ] ), ( "East", [ ( 2, Footman ), ( 4, Sapper ), ( 4, Shieldbearer ) ] ) )
                            ]
                                |> List.map
                                    (\( ( road, first ), ( other, second ) ) ->
                                        ( Siege.winsOverWaves seeds Levels.lastKeep [ down road first, down other second ] >= 18
                                        , Siege.winsOverWaves seeds Levels.lastKeep [ down road first, down road second ]
                                        , Siege.winsOverWaves seeds withoutReserve [ down road first, down road second ] >= 18
                                        )
                                    )
                                |> Expect.equal (List.repeat 3 ( True, 0, True ))
            , Test.test "saving everything for wave 2, or sending one scout first, wins on none of 20 seeds down any road, and on at least 18 with no reserve" <|
                \_ ->
                    Fixtures.build lastKeepWithoutReserveDefinition <|
                        \withoutReserve ->
                            [ [ [], down "East" [ ( 4, Sapper ), ( 28, Footman ) ] ]
                            , [ [], down "South" [ ( 4, Sapper ), ( 28, Footman ) ] ]
                            , [ [], down "West" [ ( 2, Catapult ), ( 29, Footman ) ] ]
                            , [ down "West" [ ( 1, Scout ) ], down "East" [ ( 4, Sapper ), ( 27, Footman ) ] ]
                            , [ down "East" [ ( 1, Scout ) ], down "South" [ ( 4, Sapper ), ( 27, Footman ) ] ]
                            , [ down "East" [ ( 1, Scout ) ], down "West" [ ( 2, Catapult ), ( 28, Footman ) ] ]
                            ]
                                |> List.map (\armies -> ( Siege.winsOverWaves seeds Levels.lastKeep armies, Siege.winsOverWaves seeds withoutReserve armies >= 18 ))
                                |> Expect.equal (List.repeat 6 ( 0, True ))
            , Test.test "no single kind of unit, as many as the money and limits allow in both waves, wins on any of 20 seeds, whichever roads the waves take" <|
                \_ ->
                    let
                        roads : List String
                        roads =
                            List.map Lane.name (Level.lanes Levels.lastKeep)
                    in
                    Level.units Levels.lastKeep
                        |> List.concatMap (\kind -> List.concatMap (\first -> List.map (\second -> [ down first [ ( 40, kind ) ], down second [ ( 40, kind ) ] ]) roads) roads)
                        |> List.filter (\armies -> Siege.winsOverWaves seeds Levels.lastKeep armies > 0)
                        |> Expect.equal []
            , Test.test "why catapults are limited to 2: without the limit, 10 scouts down East, then 4 catapults and 15 footmen down West, win" <|
                \_ ->
                    Fixtures.build lastKeepWithoutLimitsDefinition <|
                        \unlimited ->
                            [ unlimited, Levels.lastKeep ]
                                |> List.map (\level -> Siege.winsOverWaves seeds level [ down "East" [ ( 10, Scout ) ], down "West" [ ( 4, Catapult ), ( 15, Footman ) ] ])
                                |> Expect.equal [ 20, 0 ]
            ]
        , Test.describe "Reinforcements: wave 1 clears the road, wave 2 meets the new towers"
            [ Test.test "two waves: four archers beside the road, then three more set back from it and 120 budget" <|
                \_ ->
                    ( Level.towers Levels.reinforcements |> List.map .kind
                    , Level.waves Levels.reinforcements |> List.map (\wave -> ( wave.budget, List.map .kind wave.towers ))
                    )
                        |> Expect.equal ( List.repeat 4 Archer, [ ( 120, List.repeat 3 Archer ) ] )
            , Test.test "the par army's wave 1 leaves every first-wave tower rubble on all 20 seeds, and wave 2 meets the three new towers standing" <|
                \_ ->
                    seeds
                        |> List.map
                            (\seed ->
                                Siege.playOutWaves Levels.reinforcements (List.take 1 reinforcementsPar) (Random.initialSeed seed)
                                    |> Game.towers
                                    |> List.map (\tower -> tower.condition == Battle.Destroyed)
                            )
                        |> List.filter (\conditions -> conditions /= [ True, True, True, True, False, False, False ])
                        |> Expect.equal []
            , Test.test "the par army's wave-1 units, and nothing in wave 2, win on none of 20 seeds: wave 1 alone can't take the keep" <|
                \_ ->
                    Siege.winsOverWaves seeds Levels.reinforcements [ sappers 4 ++ footmen 6, [] ]
                        |> Expect.equal 0
            , Test.test "holding everything back for wave 2 is a gamble: the par army's units in one wave (4 sappers, 3 shieldbearers, 12 footmen) win on at most 11 of 20 seeds, and 4 sappers, 4 shieldbearers, 10 footmen on at most 2" <|
                \_ ->
                    -- Measured: 10 and 1 of 20 (23 and 4 of 50 in the
                    -- balance report). Wave 2 meets all seven towers at once.
                    ( Siege.winsOverWaves seeds Levels.reinforcements [ [], sappers 4 ++ shields 3 ++ footmen 12 ] <= 11
                    , Siege.winsOverWaves seeds Levels.reinforcements [ [], sappers 4 ++ shields 4 ++ footmen 10 ] <= 2
                    )
                        |> Expect.equal ( True, True )
            , Test.test "the new towers are what wave 2 must beat: 12 footmen in wave 2 win on at most 14 of 20 seeds, and on all 20 without them" <|
                \_ ->
                    Fixtures.build reinforcementsWithoutNewTowersDefinition <|
                        \reinforcementsWithoutNewTowers ->
                            -- Measured: 13 of 20 with the new towers (23 of 50 in
                            -- the balance report).
                            ( Siege.winsOverWaves seeds Levels.reinforcements [ sappers 4 ++ footmen 6, footmen 12 ] <= 14
                            , Siege.winsOverWaves seeds reinforcementsWithoutNewTowers [ sappers 4 ++ footmen 6, footmen 12 ]
                            )
                                |> Expect.equal ( True, 20 )
            , Test.test "2 catapults and 3 footmen in wave 2 win on none of 20 seeds, and on at least 18 without the new towers" <|
                \_ ->
                    Fixtures.build reinforcementsWithoutNewTowersDefinition <|
                        \reinforcementsWithoutNewTowers ->
                            ( Siege.winsOverWaves seeds Levels.reinforcements [ sappers 4 ++ footmen 6, catapults 2 ++ footmen 3 ]
                            , Siege.winsOverWaves seeds reinforcementsWithoutNewTowers [ sappers 4 ++ footmen 6, catapults 2 ++ footmen 3 ] >= 18
                            )
                                |> Expect.equal ( 0, True )
            ]
        , Test.test "the comparison levels are what they say: each defender swapped for archers, the tar or the lookout taken away, or the second wave's towers" <|
            \_ ->
                Fixtures.build heavyBoltsWithArchersDefinition <|
                    \heavyBoltsWithArchers ->
                        Fixtures.build boilingOilWithArchersDefinition <|
                            \boilingOilWithArchers ->
                                Fixtures.build tarRoadWithoutTarDefinition <|
                                    \tarRoadWithoutTar ->
                                        Fixtures.build reinforcementsWithoutNewTowersDefinition <|
                                            \reinforcementsWithoutNewTowers ->
                                                Fixtures.build lookoutRemovedDefinition <|
                                                    \lookoutRemoved ->
                                                        let
                                                            kinds : Level -> List ( Tile, TowerKind )
                                                            kinds level =
                                                                Level.towers level |> List.map (\site -> ( site.tile, site.kind ))

                                                            asArchers : Level -> List ( Tile, TowerKind )
                                                            asArchers level =
                                                                Level.towers level |> List.map (\site -> ( site.tile, Archer ))
                                                        in
                                                        [ ( Level.name heavyBoltsWithArchers, kinds heavyBoltsWithArchers == asArchers Levels.heavyBolts )
                                                        , ( Level.name boilingOilWithArchers, kinds boilingOilWithArchers == asArchers Levels.boilingOil )
                                                        , ( Level.name tarRoadWithoutTar, List.isEmpty (Level.tarPits tarRoadWithoutTar) && kinds tarRoadWithoutTar == kinds Levels.tarRoad )
                                                        , ( Level.name lookoutRemoved, kinds lookoutRemoved == List.filter (\( _, kind ) -> kind /= Lookout) (kinds Levels.lookout) )
                                                        , ( Level.name reinforcementsWithoutNewTowers, Level.waves reinforcementsWithoutNewTowers == [ { budget = 120, reserve = [], towers = [] } ] && kinds reinforcementsWithoutNewTowers == kinds Levels.reinforcements )
                                                        ]
                                                            |> Expect.equal
                                                                [ ( "Heavy Bolts", True )
                                                                , ( "Boiling Oil", True )
                                                                , ( "Tar Road", True )
                                                                , ( "The Lookout", True )
                                                                , ( "Reinforcements", True )
                                                                ]
        , Test.test "the rallying player really rallies, and it can turn a fight: Boiling Oil's par army, keeping money for 4 rallies (4 rams, 5 shieldbearers), wins on none of 20 seeds without rallying and on at least 15 rallying" <|
            \_ ->
                -- Kill Zone showed this until Phase 11's ram change; Boiling
                -- Oil offers rally as it ships.
                let
                    army : Army
                    army =
                        Siege.leavingForRallies 4 (Level.budget Levels.boilingOil) (oilRams 4 ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ oilFootmen 6)
                in
                ( army
                , Siege.winsOverWavesWith Siege.NoCommands seeds Levels.boilingOil [ army ]
                , Siege.winsOverWavesWith Siege.RallyTheCrowd seeds Levels.boilingOil [ army ] >= 15
                )
                    |> Expect.equal ( oilRams 4 ++ List.repeat 5 ( Shieldbearer, "Gated" ), 0, True )
        , Test.test "every built-in level has par armies, in campaign order" <|
            \_ ->
                List.map .level parArmies
                    |> Expect.equal Levels.all
        , Test.describe "an army that spends the whole budget, in every wave, is always played to the end"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            -- Each wave buys as many as the budget then holds
                            -- (Siege skips the orders it can't afford).
                            Siege.playOutWaves level (List.repeat (1 + List.length (Level.waves level)) (wholeBudget level ++ wholeBudget level)) (Random.initialSeed 3)
                                |> Game.status
                                |> (\status -> status == Over Victory || status == Over Defeat)
                                |> Expect.equal True
                )
                Levels.all
            )
        , Test.test "an army that leaves money unspent stops when the assault stalls, not at the tick limit" <|
            \_ ->
                -- Stopping at the stall leaves the tower that fired last still
                -- cooling down (a bolt lives 8 ticks, a cooldown is 40).
                -- Running on to the tick limit would leave every tower ready.
                Siege.playOut Levels.approach (List.repeat 5 ( Footman, "Road" )) (Random.initialSeed 3)
                    |> (\game -> ( Game.status game, List.any isCoolingDown (Game.towers game) ))
                    |> Expect.equal ( Assault Stalled, True )
        , Test.test "orders for a lane the level doesn't have are skipped, not paid for" <|
            \_ ->
                Siege.playOut Levels.twoRoads [ ( Ram, "Nowhere" ) ] (Random.initialSeed 3)
                    |> Game.budget
                    |> Expect.equal (Level.budget Levels.twoRoads)
        ]


{-| Whether, playing this army on this seed, any unit ever gains HP from
one tick to the next (only a priest's heal can do that).
-}
healsDuring : Level -> Army -> Int -> Bool
healsDuring level army seed =
    let
        start : Game.Game
        start =
            army
                |> List.foldl
                    (\( kind, laneName ) game ->
                        case List.filter (\lane -> Lane.name lane == laneName) (Level.lanes level) of
                            lane :: _ ->
                                Game.deploy kind lane game

                            [] ->
                                game
                    )
                    (Game.init level (Random.initialSeed seed))
                |> Game.startAssault

        gained : Game.Game -> Game.Game -> Bool
        gained before after =
            List.any (\unit -> List.any (\earlier -> earlier.id == unit.id && Hp.left unit.hp > Hp.left earlier.hp) (Game.units before)) (Game.units after)

        go : Int -> Game.Game -> Bool
        go ticksLeft game =
            if ticksLeft <= 0 || not (inAssault game) then
                False

            else
                let
                    next : Game.Game
                    next =
                        Game.steps 1 game
                in
                gained game next || go (ticksLeft - 1) next
    in
    go 20000 start


isCoolingDown : Battle.Tower -> Bool
isCoolingDown tower =
    case tower.condition of
        Battle.Standing standing ->
            Ticks.toInt standing.cooldown > 0

        Battle.Destroyed ->
            False


{-| `wins` and `loses` each give one army per wave: a single army for a
level with one assault.
-}
type alias ParArmies =
    { description : String
    , level : Level
    , wins : ( String, List Army )
    , loses : ( String, List Army )
    }


{-| One entry per built-in level, in campaign order. A test checks this
list against `Levels.all`, so a new level can't ship without one.
-}
parArmies : List ParArmies
parArmies =
    [ { description = "The Approach (one road; teaches deploying)"
      , level = Levels.approach
      , wins = ( "10 footmen, the whole budget", [ List.repeat 10 ( Footman, "Road" ) ] )
      , loses = ( "5 footmen, half the budget", [ List.repeat 5 ( Footman, "Road" ) ] )
      }
    , { description = "Two Roads (teaches choosing a lane)"
      , level = Levels.twoRoads
      , wins = ( "24 footmen, the whole budget, on the North lane", [ List.repeat 24 ( Footman, "North" ) ] )
      , loses = ( "24 footmen split across both lanes", [ List.concat (List.repeat 12 [ ( Footman, "North" ), ( Footman, "South" ) ]) ] )
      }
    , { description = "The Long Way (teaches that the short road isn't always best)"
      , level = Levels.longWay
      , wins = ( "20 footmen on the Long lane", [ List.repeat 20 ( Footman, "Long" ) ] )
      , loses = ( "20 footmen on the Short lane", [ List.repeat 20 ( Footman, "Short" ) ] )
      }
    , { description = "Kill Zone (teaches sending rams to soak fire)"
      , level = Levels.killZone
      , wins = ( "5 rams then 18 footmen (both limits, the whole budget) on the South lane", [ List.repeat 5 ( Ram, "South" ) ++ List.repeat 18 ( Footman, "South" ) ] )
      , loses = ( "18 footmen (the level's limit) split across both lanes", [ List.concat (List.repeat 9 [ ( Footman, "North" ), ( Footman, "South" ) ]) ] )
      }
    , { description = "The Gatehouse (teaches that a gate needs a ram)"
      , level = Levels.gatehouse
      , wins = ( "4 rams and 8 footmen on the Gated lane", [ List.repeat 4 ( Ram, "Gated" ) ++ List.repeat 8 ( Footman, "Gated" ) ] )
      , loses = ( "20 footmen on the Gated lane", [ List.repeat 20 ( Footman, "Gated" ) ] )
      }
    , { description = "Drawing Fire (teaches that scouts sent behind footmen catch up and draw fire)"
      , level = Levels.drawingFire
      , wins = ( "10 footmen, then 10 scouts", [ footmen 10 ++ scouts 10 ] )
      , loses = ( "15 footmen, the whole budget", [ footmen 15 ] )
      }
    , { description = "Shield Wall (teaches that towers must shoot a shieldbearer, so shieldbearers guard the rams at a gate)"
      , level = Levels.shieldWall
      , wins = ( "4 rams, then 4 shieldbearers, then 6 footmen", [ shieldWallPar ] )
      , loses = ( "26 footmen, the whole budget", [ gateFootmen 26 ] )
      }
    , { description = "Sappers' Road (teaches that sappers sent first clear the towers beside the road)"
      , level = Levels.sappersRoad
      , wins = ( "4 sappers, then 10 footmen", [ sappersRoadPar ] )
      , loses = ( "20 footmen, the whole budget", [ footmen 20 ] )
      }
    , { description = "Out of Reach (teaches that catapults outrange towers set back from the road)"
      , level = Levels.outOfReach
      , wins = ( "3 catapults, then a shieldbearer, then 9 footmen", [ outOfReachPar ] )
      , loses = ( "25 footmen, the whole budget", [ footmen 25 ] )
      }
    , { description = "Heavy Bolts (teaches that ballistas punish rams: every bolt takes half a unit's HP)"
      , level = Levels.heavyBolts
      , wins = ( "20 footmen, the whole budget", [ footmen 20 ] )
      , loses = ( "6 rams and 2 footmen (Two Roads' winning army)", [ rams 6 ++ footmen 2 ] )
      }
    , { description = "Boiling Oil (teaches that cauldrons punish crowds: a pour hits everyone near it)"
      , level = Levels.boilingOil
      , wins = ( "4 rams (the level's limit), 5 shieldbearers, 6 footmen", [ oilRams 4 ++ List.repeat 5 ( Shieldbearer, "Gated" ) ++ oilFootmen 6 ] )
      , loses = ( "3 rams, then 19 footmen, the whole budget", [ oilRams 3 ++ oilFootmen 19 ] )
      }
    , { description = "Tar Road (teaches that tar holds walkers under the arrows, so the towers must come down first)"
      , level = Levels.tarRoad
      , wins = ( "4 sappers, then 10 footmen", [ sappers 4 ++ footmen 10 ] )
      , loses = ( "20 footmen, the whole budget", [ footmen 20 ] )
      }
    , { description = "The Lookout (teaches that a lookout makes the towers near it fire faster, so it should fall first)"
      , level = Levels.lookout
      , wins = ( "3 sappers, then 12 footmen", [ sappers 3 ++ footmen 12 ] )
      , loses = ( "20 footmen, the whole budget", [ footmen 20 ] )
      }
    , { description = "The Gauntlet (teaches that war priests walking among the shieldbearers keep them standing under steady fire)"
      , level = Levels.gauntlet
      , wins = ( "1 shieldbearer, 3 shieldbearer-priest pairs, then 7 footmen", [ gauntletPar ] )
      , loses = ( "24 footmen, the whole budget", [ footmen 24 ] )
      }
    , { description = "Reinforcements (teaches splitting the budget across two waves: sappers clear the road in wave 1, shieldbearers face the new towers in wave 2)"
      , level = Levels.reinforcements
      , wins = ( "wave 1: 4 sappers, 6 footmen; wave 2: 3 shieldbearers, 6 footmen", reinforcementsPar )
      , loses = ( "16 footmen in wave 1, then 14 in wave 2", [ footmen 16, footmen 14 ] )
      }
    , { description = "Down the Barrel (teaches that a cannon punishes a column on a straight road)"
      , level = Levels.downTheBarrel
      , wins = ( "3 sappers, then 17 footmen", [ sappers 3 ++ footmen 17 ] )
      , loses = ( "25 footmen, the whole budget", [ footmen 25 ] )
      }
    , { description = "Falling Fire (teaches that a mortar punishes standing still, so break the gate fast)"
      , level = Levels.fallingFire
      , wins = ( "5 rams, then 12 footmen, the whole budget", [ List.repeat 5 ( Ram, "Gated" ) ++ gateFootmen 12 ] )
      , loses = ( "27 footmen, the whole budget", [ gateFootmen 27 ] )
      }
    , { description = "The Storm (teaches that a storm spire punishes a crowd, and tar makes one)"
      , level = Levels.theStorm
      , wins = ( "2 sappers, 6 shieldbearers, 8 footmen, the whole budget", [ sappers 2 ++ shields 6 ++ footmen 8 ] )
      , loses = ( "25 footmen, the whole budget", [ footmen 25 ] )
      }
    , { description = "The Marksman (teaches that towers guard each other, and to mark the one that matters)"
      , level = Levels.marksman
      , wins = ( "3 catapults, 2 shieldbearers, 10 footmen", [ List.repeat 3 ( Catapult, "Road" ) ++ shields 2 ++ footmen 10 ] )
      , loses = ( "3 shieldbearers, 3 sappers, 14 footmen with no tower marked", [ shields 3 ++ sappers 3 ++ footmen 14 ] )
      }
    , { description = "Crossroads (an exam: two crossing roads, each with its own defence and its own answers)"
      , level = Levels.crossroads
      , wins = ( "4 rams, 4 shieldbearers, then 8 footmen down the West road", [ down "West" [ ( 4, Ram ), ( 4, Shieldbearer ), ( 8, Footman ) ] ] )
      , loses = ( "the whole budget, cheapest units first, split across both roads", [ wholeBudget Levels.crossroads ] )
      }
    , { description = "The Reserve (the defender's new towers go up beside the road used most, so the road that worked is the wrong one to use again)"
      , level = Levels.theReserve
      , wins = ( "1 shieldbearer and 13 footmen down East, then 2 rams, 3 priests and 5 footmen down West", [ down "East" [ ( 1, Shieldbearer ), ( 13, Footman ) ], down "West" reserveSecondWave ] )
      , loses = ( "the same units, both waves down East", [ down "East" [ ( 1, Shieldbearer ), ( 13, Footman ) ], down "East" reserveSecondWave ] )
      }
    , { description = "The Watch (each road's towers are driven by a lookout; sappers fell the South one, shieldbearers and catapults carry the East)"
      , level = Levels.watch
      , wins = ( "6 sappers then 13 footmen down South", [ down "South" [ ( 6, Sapper ), ( 13, Footman ) ] ] )
      , loses = ( "28 footmen down South", [ down "South" [ ( 28, Footman ) ] ] )
      }
    , { description = "The Last Keep (three roads, and a reserve that can answer only one)"
      , level = Levels.lastKeep
      , wins = ( "18 footmen down East, then 2 catapults, 2 sappers and 6 footmen down South", [ down "East" [ ( 18, Footman ) ], down "South" [ ( 2, Catapult ), ( 2, Sapper ), ( 6, Footman ) ] ] )
      , loses = ( "the same units, both waves down East", [ down "East" [ ( 18, Footman ) ], down "East" [ ( 2, Catapult ), ( 2, Sapper ), ( 6, Footman ) ] ] )
      }
    ]


{-| The Watch with no lookout towers, to show the lookouts matter.
-}
watchWithoutLookoutsDefinition : Level.Definition
watchWithoutLookoutsDefinition =
    Level.definition Levels.watch
        |> (\shipped -> { shipped | name = "The Watch Without Lookouts", towers = List.filter (\site -> site.kind /= Lookout) shipped.towers })


watchWithoutLimitsDefinition : Level.Definition
watchWithoutLimitsDefinition =
    Level.definition Levels.watch
        |> (\shipped -> { shipped | name = "The Watch Without Limits", unitLimits = Level.noLimits })


lastKeepWithoutReserveDefinition : Level.Definition
lastKeepWithoutReserveDefinition =
    Level.definition Levels.lastKeep
        |> (\shipped -> { shipped | name = "The Last Keep Without a Reserve", waves = List.map (\wave -> { wave | reserve = [] }) shipped.waves })


lastKeepWithoutLimitsDefinition : Level.Definition
lastKeepWithoutLimitsDefinition =
    Level.definition Levels.lastKeep
        |> (\shipped -> { shipped | name = "The Last Keep Without Limits", unitLimits = Level.noLimits })


{-| The Reserve's par second wave: rams for the gate, priests for the crowd.
-}
reserveSecondWave : List ( Int, UnitKind )
reserveSecondWave =
    [ ( 2, Ram ), ( 3, Priest ), ( 5, Footman ) ]


{-| The Reserve with nothing held in reserve, to show the reserve is what
punishes using the same road twice.
-}
theReserveWithoutReserveDefinition : Level.Definition
theReserveWithoutReserveDefinition =
    Level.definition Levels.theReserve
        |> (\shipped -> { shipped | name = "The Reserve Without One", waves = List.map (\wave -> { wave | reserve = [] }) shipped.waves })


theReserveWithoutLimitsDefinition : Level.Definition
theReserveWithoutLimitsDefinition =
    Level.definition Levels.theReserve
        |> (\shipped -> { shipped | name = "The Reserve Without Limits", unitLimits = Level.noLimits })


{-| Runs of units, in order, all down one road.
-}
down : String -> List ( Int, UnitKind ) -> Army
down road =
    List.concatMap (\( count, kind ) -> List.repeat count ( kind, road ))


{-| Reinforcements' par army: 4 sappers then 6 footmen in wave 1 (all
160), then 3 shieldbearers then 6 footmen in wave 2 (all of its 120).
-}
reinforcementsPar : List Army
reinforcementsPar =
    [ sappers 4 ++ footmen 6, shields 3 ++ footmen 6 ]


{-| The Gauntlet's par army: a shieldbearer, then three shieldbearers
each followed by a priest, then 7 footmen (240, the whole budget).
-}
gauntletPar : Army
gauntletPar =
    shields 1 ++ List.concat (List.repeat 3 (shields 1 ++ priests 1)) ++ footmen 7


shields : Int -> Army
shields n =
    List.repeat n ( Shieldbearer, "Road" )


priests : Int -> Army
priests n =
    List.repeat n ( Priest, "Road" )


{-| On the one lane, "Road", of Drawing Fire, Sappers' Road, Out of
Reach, Heavy Bolts, Tar Road and The Lookout.
-}
footmen : Int -> Army
footmen n =
    List.repeat n ( Footman, "Road" )


scouts : Int -> Army
scouts n =
    List.repeat n ( Scout, "Road" )


{-| On Shield Wall's one lane, "Gated".
-}
gateRams : Int -> Army
gateRams n =
    List.repeat n ( Ram, "Gated" )


gateShields : Int -> Army
gateShields n =
    List.repeat n ( Shieldbearer, "Gated" )


gateFootmen : Int -> Army
gateFootmen n =
    List.repeat n ( Footman, "Gated" )


rams : Int -> Army
rams n =
    List.repeat n ( Ram, "Road" )


{-| Heavy Bolts with every ballista made an archer tower, to show the
ballistas are what the level's lesson depends on.
-}
heavyBoltsWithArchersDefinition : Level.Definition
heavyBoltsWithArchersDefinition =
    Level.definition Levels.heavyBolts
        |> (\definition -> { definition | towers = List.map (\site -> { site | kind = Archer }) definition.towers })


{-| On Boiling Oil's one lane, "Gated".
-}
oilRams : Int -> Army
oilRams n =
    List.repeat n ( Ram, "Gated" )


oilFootmen : Int -> Army
oilFootmen n =
    List.repeat n ( Footman, "Gated" )


{-| Boiling Oil with every cauldron made an archer tower, to show the
cauldrons are what the level's lesson depends on.
-}
boilingOilWithArchersDefinition : Level.Definition
boilingOilWithArchersDefinition =
    Level.definition Levels.boilingOil
        |> (\definition -> { definition | towers = List.map (\site -> { site | kind = Archer }) definition.towers })


{-| Tar Road with its tar pits taken away, to show the tar is what the
level's lesson depends on.
-}
tarRoadWithoutTarDefinition : Level.Definition
tarRoadWithoutTarDefinition =
    Level.definition Levels.tarRoad
        |> (\definition -> { definition | tarPits = [] })


crossroadsWithoutLimitsDefinition : Level.Definition
crossroadsWithoutLimitsDefinition =
    Level.definition Levels.crossroads
        |> (\shipped -> { shipped | name = "Crossroads Without Limits", unitLimits = Level.noLimits })


{-| Reinforcements with wave 2 adding budget but no towers, to show the
new towers are what wave 2 must beat.
-}
reinforcementsWithoutNewTowersDefinition : Level.Definition
reinforcementsWithoutNewTowersDefinition =
    Level.definition Levels.reinforcements
        |> (\definition -> { definition | waves = List.map (\wave -> { wave | towers = [] }) definition.waves })


{-| The Lookout with its lookout tower taken away, to show the lookout is
what the level's lesson depends on.
-}
lookoutRemovedDefinition : Level.Definition
lookoutRemovedDefinition =
    Level.definition Levels.lookout
        |> (\definition -> { definition | towers = List.filter (\site -> site.kind /= Lookout) definition.towers })


{-| Distance between two tile centers, in meters.
-}
distance : Tile -> Tile -> Float
distance one other =
    sqrt (toFloat ((one.column - other.column) ^ 2 + (one.row - other.row) ^ 2))


{-| Whether a cauldron at this tile reaches the spot on Boiling Oil's
lane where units stop for its gate.
-}
coversGateStop : Tile -> Bool
coversGateStop tile =
    case ( List.head (Level.lanes Levels.boilingOil), List.head (Level.gates Levels.boilingOil) ) of
        ( Just lane, Just gate ) ->
            Lane.gateStop lane gate.tile
                |> Maybe.map
                    (\stop ->
                        Point2d.distanceFrom (Board.tileCenter tile) (Lane.pointAt lane stop)
                            |> Quantity.lessThanOrEqualTo (Game.Tower.stats Cauldron).range
                    )
                |> Maybe.withDefault False

        _ ->
            False


sappers : Int -> Army
sappers n =
    List.repeat n ( Sapper, "Road" )


catapults : Int -> Army
catapults n =
    List.repeat n ( Catapult, "Road" )


outOfReachPar : Army
outOfReachPar =
    catapults 3 ++ ( Shieldbearer, "Road" ) :: footmen 9


sappersRoadPar : Army
sappersRoadPar =
    sappers 4 ++ footmen 10


shieldWallPar : Army
shieldWallPar =
    gateRams 4 ++ gateShields 4 ++ gateFootmen 6


{-| Play an army tick by tick (as `Siege.playOut` does) and count the
footmen that reach the keep. A footman that leaves the field from within
one tick's walk of its lane's end has reached the keep: units reach the
keep before towers fire in a tick, so it can't have died there instead.
-}
footmenAtKeep : Level -> Army -> Random.Seed -> Int
footmenAtKeep level army seed =
    let
        oneTick : Float
        oneTick =
            Speed.inMetersPerSecond (Unit.stats Footman).speed * Game.Clock.tickMs / 1000

        start : Game.Game
        start =
            List.foldl
                (\( kind, laneName ) game ->
                    case List.filter (\lane -> Lane.name lane == laneName) (Level.lanes level) of
                        lane :: _ ->
                            Game.deploy kind lane game

                        [] ->
                            game
                )
                (Game.init level seed)
                army
                |> Game.startAssault

        arrived : Game.Game -> Game.Game -> Int
        arrived before after =
            Game.units before
                |> List.filter
                    (\unit ->
                        unit.kind
                            == Footman
                            && not (List.any (\later -> later.id == unit.id) (Game.units after))
                            && (unit.progress |> Quantity.plus (Length.meters oneTick) |> Quantity.greaterThanOrEqualTo (Lane.length unit.lane))
                    )
                |> List.length

        count : Int -> Game.Game -> Int -> Int
        count ticksLeft game total =
            if ticksLeft <= 0 || Game.status game /= Assault Running then
                total

            else
                let
                    next : Game.Game
                    next =
                        Game.steps 1 game
                in
                count (ticksLeft - 1) next (total + arrived game next)
    in
    count 20000 start 0


{-| Play Shield Wall's par army one tick at a time until the gate falls.
For each tick that starts with a shieldbearer attacking the gate and ends
with it still alive: its id, and whether any other unit lost HP.
-}
shieldedTicks : Random.Seed -> List ( Int, Bool )
shieldedTicks seed =
    let
        start : Game.Game
        start =
            List.foldl
                (\( kind, _ ) game ->
                    case Level.lanes Levels.shieldWall of
                        lane :: _ ->
                            Game.deploy kind lane game

                        [] ->
                            game
                )
                (Game.init Levels.shieldWall seed)
                shieldWallPar
                |> Game.startAssault

        atGate : Battle.Unit -> Bool
        atGate unit =
            unit.kind == Shieldbearer && unit.action /= Battle.Walking

        hpOf : Game.Game -> Int -> Maybe Int
        hpOf game id =
            Game.units game |> List.filter (\unit -> unit.id == id) |> List.head |> Maybe.map (.hp >> Hp.left)

        check : Int -> Game.Game -> List ( Int, Bool ) -> List ( Int, Bool )
        check ticksLeft before found =
            if ticksLeft <= 0 || List.isEmpty (Game.gates before) then
                found

            else
                let
                    after : Game.Game
                    after =
                        Game.steps 1 before

                    shielding : List Int
                    shielding =
                        Game.units before
                            |> List.filter atGate
                            |> List.map .id
                            |> List.filter (\id -> hpOf after id /= Nothing)
                in
                case shielding of
                    id :: _ ->
                        let
                            othersHurt : Bool
                            othersHurt =
                                Game.units before
                                    |> List.filter (\unit -> unit.kind /= Shieldbearer)
                                    |> List.any (\unit -> Maybe.withDefault 0 (hpOf after unit.id) < Hp.left unit.hp)
                        in
                        check (ticksLeft - 1) after (( id, othersHurt ) :: found)

                    [] ->
                        check (ticksLeft - 1) after found
    in
    check 20000 start []


{-| As many units as the budget buys, cheapest kind first: each kind up to
the level's limit for it (or as many as the budget buys), then the next
cheapest, sent round-robin across the lanes. Orders the budget or a limit
refuses are skipped when played. (Before Kill Zone limited footmen in
Phase 7 this was the cheapest kind alone; on every other level it still
buys the same units.)
-}
wholeBudget : Level -> Army
wholeBudget level =
    let
        laneNames : List String
        laneNames =
            List.map Lane.name (Level.lanes level)

        upTo : UnitKind -> Int
        upTo kind =
            Level.unitLimit kind level
                |> Maybe.withDefault (Level.budget level // (Unit.stats kind).cost)
    in
    Level.units level
        |> List.sortBy (\kind -> (Unit.stats kind).cost)
        |> List.concatMap (\kind -> List.repeat (upTo kind) kind)
        |> List.indexedMap
            (\i kind ->
                ( kind
                , List.drop (modBy (max 1 (List.length laneNames)) i) laneNames |> List.head |> Maybe.withDefault ""
                )
            )


{-| The par army must win on at least 18 of 20 seeds; the naive army on
none. On a level that offers commands, the naive army must also lose
when it keeps money back and uses them (Phase 10, the owner's rule):
with units dropped from its end to keep money for 3 rallies, and for 6,
rallying the biggest crowd whenever it can, it wins on none.
-}
parArmyTests : ParArmies -> Test
parArmyTests { description, level, wins, loses } =
    Test.describe description
        ([ Test.test (Tuple.first wins ++ " win on at least 18 of 20 seeds") <|
            \_ ->
                Siege.winsOverWaves seeds level (Tuple.second wins)
                    |> Expect.atLeast 18
         , Test.test (Tuple.first loses ++ " win on none of 20 seeds") <|
            \_ ->
                Siege.winsOverWaves seeds level (Tuple.second loses)
                    |> Expect.equal 0
         ]
            ++ (if List.isEmpty (Level.commands level) then
                    []

                else
                    [ Test.test (Tuple.first loses ++ ", keeping money for 3 rallies and for 6 and rallying whenever it can, win on none of 20 seeds") <|
                        \_ ->
                            let
                                budgets : List Int
                                budgets =
                                    Level.budget level :: List.map .budget (Level.waves level)

                                keeping : Int -> List Army
                                keeping rallies =
                                    List.map2 (Siege.leavingForRallies rallies) budgets (Tuple.second loses)
                            in
                            [ 3, 6 ]
                                |> List.map (\rallies -> Siege.winsOverWavesWith Siege.RallyTheCrowd seeds level (keeping rallies))
                                |> Expect.equal [ 0, 0 ]
                    ]
               )
        )


seeds : List Int
seeds =
    List.range 1 20


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ watchWithoutLookoutsDefinition, watchWithoutLimitsDefinition, lastKeepWithoutReserveDefinition, lastKeepWithoutLimitsDefinition, theReserveWithoutReserveDefinition, theReserveWithoutLimitsDefinition, heavyBoltsWithArchersDefinition, boilingOilWithArchersDefinition, tarRoadWithoutTarDefinition, reinforcementsWithoutNewTowersDefinition, lookoutRemovedDefinition, crossroadsWithoutLimitsDefinition ]


inAssault : Game.Game -> Bool
inAssault game =
    case Game.status game of
        Assault _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Over _ ->
            False

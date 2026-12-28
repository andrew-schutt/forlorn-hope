module Game.CombinationTest exposing (suite)

{-| The levels built around towers that work together (Phase 12, parts three
and four), road by road. For each: the strategy it is about wins; clearly
different armies win too, so it isn't a puzzle with one answer; no single
untrained kind wins (`SpamTest` tries trained ones); and without its key tower
it is much easier, so that tower is what the road is about. The two levels
with a reserve have their own tests in `ParArmyTest`.
-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Armory as Armory exposing (Choice(..), Training(..), Upgrades)
import Game.Board exposing (Tile)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Fixtures as Fixtures
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "levels built around towers that work together"
        [ Test.test "every fixture level here is accepted" <|
            \_ ->
                Fixtures.accepted (List.map (\combination -> without combination.key combination.level) combinations)
        , Test.describe "each level" (List.map testsOf combinations)
        , Test.describe "Falling Fire: how long an army stands at the gate decides it"
            [ Test.test "5 rams then 12 footmen win on at least 18 of 20 seeds; 4 rams then 15, at the same price, on at most 2" <|
                \_ ->
                    [ [ ( 5, Ram ), ( 12, Footman ) ], [ ( 4, Ram ), ( 15, Footman ) ] ]
                        |> List.map (Plan "" [] >> wins [] { road = "Gated" } Levels.fallingFire)
                        |> (\counts -> List.map2 (\count check -> check count) counts [ \count -> count >= 18, \count -> count <= 2 ])
                        |> Expect.equal [ True, True ]
            ]
        , Test.describe "The Marksman: marking the cannon is what wins"
            [ Test.test "three armies with sappers win on at least 18 of 20 seeds with the cannon marked, and on none without a mark" <|
                \_ ->
                    [ [ ( 3, Shieldbearer ), ( 3, Sapper ), ( 14, Footman ) ]
                    , [ ( 4, Shieldbearer ), ( 3, Sapper ), ( 12, Footman ) ]
                    , [ ( 1, Shieldbearer ), ( 4, Sapper ), ( 16, Footman ) ]
                    ]
                        |> List.map (\army -> ( wins [ cannonTile ] { road = "Road" } Levels.marksman (Plan "" [] army) >= 18, wins [] { road = "Road" } Levels.marksman (Plan "" [] army) ))
                        |> Expect.equal (List.repeat 3 ( True, 0 ))
            , Test.test "without the shieldbearers to draw the sniper, the sappers lose, marked or not" <|
                \_ ->
                    [ [ cannonTile ], [] ]
                        |> List.map (\marks -> wins marks { road = "Road" } Levels.marksman (Plan "" [] [ ( 3, Sapper ), ( 18, Footman ) ]))
                        |> Expect.equal [ 0, 0 ]
            , Test.test "four of the towers are lookouts with no other tower near enough to speed up" <|
                \_ ->
                    let
                        game : Game.Game
                        game =
                            Game.init Levels.marksman (Random.initialSeed 1)
                    in
                    Level.towers Levels.marksman
                        |> List.filter (\tower -> tower.kind == Lookout)
                        |> List.map (\tower -> List.length (Game.spedUpBy tower.tile game))
                        |> Expect.equal [ 0, 0, 0, 0 ]
            ]
        ]


type alias Force =
    List ( Int, UnitKind )


{-| An army and what it is trained in.
-}
type alias Plan =
    { name : String
    , trained : List ( UnitKind, Training )
    , force : Force
    }


{-| One road of a level, and the tower that makes it what it is.
-}
type alias Combination =
    { level : Level
    , road : String
    , key : TowerKind
    , marks : List Tile
    , core : Plan
    , others : List Plan
    , easierWith : ( String, Force )
    }


combinations : List Combination
combinations =
    [ { level = Levels.downTheBarrel
      , road = "Road"
      , key = Cannon
      , marks = []
      , core = Plan "sappers first" [] [ ( 3, Sapper ), ( 17, Footman ) ]
      , others = [ Plan "a wall of shieldbearers" [] [ ( 6, Shieldbearer ), ( 13, Footman ) ], Plan "sappers and scouts" [] [ ( 5, Sapper ), ( 25, Scout ) ] ]
      , easierWith = ( "footmen and scouts", [ ( 16, Footman ), ( 16, Scout ) ] )
      }
    , { level = Levels.fallingFire
      , road = "Gated"
      , key = Mortar
      , marks = []
      , core = Plan "rams enough to break the gate fast" [] [ ( 5, Ram ), ( 12, Footman ) ]
      , others = [ Plan "catapults from down the road" [] [ ( 3, Catapult ), ( 13, Footman ) ], Plan "catapults and rams" [] [ ( 2, Ram ), ( 2, Catapult ), ( 12, Footman ) ] ]
      , easierWith = ( "footmen alone", [ ( 27, Footman ) ] )
      }
    , { level = Levels.theStorm
      , road = "Road"
      , key = Spire
      , marks = []
      , core = Plan "sappers, then shieldbearers" [] [ ( 2, Sapper ), ( 6, Shieldbearer ), ( 8, Footman ) ]
      , others = [ Plan "sappers and priests" [] [ ( 2, Sapper ), ( 2, Priest ), ( 14, Footman ) ], Plan "many sappers" [] [ ( 5, Sapper ), ( 12, Footman ) ] ]
      , easierWith = ( "no sappers, shieldbearers and priests", [ ( 2, Shieldbearer ), ( 4, Priest ), ( 9, Footman ) ] )
      }
    , { level = Levels.marksman
      , road = "Road"
      , key = Cannon
      , marks = [ cannonTile ]
      , core = Plan "shieldbearers, and sappers sent for the cannon" [] [ ( 3, Shieldbearer ), ( 3, Sapper ), ( 14, Footman ) ]
      , others = [ Plan "catapults" [] [ ( 3, Catapult ), ( 2, Shieldbearer ), ( 10, Footman ) ], Plan "priests" [] [ ( 2, Shieldbearer ), ( 3, Priest ), ( 15, Footman ) ] ]
      , easierWith = ( "footmen and shieldbearers", [ ( 2, Shieldbearer ), ( 18, Footman ) ] )
      }
    , { level = Levels.crossroads
      , road = "West"
      , key = Mortar
      , marks = []
      , core = Plan "sappers for the oil by the gate, then a crowd" [] [ ( 3, Sapper ), ( 20, Footman ) ]
      , others = [ Plan "priests" [] [ ( 6, Priest ), ( 10, Footman ) ], Plan "catapults and priests" [] [ ( 2, Catapult ), ( 4, Priest ), ( 7, Footman ) ], Plan "a priest, sappers and rams" [] [ ( 1, Priest ), ( 2, Sapper ), ( 4, Ram ), ( 8, Footman ) ] ]
      , easierWith = ( "a shieldbearer, rams and footmen", [ ( 1, Shieldbearer ), ( 6, Ram ), ( 8, Footman ) ] )
      }
    , { level = Levels.crossroads
      , road = "North"
      , key = Spire
      , marks = []
      , core = Plan "sappers, then shieldbearers" [ ( Sapper, OneStep Latter ), ( Footman, TwoSteps Former Latter ) ] [ ( 3, Sapper ), ( 5, Shieldbearer ), ( 10, Footman ) ]
      , others = [ Plan "sappers, scouts and footmen" [ ( Sapper, TwoSteps Latter Former ), ( Scout, TwoSteps Former Former ) ] [ ( 4, Sapper ), ( 10, Scout ), ( 13, Footman ) ], Plan "sappers and priests" [ ( Footman, TwoSteps Former Former ), ( Priest, OneStep Former ), ( Sapper, TwoSteps Latter Former ) ] [ ( 4, Sapper ), ( 2, Priest ), ( 12, Footman ) ] ]
      , easierWith = ( "sappers and an untrained crowd", [ ( 3, Sapper ), ( 20, Footman ) ] )
      }
    , { level = Levels.watch
      , road = "South"
      , key = Spire
      , marks = []
      , core = Plan "sappers, then catapults" [] [ ( 3, Sapper ), ( 2, Catapult ), ( 11, Footman ) ]
      , others = [ Plan "sappers, scouts and footmen" [ ( Sapper, TwoSteps Former Former ), ( Scout, TwoSteps Former Former ) ] [ ( 3, Sapper ), ( 10, Scout ), ( 15, Footman ) ], Plan "sappers and shieldbearers" [ ( Sapper, OneStep Latter ), ( Footman, TwoSteps Former Latter ) ] [ ( 3, Sapper ), ( 3, Shieldbearer ), ( 14, Footman ) ] ]
      , easierWith = ( "sappers and a crowd that ignores the tar", [ ( 1, Catapult ), ( 2, Sapper ), ( 18, Footman ) ] )
      }
    , { level = Levels.watch
      , road = "East"
      , key = Cannon
      , marks = []
      , core = Plan "sappers, and priests for those behind" [ ( Footman, TwoSteps Former Former ), ( Priest, OneStep Former ), ( Sapper, TwoSteps Latter Former ) ] [ ( 4, Sapper ), ( 3, Footman ), ( 2, Priest ), ( 9, Footman ) ]
      , others = [ Plan "priests in the middle of a crowd" [ ( Priest, TwoSteps Latter Latter ), ( Footman, OneStep Former ) ] [ ( 10, Footman ), ( 2, Priest ), ( 12, Footman ) ], Plan "rams and a priest" [ ( Priest, OneStep Latter ), ( Ram, OneStep Former ), ( Footman, TwoSteps Latter Former ) ] [ ( 3, Ram ), ( 1, Priest ), ( 16, Footman ) ] ]
      , easierWith = ( "catapults and footmen", [ ( 2, Catapult ), ( 19, Footman ) ] )
      }
    ]


testsOf : Combination -> Test
testsOf combination =
    Test.describe (Level.name combination.level ++ ", " ++ combination.road)
        [ Test.test ("its own strategy (" ++ combination.core.name ++ ") wins on at least 18 of 20 seeds") <|
            \_ ->
                wins combination.marks combination combination.level combination.core
                    |> Expect.atLeast 18
        , Test.test ("so do clearly different armies: " ++ String.join "; " (List.map .name combination.others)) <|
            \_ ->
                combination.others
                    |> List.filter (\plan -> wins [] combination combination.level plan < 18)
                    |> Expect.equal []
        , Test.test "with no more training than plain wins on the levels before pay for" <|
            \_ ->
                combination.core
                    :: combination.others
                    |> List.filter (\plan -> Armory.cost (upgradesOf plan) > winsBefore combination.level)
                    |> Expect.equal []
        , Test.test "no single untrained kind, as many as the budget and limits allow, wins on any of 20 seeds, whichever tower is marked" <|
            \_ ->
                Level.units combination.level
                    |> List.concatMap
                        (\kind ->
                            ([] :: List.map List.singleton (List.map .tile (Level.towers combination.level)))
                                |> List.filter (\marks -> List.isEmpty marks || kind == Sapper)
                                |> List.map (\marks -> ( kind, wins marks combination combination.level (Plan "" [] [ ( Level.budget combination.level // (Unit.stats kind).cost, kind ) ]) ))
                        )
                    |> List.filter (\( _, count ) -> count > 0)
                    |> Expect.equal []
        , Test.test ("without its key tower, an army that never wins (" ++ Tuple.first combination.easierWith ++ ") wins on at least 18 of 20") <|
            \_ ->
                Fixtures.accept (without combination.key combination.level)
                    |> Result.map
                        (\easier ->
                            let
                                plan : Plan
                                plan =
                                    Plan "" [] (Tuple.second combination.easierWith)
                            in
                            ( wins [] combination combination.level plan, wins [] combination easier plan >= 18 )
                        )
                    |> Expect.equal (Ok ( 0, True ))
        ]


upgradesOf : Plan -> Upgrades
upgradesOf plan =
    List.foldl (\( kind, training ) -> Armory.withTraining kind training) Armory.untrained plan.trained


winsBefore : Level -> Int
winsBefore level =
    List.indexedMap Tuple.pair Levels.all
        |> List.filter (\( _, other ) -> other == level)
        |> List.map Tuple.first
        |> List.sum


without : TowerKind -> Level -> Level.Definition
without kind level =
    let
        definition : Level.Definition
        definition =
            Level.definition level
    in
    { definition | towers = List.filter (\tower -> tower.kind /= kind) definition.towers }


{-| On how many of 20 seeds this army, in this order down this road, wins with
these towers marked in turn.
-}
wins : List Tile -> { a | road : String } -> Level -> Plan -> Int
wins marks { road } level plan =
    let
        army : Army
        army =
            List.concatMap (\( count, kind ) -> List.repeat count ( kind, road )) plan.force
    in
    List.range 1 20
        |> List.filter (\seed -> Game.status (Siege.playOutMarking marks (upgradesOf plan) level army (Random.initialSeed seed)) == Over Victory)
        |> List.length


{-| The Marksman's cannon, behind the lookouts.
-}
cannonTile : Tile
cannonTile =
    { column = 11, row = 6 }

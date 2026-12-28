module Game.CombinationTest exposing (suite)

{-| The four levels of Phase 12, part three, each built around one of the new
towers. For each: the strategy it is about wins; clearly different armies win
too, so it isn't a puzzle with one answer; no single untrained kind wins; and
without its key tower it is much easier, so that tower is what the level is
about. (That naive armies lose, and the armies the browser plays win, is in
`ParArmyTest`.)
-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Armory as Armory
import Game.Board exposing (Tile)
import Game.Lane as Lane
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
    Test.describe "levels built around the new towers"
        [ Test.test "every fixture level here is accepted" <|
            \_ ->
                Fixtures.accepted (List.map (\combination -> without combination.key combination.level) combinations)
        , Test.describe "each level" (List.map testsOf combinations)
        , Test.describe "Falling Fire: how long an army stands at the gate decides it"
            [ Test.test "5 rams then 12 footmen win on at least 18 of 20 seeds; 4 rams then 15, at the same price, on at most 2" <|
                \_ ->
                    [ [ ( 5, Ram ), ( 12, Footman ) ], [ ( 4, Ram ), ( 15, Footman ) ] ]
                        |> List.map (wins [] Levels.fallingFire)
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
                        |> List.map (\army -> ( wins [ cannonTile ] Levels.marksman army >= 18, wins [] Levels.marksman army ))
                        |> Expect.equal (List.repeat 3 ( True, 0 ))
            , Test.test "without the shieldbearers to draw the sniper, the sappers lose, marked or not" <|
                \_ ->
                    [ [ cannonTile ], [] ]
                        |> List.map (\marks -> wins marks Levels.marksman [ ( 3, Sapper ), ( 20, Footman ) ])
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


type alias Combination =
    { level : Level
    , key : TowerKind
    , marks : List Tile
    , core : ( String, Force )
    , others : List ( String, Force )
    , easierWith : ( String, Force )
    }


cannonTile : Tile
cannonTile =
    { column = 11, row = 6 }


combinations : List Combination
combinations =
    [ { level = Levels.downTheBarrel
      , key = Cannon
      , marks = []
      , core = ( "sappers first", [ ( 3, Sapper ), ( 17, Footman ) ] )
      , others = [ ( "a wall of shieldbearers", [ ( 6, Shieldbearer ), ( 13, Footman ) ] ), ( "sappers and scouts", [ ( 5, Sapper ), ( 25, Scout ) ] ) ]
      , easierWith = ( "footmen alone", [ ( 25, Footman ) ] )
      }
    , { level = Levels.fallingFire
      , key = Mortar
      , marks = []
      , core = ( "rams enough to break the gate fast", [ ( 5, Ram ), ( 12, Footman ) ] )
      , others = [ ( "catapults from down the road", [ ( 3, Catapult ), ( 13, Footman ) ] ), ( "catapults and rams", [ ( 2, Ram ), ( 2, Catapult ), ( 12, Footman ) ] ) ]
      , easierWith = ( "footmen alone", [ ( 27, Footman ) ] )
      }
    , { level = Levels.theStorm
      , key = Spire
      , marks = []
      , core = ( "sappers, then shieldbearers", [ ( 2, Sapper ), ( 6, Shieldbearer ), ( 8, Footman ) ] )
      , others = [ ( "sappers and priests", [ ( 2, Sapper ), ( 2, Priest ), ( 14, Footman ) ] ), ( "many sappers", [ ( 5, Sapper ), ( 12, Footman ) ] ) ]
      , easierWith = ( "no sappers, shieldbearers and priests", [ ( 2, Shieldbearer ), ( 3, Priest ), ( 12, Footman ) ] )
      }
    , { level = Levels.marksman
      , key = Cannon
      , marks = [ cannonTile ]
      , core = ( "shieldbearers, and sappers sent for the cannon", [ ( 3, Shieldbearer ), ( 3, Sapper ), ( 14, Footman ) ] )
      , others = [ ( "catapults", [ ( 3, Catapult ), ( 2, Shieldbearer ), ( 10, Footman ) ] ), ( "priests", [ ( 2, Shieldbearer ), ( 3, Priest ), ( 15, Footman ) ] ) ]
      , easierWith = ( "footmen alone", [ ( 28, Footman ) ] )
      }
    ]


testsOf : Combination -> Test
testsOf combination =
    Test.describe (Level.name combination.level)
        [ Test.test ("its own strategy (" ++ Tuple.first combination.core ++ ") wins on at least 18 of 20 seeds") <|
            \_ ->
                wins combination.marks combination.level (Tuple.second combination.core)
                    |> Expect.atLeast 18
        , Test.test ("so do clearly different armies: " ++ String.join "; " (List.map Tuple.first combination.others)) <|
            \_ ->
                combination.others
                    |> List.filter (\( _, force ) -> wins [] combination.level force < 18)
                    |> Expect.equal []
        , Test.test "no single untrained kind, as many as the budget and limits allow, wins on any of 20 seeds, whichever tower is marked" <|
            \_ ->
                Level.units combination.level
                    |> List.concatMap
                        (\kind ->
                            ([] :: List.map List.singleton (List.map .tile (Level.towers combination.level)))
                                |> List.filter (\marks -> List.isEmpty marks || kind == Sapper)
                                |> List.map (\marks -> ( kind, wins marks combination.level [ ( Level.budget combination.level // (Unit.stats kind).cost, kind ) ] ))
                        )
                    |> List.filter (\( _, count ) -> count > 0)
                    |> Expect.equal []
        , Test.test ("without its key tower, an army that never wins (" ++ Tuple.first combination.easierWith ++ ") wins on at least 18 of 20") <|
            \_ ->
                Fixtures.accept (without combination.key combination.level)
                    |> Result.map
                        (\easier ->
                            ( wins [] combination.level (Tuple.second combination.easierWith)
                            , wins [] easier (Tuple.second combination.easierWith) >= 18
                            )
                        )
                    |> Expect.equal (Ok ( 0, True ))
        ]


without : TowerKind -> Level -> Level.Definition
without kind level =
    let
        definition : Level.Definition
        definition =
            Level.definition level
    in
    { definition | towers = List.filter (\tower -> tower.kind /= kind) definition.towers }


{-| On how many of 20 seeds this force, in this order down the level's road,
wins with these towers marked in turn.
-}
wins : List Tile -> Level -> Force -> Int
wins marks level force =
    let
        army : Army
        army =
            List.concatMap (\( count, kind ) -> List.repeat count ( kind, Lane.name (Level.firstLane level) )) force
    in
    List.range 1 20
        |> List.filter (\seed -> Game.status (Siege.playOutMarking marks Armory.untrained level army (Random.initialSeed seed)) == Over Victory)
        |> List.length

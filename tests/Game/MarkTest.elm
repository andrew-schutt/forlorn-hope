module Game.MarkTest exposing (suite)

{-| Marking the tower sappers go for (Phase 12, part three; the owner's
choice). With none marked, a sapper stops at the first standing tower beside
its road, so a cheap tower in front shields the one that matters. With one
marked, sappers on a road beside it walk past every other tower to it.
-}

import Expect
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane exposing (Lane)
import Game.Level as Level
import Game.Levels as Levels
import Game.Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "marking the tower sappers attack"
        [ Test.test "with none marked, the first tower beside the road" <|
            \_ ->
                hurtAfter 200 identity
                    |> Expect.equal (Ok [ near ])
        , Test.test "with the far one marked, sappers pass the near one and attack it" <|
            \_ ->
                hurtAfter 300 (Game.markTower far)
                    |> Expect.equal (Ok [ far ])
        , Test.test "once it falls, the rest are attacked as before, those ahead only" <|
            \_ ->
                withGame
                    (Game.markTower far >> Game.setTowerHp far 25 >> Game.steps 500)
                    |> Result.map (\game -> ( Game.markedTower game, hurt game ))
                    |> Expect.equal (Ok ( Nothing, [ far, last ] ))
        , Test.test "a sapper already at work leaves when a tower ahead is marked" <|
            \_ ->
                -- Staying, it would have brought the near one down first.
                withGame
                    (Game.steps 60
                        >> (\atWork ->
                                ( hurt atWork
                                , atWork |> Game.markTower far |> Game.steps 200 |> (\later -> ( hurt later, List.filter (\tower -> tower.condition == Battle.Destroyed) (Game.towers later) |> List.map .tile ))
                                )
                           )
                    )
                    |> Expect.equal (Ok ( [ near ], ( [ near, far ], [] ) ))
        , Test.test "but keeps at it when the marked one is already behind" <|
            \_ ->
                withGame (Game.markTower far >> Game.steps 200 >> Game.markTower near >> Game.steps 60 >> hurt)
                    |> Expect.equal (Ok [ far ])
        , Test.test "marking the marked tower again takes the mark off" <|
            \_ ->
                withGame (Game.markTower far >> Game.markTower far >> Game.markedTower)
                    |> Expect.equal (Ok Nothing)
        , Test.test "marking another moves the mark" <|
            \_ ->
                withGame (Game.markTower far >> Game.markTower near >> Game.markedTower >> Maybe.map .tile)
                    |> Expect.equal (Ok (Just near))
        , Test.test "sappers on a road the marked tower isn't beside take the first on theirs" <|
            \_ ->
                withGame (Game.markTower southern >> Game.steps 200 >> hurt)
                    |> Expect.equal (Ok [ near ])
        , Test.test "only a standing tower that a sapper on some road could reach can be marked" <|
            \_ ->
                withGame
                    (\game ->
                        [ Game.canMark far game
                        , Game.canMark outOfReach game
                        , Game.canMark { column = 0, row = 0 } game
                        , Game.canMark far (Game.setTowerHp far 0 game)
                        ]
                    )
                    |> Expect.equal (Ok [ True, False, False, False ])
        , Test.test "nor any on a level without sappers" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> (\game -> List.any (\tower -> Game.canMark tower.tile game) (Game.towers game))
                    |> Expect.equal False
        , Test.test "a tower can be marked while planning, and the mark lasts into the assault, but not into a new game" <|
            \_ ->
                Fixtures.accept level
                    |> Result.map
                        (\built ->
                            let
                                planning : Game
                                planning =
                                    Game.init built (Random.initialSeed 1) |> Game.markTower far
                            in
                            [ planning, Game.startAssault planning, Game.restart planning ]
                                |> List.map (Game.markedTower >> Maybe.map .tile)
                        )
                    |> Expect.equal (Ok [ Just far, Just far, Nothing ])
        ]



-- HELPERS


{-| Three lookouts (which never shoot) beside the North road's first
straight, one beside the South road, and one two tiles from any road.
-}
level : Level.Definition
level =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | name = "Lookouts", units = Unit.all, towers = List.map (\tile -> { tile = tile, kind = Lookout }) [ near, far, last, southern, outOfReach ] }


near : Tile
near =
    { column = 2, row = 6 }


far : Tile
far =
    { column = 5, row = 6 }


last : Tile
last =
    { column = 7, row = 6 }


southern : Tile
southern =
    { column = 4, row = 2 }


outOfReach : Tile
outOfReach =
    { column = 12, row = 8 }


{-| Something about a game with one sapper on the North road, 1 m along.
-}
withGame : (Game -> a) -> Result String a
withGame read =
    Fixtures.accept level
        |> Result.map
            (\built ->
                read
                    (Game.assaultUnderWay
                        { level = built, seed = Random.initialSeed 1, budget = 100, keepHp = 100, units = [ sapper ], waiting = [], shots = [] }
                    )
            )


sapper : UnitSetup
sapper =
    { kind = Sapper, lane = north, progress = Length.meters 1, hp = 60 }


hurtAfter : Int -> (Game -> Game) -> Result String (List Tile)
hurtAfter ticks prepare =
    withGame (prepare >> Game.steps ticks >> hurt)


{-| The towers that have lost HP, in the level's order.
-}
hurt : Game -> List Tile
hurt game =
    Game.towers game
        |> List.filter
            (\tower ->
                case tower.condition of
                    Battle.Standing { hp } ->
                        not (Hp.isFull hp)

                    Battle.Destroyed ->
                        True
            )
        |> List.map .tile


north : Lane
north =
    Level.firstLane Levels.twoRoads

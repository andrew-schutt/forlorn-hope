module Game.RankTest exposing (suite)

{-| Tower ranks (Phase 12): the same tower, tougher and quicker.
-}

import Expect exposing (Expectation)
import Game exposing (Game)
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Rank(..), TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Tower ranks"
        [ Test.test "a rank is 40 HP and 20% faster fire over the one below" <|
            \_ ->
                List.map (\rank -> ( Tower.maxHp rank Archer, Tower.fasterPercent rank )) [ RankOne, RankTwo, RankThree ]
                    |> Expect.equal [ ( 100, 0 ), ( 140, 20 ), ( 180, 40 ) ]
        , Test.test "every tower starts with its rank's HP: the first assault's, a later wave's and the reserve's" <|
            \_ ->
                withDefenders ranked <|
                    \level ->
                        hpOf (secondWave level)
                            |> Expect.equal [ ( Archer, 140 ), ( Archer, 180 ), ( Cauldron, 140 ), ( Cauldron, 140 ) ]
        , Test.test "setting a tower's HP can't take it over its rank's" <|
            \_ ->
                withDefenders ranked (assault [] >> Game.setTowerHp shooter 1000 >> hpOf >> Expect.equal [ ( Archer, 140 ) ])
        , Test.test "an archer's 40 ticks between shots are 34 at rank II and 29 at rank III" <|
            \_ ->
                [ RankOne, RankTwo, RankThree ]
                    |> List.map (\rank -> waitAfterShot [ archer rank ])
                    |> Expect.equal [ Ok (Just 40), Ok (Just 34), Ok (Just 29) ]
        , Test.test "a lookout's 25% is added to the rank's: 32, 28 and 25 ticks" <|
            \_ ->
                [ RankOne, RankTwo, RankThree ]
                    |> List.map (\rank -> waitAfterShot [ archer rank, lookout RankOne ])
                    |> Expect.equal [ Ok (Just 32), Ok (Just 28), Ok (Just 25) ]
        , Test.test "a lookout's own rank gives it HP, not a stronger speed-up" <|
            \_ ->
                waitAfterShot [ archer RankOne, lookout RankThree ]
                    |> Expect.equal (Ok (Just 32))
        , Test.test "a level says which ranks it has, later waves' and the reserve's included" <|
            \_ ->
                withDefenders ranked (Level.ranks >> Expect.equal [ RankTwo, RankThree ])
        ]


shooter : Tile
shooter =
    { column = 3, row = 6 }


archer : Tower.Rank -> Level.TowerSite
archer rank =
    { tile = shooter, kind = Archer, rank = rank }


lookout : Tower.Rank -> Level.TowerSite
lookout rank =
    { tile = { column = 3, row = 5 }, kind = Lookout, rank = rank }


{-| Two Roads with these defenders and no goals changed.
-}
withDefenders : (Level.Definition -> Level.Definition) -> (Level -> Expectation) -> Expectation
withDefenders change =
    Fixtures.build (change (Level.definition Levels.twoRoads))


{-| A rank II archer, then a wave with a rank III archer and a rank II
cauldron in reserve for each road.
-}
ranked : Level.Definition -> Level.Definition
ranked definition =
    { definition
        | towers = [ archer RankTwo ]
        , waves =
            [ { budget = 10
              , towers = [ { tile = { column = 7, row = 4 }, kind = Archer, rank = RankThree } ]
              , reserve = [ { kind = Cauldron, rank = RankTwo, tiles = [ ( "North", { column = 6, row = 8 } ), ( "South", { column = 6, row = 0 } ) ] } ]
              }
            ]
    }


assault : List { kind : UnitKind, at : Float } -> Level -> Game
assault units level =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 42
        , budget = 0
        , keepHp = 100
        , units = List.map (\unit -> { kind = unit.kind, lane = Level.firstLane level, progress = Length.meters unit.at, hp = 120 }) units
        , waiting = []
        , shots = []
        }


{-| The break after the first wave, with every tower the second brings.
-}
secondWave : Level -> Game
secondWave level =
    assault [] level |> Game.steps 1


hpOf : Game -> List ( TowerKind, Int )
hpOf game =
    Game.towers game
        |> List.map
            (\tower ->
                case tower.condition of
                    Standing { hp } ->
                        ( tower.kind, Hp.left hp )

                    Destroyed ->
                        ( tower.kind, 0 )
            )


{-| The shooter's wait right after its first shot, at a ram in range.
-}
waitAfterShot : List Level.TowerSite -> Result String (Maybe Int)
waitAfterShot towers =
    Level.definition Levels.twoRoads
        |> (\definition -> Fixtures.accept { definition | towers = towers })
        |> Result.map
            (assault [ { kind = Ram, at = 3 } ]
                >> Game.steps 1
                >> Game.towers
                >> List.filter (\tower -> tower.tile == shooter)
                >> List.head
                >> Maybe.andThen
                    (\tower ->
                        case tower.condition of
                            Standing { cooldown } ->
                                Just (Ticks.toInt cooldown)

                            Destroyed ->
                                Nothing
                    )
            )

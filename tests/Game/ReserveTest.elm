module Game.ReserveTest exposing (suite)

{-| The defender that responds (Phase 11): a wave may hold towers in
reserve. When the wave before it ends, each goes up beside the lane the
player has sent the most units down so far, or beside every lane if fewer
than 10 units were sent, so one decoy can't draw it away.
`Game.reserveTarget` says at any moment where it would go,
`Game.reserveAnswered` where it went.
-}

import Expect
import Game exposing (Game, ReserveTarget(..), Status(..))
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level, noLimits)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Length
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the defender's reserve"
        [ onReserveLevel "with fewer than 10 units sent, on all lanes together, the reserve would go to every lane" <|
            \game ->
                [ [], List.repeat 9 ( Footman, "South" ), List.repeat 10 ( Footman, "South" ), List.repeat 5 ( Footman, "South" ) ++ List.repeat 5 ( Scout, "North" ) ]
                    |> List.map (\orders -> target (order orders game))
                    |> Expect.equal [ Just everywhere, Just everywhere, Just [ "South" ], Just [ "North" ] ]
        , Test.test "the reserve's description says how many units the defender must see" <|
            \_ ->
                ( Level.fewestToRead, String.contains "fewer than 10" Level.reserveDescription )
                    |> Expect.equal ( 10, True )
        , onReserveLevel "it follows the lane with the most units; a tie goes to the lane listed first" <|
            \game ->
                [ ( 6, 6 ), ( 6, 7 ), ( 7, 6 ) ]
                    |> List.map (\( north, south ) -> target (order (List.repeat south ( Scout, "South" ) ++ List.repeat north ( Scout, "North" )) game))
                    |> Expect.equal [ Just [ "North" ], Just [ "South" ], Just [ "North" ] ]
        , onReserveLevel "units count, not what they cost: 6 scouts (30) outweigh 5 rams (150)" <|
            order (List.repeat 5 ( Ram, "North" ) ++ List.repeat 6 ( Scout, "South" ))
                >> target
                >> Expect.equal (Just [ "South" ])
        , onReserveLevel "an order taken back no longer counts, and it is that order's lane that loses one, not another unit of its kind" <|
            \game ->
                let
                    ordered : Game
                    ordered =
                        order (List.repeat 6 ( Footman, "South" ) ++ List.repeat 6 ( Footman, "North" )) game

                    without : Int -> Maybe (Maybe (List String))
                    without place =
                        Game.waiting ordered
                            |> List.drop place
                            |> List.head
                            |> Maybe.map (\taken -> target (Game.takeBack place taken ordered))
                in
                -- Six each is North's by the tie.
                ( target ordered, without 0, without 11 )
                    |> Expect.equal ( Just [ "North" ], Just (Just [ "North" ]), Just (Just [ "South" ]) )
        , onReserveLevel "units already gone into the keep still count, and so do units sent during the assault" <|
            \game ->
                -- Nine footmen reach the keep or die within 20 s; the ram,
                -- sent last, is still walking and keeps the wave going.
                order (List.repeat 9 ( Footman, "North" ) ++ [ ( Ram, "North" ) ]) game
                    |> Game.startAssault
                    |> Game.steps 1200
                    |> (\underWay ->
                            ( ( List.map .kind (Game.units underWay), target underWay )
                            , target (order (List.repeat 10 ( Scout, "South" )) underWay)
                            , target (order (List.repeat 11 ( Scout, "South" )) underWay)
                            )
                       )
                    |> Expect.equal ( ( [ Ram ], Just [ "North" ] ), Just [ "North" ], Just [ "South" ] )
        , onReserveLevel "when wave 1 ends, the reserve stands on its tiles for the lane used most, full HP and ready, after the wave's own tower" <|
            \game ->
                [ "North", "South" ]
                    |> List.map (\road -> joinedAfter (List.repeat 10 ( Scout, road )) game)
                    |> Expect.equal
                        [ [ ( planned, Archer, ready Archer ), ( { column = 5, row = 6 }, Ballista, ready Ballista ), ( { column = 10, row = 6 }, Archer, ready Archer ) ]
                        , [ ( planned, Archer, ready Archer ), ( { column = 5, row = 4 }, Ballista, ready Ballista ), ( { column = 10, row = 2 }, Archer, ready Archer ) ]
                        ]
        , onReserveLevel "after a wave of fewer than 10 units, it stands on every lane's tiles" <|
            joinedAfter [ ( Footman, "South" ) ]
                >> List.map (\( tile, kind, _ ) -> ( tile, kind ))
                >> Expect.equal
                    [ ( planned, Archer )
                    , ( { column = 5, row = 6 }, Ballista )
                    , ( { column = 5, row = 4 }, Ballista )
                    , ( { column = 10, row = 2 }, Archer )
                    , ( { column = 10, row = 6 }, Archer )
                    ]
        , onReserveLevel "at the break, the reserve stays where it went, whatever is ordered next" <|
            \game ->
                order (List.repeat 10 ( Scout, "South" )) game
                    |> toBreak
                    |> (\broken -> [ broken, order (List.repeat 12 ( Scout, "North" )) broken ])
                    |> List.map (\at -> ( answered at, Game.towers at |> List.map .tile |> List.member { column = 5, row = 4 } ))
                    |> Expect.equal [ ( Just [ "South" ], True ), ( Just [ "South" ], True ) ]
        , onReserveLevel "once the last reserve is up there is no target; and nothing is answered outside the break" <|
            \game ->
                let
                    broken : Game
                    broken =
                        toBreak game

                    secondWave : Game
                    secondWave =
                        order [ ( Ram, "North" ) ] broken |> Game.startAssault |> Game.steps 10
                in
                ( [ game, broken, secondWave ] |> List.map target
                , [ game, Game.startAssault (order [ ( Ram, "North" ) ] game), secondWave ] |> List.map answered
                )
                    |> Expect.equal ( [ Just everywhere, Nothing, Nothing ], [ Nothing, Nothing, Nothing ] )
        , Test.test "with two waves holding reserves, the second goes by every unit sent so far, not only the last wave's" <|
            \_ ->
                Fixtures.build twoReservesDefinition <|
                    \level ->
                        let
                            secondBreak : Game
                            secondBreak =
                                order (List.repeat 12 ( Scout, "South" )) (start level)
                                    |> toBreak
                                    |> order (List.repeat 11 ( Scout, "North" ))
                                    |> toBreak
                        in
                        ( Game.wave secondBreak, answered secondBreak, Game.towers secondBreak |> List.map .tile |> List.member { column = 12, row = 2 } )
                            |> Expect.equal ( 3, Just [ "South" ], True )
        , Test.test "a later wave's reserve has a target from wave 1, across a wave that has none" <|
            \_ ->
                Fixtures.build lateReserveDefinition <|
                    \level ->
                        ( target (start level), toBreak (start level) |> (\broken -> ( answered broken, target broken )) )
                            |> Expect.equal ( Just everywhere, ( Nothing, Just everywhere ) )
        , Test.test "a level whose waves hold nothing in reserve has no target and answers nothing" <|
            \_ ->
                [ Levels.twoRoads, Levels.reinforcements ]
                    |> List.map (\level -> ( Game.reserveTarget (start level), Game.reserveAnswered (toBreak (start level)) ))
                    |> Expect.equal [ ( Nothing, Nothing ), ( Nothing, Nothing ) ]
        , onReserveLevel "restarting forgets what was sent" <|
            order (List.repeat 10 ( Scout, "South" ))
                >> toBreak
                >> Game.restart
                >> (\again -> ( target again, List.length (Game.towers again) ))
                >> Expect.equal ( Just everywhere, 1 )
        , onReserveLevel "keepTowers drops a reserve tower unless every tile it may take is kept" <|
            \game ->
                Level.keepTowers (\site -> site.tile /= { column = 5, row = 4 }) (Game.level game)
                    |> Level.waves
                    |> List.map (\wave -> ( List.length wave.towers, List.map .kind wave.reserve ))
                    |> Expect.equal [ ( 1, [ Archer ] ) ]
        , Test.test "every built-in reserve tower really stands beside the road it answers: it covers more of that road than of any other" <|
            \_ ->
                Levels.all
                    |> List.concatMap
                        (\level ->
                            List.concatMap .reserve (Level.waves level)
                                |> List.concatMap (\tower -> List.map (\( road, tile ) -> ( tower.kind, road, tile )) tower.tiles)
                                |> List.filter (\( kind, road, tile ) -> not (watchesMost level kind road tile))
                                |> List.map (\( _, road, tile ) -> ( Level.name level, road, tile ))
                        )
                    |> Expect.equal []
        ]


{-| Whether a tower of this kind at this tile has more of this road's
tiles in range than of any other road's.
-}
watchesMost : Level -> TowerKind -> String -> Tile -> Bool
watchesMost level kind road tile =
    let
        inRange : Tile -> Bool
        inRange other =
            sqrt (toFloat ((other.column - tile.column) ^ 2 + (other.row - tile.row) ^ 2)) <= Length.inMeters (Tower.stats kind).range

        covered : Lane -> Int
        covered lane =
            List.length (List.filter inRange (Lane.tiles lane))

        ( own, others ) =
            List.partition (\lane -> Lane.name lane == road) (Level.lanes level)
    in
    List.all (\lane -> List.all (\other -> covered lane > covered other) others) own


onReserveLevel : String -> (Game -> Expect.Expectation) -> Test
onReserveLevel description check =
    Test.test description <|
        \_ -> Fixtures.build reserveLevelDefinition (start >> check)


planned : Tile
planned =
    { column = 13, row = 8 }


{-| Two Roads with one archer, and a wave 2 that brings an archer at a
fixed tile and holds a ballista and an archer in reserve.
-}
reserveLevelDefinition : Level.Definition
reserveLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Reserve Roads"
                    , units = [ Footman, Ram, Scout ]
                    , unitLimits = noLimits
                    , keepHp = 500
                    , towers = [ { tile = { column = 3, row = 6 }, kind = Archer, rank = Tower.RankOne } ]
                    , waves =
                        [ { budget = 100
                          , towers = [ { tile = planned, kind = Archer, rank = Tower.RankOne } ]
                          , reserve =
                                [ { kind = Ballista, rank = Tower.RankOne, tiles = [ ( "North", { column = 5, row = 6 } ), ( "South", { column = 5, row = 4 } ) ] }
                                , { kind = Archer, rank = Tower.RankOne, tiles = [ ( "South", { column = 10, row = 2 } ), ( "North", { column = 10, row = 6 } ) ] }
                                ]
                          }
                        ]
                }
           )


{-| The same with a third wave that holds one more archer in reserve.
-}
twoReservesDefinition : Level.Definition
twoReservesDefinition =
    { reserveLevelDefinition | waves = reserveLevelDefinition.waves ++ [ lastReserve ] }


{-| Three waves, only the last with a reserve.
-}
lateReserveDefinition : Level.Definition
lateReserveDefinition =
    { reserveLevelDefinition | waves = [ { budget = 0, towers = [], reserve = [] }, lastReserve ] }


lastReserve : Level.Wave
lastReserve =
    { budget = 0
    , towers = []
    , reserve = [ { kind = Archer, rank = Tower.RankOne, tiles = [ ( "North", { column = 12, row = 6 } ), ( "South", { column = 12, row = 2 } ) ] } ]
    }


start : Level -> Game
start level =
    Game.init level (Random.initialSeed 7)


ready : TowerKind -> TowerCondition
ready kind =
    Standing { hp = Hp.full (Tower.stats kind).maxHp, cooldown = Ticks.zero }


{-| The names of the lanes the reserve would go to.
-}
target : Game -> Maybe (List String)
target game =
    Game.reserveTarget game |> Maybe.map (roadsOf game)


answered : Game -> Maybe (List String)
answered game =
    Game.reserveAnswered game |> Maybe.map (roadsOf game)


roadsOf : Game -> ReserveTarget -> List String
roadsOf game given =
    case given of
        EveryLane ->
            List.map Lane.name (Level.lanes (Game.level game))

        Beside lane ->
            [ Lane.name lane ]


everywhere : List String
everywhere =
    [ "North", "South" ]


{-| The towers that join after a first wave of these orders.
-}
joinedAfter : List ( UnitKind, String ) -> Game -> List ( Tile, TowerKind, TowerCondition )
joinedAfter orders game =
    order orders game
        |> toBreak
        |> Game.towers
        |> List.drop 1
        |> List.map (\tower -> ( tower.tile, tower.kind, tower.condition ))


order : List ( UnitKind, String ) -> Game -> Game
order orders game =
    List.foldl
        (\( kind, road ) current ->
            Level.lanes (Game.level current)
                |> List.filter (\lane -> Lane.name lane == road)
                |> List.foldl (Game.deploy kind) current
        )
        game
        orders


{-| Start the wave and run it until its field clears (at most 20 000
ticks).
-}
toBreak : Game -> Game
toBreak game =
    let
        go : Int -> Game -> Game
        go left current =
            if left <= 0 || Game.status current == BetweenWaves then
                current

            else
                go (left - 1) (Game.steps 1 current)
    in
    go 20000 (Game.startAssault game)

module Game.LevelTest exposing (suite)

import Expect
import Game.Board as Board exposing (Tile)
import Game.Level as Level exposing (Lane)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Level (the fixed level definition)"
        [ Test.test "there is at least one lane" <|
            \_ ->
                List.isEmpty Level.level.lanes
                    |> Expect.equal False
        , forEachLane "starts on the spawn edge (column 0)" <|
            \lane ->
                List.head (Level.laneTiles lane)
                    |> Maybe.map Tuple.first
                    |> Expect.equal (Just 0)
        , forEachLane "ends next to a keep tile" <|
            \lane ->
                case List.reverse (Level.laneTiles lane) of
                    last :: _ ->
                        List.any (isNeighbor last) Level.keepTiles
                            |> Expect.equal True

                    [] ->
                        Expect.fail "lane has no tiles"
        , forEachLane "is a contiguous chain of neighboring tiles" <|
            \lane ->
                let
                    tiles : List Tile
                    tiles =
                        Level.laneTiles lane
                in
                List.map2 isNeighbor tiles (List.drop 1 tiles)
                    |> List.all identity
                    |> Expect.equal True
        , forEachLane "stays on the board" <|
            \lane ->
                List.all isOnBoard (Level.laneTiles lane)
                    |> Expect.equal True
        , forEachLane "never visits a tile twice" <|
            \lane ->
                let
                    tiles : List Tile
                    tiles =
                        Level.laneTiles lane
                in
                List.length (unique tiles)
                    |> Expect.equal (List.length tiles)
        , Test.test "lanes do not share tiles, so a clicked tile names one lane" <|
            \_ ->
                let
                    all : List Tile
                    all =
                        List.concatMap Level.laneTiles Level.level.lanes
                in
                List.length (unique all)
                    |> Expect.equal (List.length all)
        , Test.test "towers stand on the board, off every lane and off the keep" <|
            \_ ->
                let
                    blocked : List Tile
                    blocked =
                        Level.keepTiles ++ List.concatMap Level.laneTiles Level.level.lanes
                in
                Level.level.towers
                    |> List.filter (\tower -> not (isOnBoard tower.tile) || List.member tower.tile blocked)
                    |> Expect.equal []
        , Test.test "every lane leg is at least one tile long" <|
            \_ ->
                Level.level.lanes
                    |> List.concatMap .legs
                    |> List.filter (\( _, count ) -> count < 1)
                    |> Expect.equal []
        , Test.test "the keep is a non-empty rectangle on the board" <|
            \_ ->
                ( List.isEmpty Level.keepTiles, List.all isOnBoard Level.keepTiles )
                    |> Expect.equal ( False, True )
        , Test.test "keepTiles covers the rectangle between its corners" <|
            \_ ->
                Level.keepTiles
                    |> Expect.equal [ ( 14, 3 ), ( 14, 4 ), ( 14, 5 ) ]
        , Test.test "laneTiles walks the legs in order" <|
            \_ ->
                Level.laneTiles { name = "L", start = ( 2, 2 ), legs = [ ( Level.East, 2 ), ( Level.North, 1 ), ( Level.West, 1 ) ] }
                    |> Expect.equal [ ( 2, 2 ), ( 3, 2 ), ( 4, 2 ), ( 4, 3 ), ( 3, 3 ) ]
        , Test.test "laneAt finds the lane a tile belongs to" <|
            \_ ->
                Level.level.lanes
                    |> List.all
                        (\lane ->
                            List.all (\tile -> Level.laneAt Level.level tile == Just lane) (Level.laneTiles lane)
                        )
                    |> Expect.equal True
        , Test.test "laneAt returns Nothing for a tower tile" <|
            \_ ->
                Level.level.towers
                    |> List.filterMap (\tower -> Level.laneAt Level.level tower.tile)
                    |> Expect.equal []
        ]


forEachLane : String -> (Lane -> Expect.Expectation) -> Test
forEachLane description check =
    Test.describe ("every lane " ++ description)
        (List.map (\lane -> Test.test lane.name (\_ -> check lane)) Level.level.lanes)


isNeighbor : Tile -> Tile -> Bool
isNeighbor ( c1, r1 ) ( c2, r2 ) =
    abs (c1 - c2) + abs (r1 - r2) == 1


isOnBoard : Tile -> Bool
isOnBoard ( column, row ) =
    column >= 0 && column < Board.columns && row >= 0 && row < Board.rows


unique : List Tile -> List Tile
unique tiles =
    List.foldl
        (\tile acc ->
            if List.member tile acc then
                acc

            else
                tile :: acc
        )
        []
        tiles

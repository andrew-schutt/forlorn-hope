module Game.BoardTest exposing (suite)

import Expect
import Fuzz
import Game.Board as Board
import Point2d
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Board"
        (List.map boardOfSize
            [ { columns = 15, rows = 9 }
            , { columns = 4, rows = 7 }
            , { columns = 25, rows = 14 }
            ]
        )


boardOfSize : Board.Size -> Test
boardOfSize size =
    Test.describe (String.fromInt size.columns ++ " x " ++ String.fromInt size.rows)
        [ Test.test "the center of every tile maps back to that tile" <|
            \_ ->
                Board.allTiles size
                    |> List.filter (\tile -> Board.tileAt size (Board.tileCenter tile) /= Just tile)
                    |> Expect.equal []
        , Test.test "a point just inside the south-west corner is tile (0, 0)" <|
            \_ ->
                Board.tileAt size (Point2d.meters 0.01 0.01)
                    |> Expect.equal (Just { column = 0, row = 0 })
        , Test.test "a point just inside the north-east corner is the last tile" <|
            \_ ->
                Board.tileAt size (Point2d.meters (toFloat size.columns - 0.01) (toFloat size.rows - 0.01))
                    |> Expect.equal (Just { column = size.columns - 1, row = size.rows - 1 })
        , Test.fuzz (offBoardPoint size) "points outside the board map to no tile" <|
            \( x, y ) ->
                Board.tileAt size (Point2d.meters x y)
                    |> Expect.equal Nothing
        , Test.test "the far edges themselves are off the board" <|
            \_ ->
                [ Board.tileAt size (Point2d.meters (toFloat size.columns) 1)
                , Board.tileAt size (Point2d.meters 1 (toFloat size.rows))
                , Board.tileAt size (Point2d.meters -0.01 1)
                ]
                    |> Expect.equal [ Nothing, Nothing, Nothing ]
        , Test.test "allTiles lists every tile exactly once" <|
            \_ ->
                Board.allTiles size
                    |> Expect.equalLists
                        (List.range 0 (size.columns - 1)
                            |> List.concatMap (\column -> List.range 0 (size.rows - 1) |> List.map (\row -> { column = column, row = row }))
                            |> List.sortBy (\{ column, row } -> ( row, column ))
                        )
        , Test.test "contains says whether a tile is on the board" <|
            \_ ->
                [ { column = 0, row = 0 }, { column = size.columns - 1, row = size.rows - 1 }, { column = size.columns, row = 0 }, { column = 0, row = size.rows }, { column = -1, row = 0 }, { column = 0, row = -1 } ]
                    |> List.map (Board.contains size)
                    |> Expect.equal [ True, True, False, False, False, False ]
        ]


{-| A point beyond one of the four edges, by at least 1 cm.
-}
offBoardPoint : Board.Size -> Fuzz.Fuzzer ( Float, Float )
offBoardPoint size =
    let
        w : Float
        w =
            toFloat size.columns

        h : Float
        h =
            toFloat size.rows

        anywhere : Fuzz.Fuzzer Float
        anywhere =
            Fuzz.floatRange -100 100
    in
    Fuzz.oneOf
        [ Fuzz.pair (Fuzz.floatRange -100 -0.01) anywhere
        , Fuzz.pair (Fuzz.floatRange (w + 0.01) 100) anywhere
        , Fuzz.pair anywhere (Fuzz.floatRange -100 -0.01)
        , Fuzz.pair anywhere (Fuzz.floatRange (h + 0.01) 100)
        ]

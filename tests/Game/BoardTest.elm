module Game.BoardTest exposing (suite)

import Expect
import Fuzz
import Game.Board as Board
import Point2d
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Board"
        [ Test.fuzz onBoardTile "the center of every tile maps back to that tile" <|
            \tile ->
                Board.tileAt (Board.tileCenter tile)
                    |> Expect.equal (Just tile)
        , Test.test "a point just inside the south-west corner is tile (0, 0)" <|
            \_ ->
                Board.tileAt (Point2d.meters 0.01 0.01)
                    |> Expect.equal (Just ( 0, 0 ))
        , Test.test "a point just inside the north-east corner is the last tile" <|
            \_ ->
                Board.tileAt (Point2d.meters (toFloat Board.columns - 0.01) (toFloat Board.rows - 0.01))
                    |> Expect.equal (Just ( Board.columns - 1, Board.rows - 1 ))
        , Test.fuzz offBoardPoint "points outside the board map to no tile" <|
            \( x, y ) ->
                Board.tileAt (Point2d.meters x y)
                    |> Expect.equal Nothing
        , Test.test "the far edges themselves are off the board" <|
            \_ ->
                [ Board.tileAt (Point2d.meters (toFloat Board.columns) 1)
                , Board.tileAt (Point2d.meters 1 (toFloat Board.rows))
                , Board.tileAt (Point2d.meters -0.01 1)
                ]
                    |> Expect.equal [ Nothing, Nothing, Nothing ]
        , Test.test "allTiles lists every tile exactly once" <|
            \_ ->
                List.length Board.allTiles
                    |> Expect.equal (Board.columns * Board.rows)
        ]


onBoardTile : Fuzz.Fuzzer ( Int, Int )
onBoardTile =
    Fuzz.pair (Fuzz.intRange 0 (Board.columns - 1)) (Fuzz.intRange 0 (Board.rows - 1))


{-| A point beyond one of the four edges, by at least 1 cm.
-}
offBoardPoint : Fuzz.Fuzzer ( Float, Float )
offBoardPoint =
    let
        w : Float
        w =
            toFloat Board.columns

        h : Float
        h =
            toFloat Board.rows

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

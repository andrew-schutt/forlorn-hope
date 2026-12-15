module Game.TicksTest exposing (suite)

import Expect
import Fuzz
import Game.Ticks as Ticks
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Ticks: a count of simulation ticks, never negative"
        [ Test.fuzz Fuzz.int "a count made from any whole number is never negative" <|
            \n ->
                Ticks.fromInt n
                    |> Ticks.toInt
                    |> Expect.equal (max 0 n)
        , Test.fuzz Fuzz.int "counting down takes one tick off, and stops at zero" <|
            \n ->
                Ticks.fromInt n
                    |> Ticks.countDown
                    |> Ticks.toInt
                    |> Expect.equal (max 0 (max 0 n - 1))
        , Test.test "zero is zero, and only zero is zero" <|
            \_ ->
                [ Ticks.zero, Ticks.fromInt 0, Ticks.fromInt -3, Ticks.fromInt 1 ]
                    |> List.map Ticks.isZero
                    |> Expect.equal [ True, True, True, False ]
        ]

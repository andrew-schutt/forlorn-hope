module Game.ClockTest exposing (suite)

import Expect
import Fuzz
import Game.Clock as Clock
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Clock"
        [ Test.describe "accumulate (fixed-timestep accumulator)"
            [ Test.test "a 10-second frame (tab was in the background) runs at most the capped number of ticks" <|
                \_ ->
                    Clock.accumulate 0 10000
                        |> .ticks
                        |> Expect.equal Clock.maxTicksPerFrame
            , Test.test "a 10-second frame leaves less than one tick in the accumulator" <|
                \_ ->
                    Clock.accumulate 0 10000
                        |> .accumulator
                        |> Expect.lessThan Clock.tickMs
            , Test.fuzz2 accumulatorFuzzer Fuzz.float "for any frame delta (even NaN or infinite), ticks stay within 0..cap" <|
                \accumulator delta ->
                    Clock.accumulate accumulator delta
                        |> .ticks
                        |> Expect.all [ Expect.atLeast 0, Expect.atMost Clock.maxTicksPerFrame ]
            , Test.fuzz2 accumulatorFuzzer Fuzz.float "for any frame delta (even NaN or infinite), the leftover stays in [0, one tick)" <|
                \accumulator delta ->
                    Clock.accumulate accumulator delta
                        |> .accumulator
                        |> Expect.all [ Expect.atLeast 0, Expect.lessThan Clock.tickMs ]
            , Test.test "a frame shorter than a tick runs no tick but keeps the time" <|
                \_ ->
                    Clock.accumulate 0 (Clock.tickMs / 2)
                        |> Expect.equal { ticks = 0, accumulator = Clock.tickMs / 2 }
            , Test.test "two half-tick frames add up to one tick" <|
                \_ ->
                    let
                        first : { ticks : Int, accumulator : Float }
                        first =
                            Clock.accumulate 0 (Clock.tickMs * 0.6)
                    in
                    Clock.accumulate first.accumulator (Clock.tickMs * 0.6)
                        |> .ticks
                        |> Expect.equal 1
            , Test.test "negative deltas run nothing" <|
                \_ ->
                    Clock.accumulate 0 -50
                        |> Expect.equal { ticks = 0, accumulator = 0 }
            , Test.test "the same 2 seconds of play runs about 120 ticks at 60 fps and at 30 fps" <|
                \_ ->
                    ( totalTicks (List.repeat 120 (1000 / 60))
                    , totalTicks (List.repeat 60 (1000 / 30))
                    )
                        |> Expect.all
                            [ Tuple.first >> Expect.all [ Expect.atLeast 119, Expect.atMost 120 ]
                            , Tuple.second >> Expect.all [ Expect.atLeast 119, Expect.atMost 120 ]
                            ]
            ]
        , Test.describe "Clock (running or paused)"
            [ Test.fuzz Fuzz.niceFloat "a paused clock runs no ticks, whatever the frame delta" <|
                \delta ->
                    Clock.start
                        |> Clock.pause
                        |> Clock.advance delta
                        |> Tuple.first
                        |> Expect.equal 0
            , Test.test "a running clock runs ticks" <|
                \_ ->
                    Clock.start
                        |> Clock.advance 70
                        |> Tuple.first
                        |> Expect.equal 4
            , Test.test "resuming a paused clock runs ticks again" <|
                \_ ->
                    Clock.start
                        |> Clock.pause
                        |> Clock.resume
                        |> Clock.advance 70
                        |> Tuple.first
                        |> Expect.equal 4
            , Test.test "isPaused tells the two apart" <|
                \_ ->
                    ( Clock.isPaused Clock.start, Clock.isPaused (Clock.pause Clock.start) )
                        |> Expect.equal ( False, True )
            ]
        ]


accumulatorFuzzer : Fuzz.Fuzzer Float
accumulatorFuzzer =
    Fuzz.floatRange 0 (Clock.tickMs * 0.999)


totalTicks : List Float -> Int
totalTicks deltas =
    deltas
        |> List.foldl
            (\delta ( ticks, accumulator ) ->
                let
                    result : { ticks : Int, accumulator : Float }
                    result =
                        Clock.accumulate accumulator delta
                in
                ( ticks + result.ticks, result.accumulator )
            )
            ( 0, 0 )
        |> Tuple.first

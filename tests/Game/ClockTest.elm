module Game.ClockTest exposing (suite)

import Expect
import Fuzz
import Game.Clock as Clock
import Game.Ticks as Ticks
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Clock"
        [ Test.test "ticks as seconds: every whole number of seconds up to 2 minutes is exact, and any part of a second counts as one more" <|
            \_ ->
                List.range 0 120
                    |> List.filter (\n -> ( Clock.toSeconds (Ticks.fromInt (n * 60)), Clock.toSeconds (Ticks.fromInt (n * 60 + 1)) ) /= ( n, n + 1 ))
                    |> Expect.equal []
        , Test.describe "accumulate (fixed-timestep accumulator)"
            [ Test.test "a 10-second frame (tab was in the background) runs at most the capped number of ticks" <|
                \_ ->
                    Clock.accumulate Clock.Normal 0 10000
                        |> .ticks
                        |> Expect.equal Clock.maxTicksPerFrame
            , Test.test "a 10-second frame leaves less than one tick in the accumulator" <|
                \_ ->
                    Clock.accumulate Clock.Normal 0 10000
                        |> .accumulator
                        |> Expect.lessThan Clock.tickMs
            , Test.fuzz3 speedFuzzer Fuzz.float Fuzz.float "at either speed, for any carried time and frame delta (even NaN or infinite), ticks stay within 0..that speed's cap" <|
                \speed accumulator delta ->
                    Clock.accumulate speed accumulator delta
                        |> .ticks
                        |> Expect.all [ Expect.atLeast 0, Expect.atMost (Clock.ticksPerFrameCap speed) ]
            , Test.fuzz3 speedFuzzer Fuzz.float Fuzz.float "at either speed, for any carried time and frame delta (even NaN or infinite), the leftover stays in [0, one tick)" <|
                \speed accumulator delta ->
                    Clock.accumulate speed accumulator delta
                        |> .accumulator
                        |> Expect.all [ Expect.atLeast 0, Expect.lessThan Clock.tickMs ]
            , Test.test "a frame shorter than a tick runs no tick but keeps the time" <|
                \_ ->
                    Clock.accumulate Clock.Normal 0 (Clock.tickMs / 2)
                        |> Expect.equal { ticks = 0, accumulator = Clock.tickMs / 2 }
            , Test.test "two half-tick frames add up to one tick" <|
                \_ ->
                    let
                        first : { ticks : Int, accumulator : Float }
                        first =
                            Clock.accumulate Clock.Normal 0 (Clock.tickMs * 0.6)
                    in
                    Clock.accumulate Clock.Normal first.accumulator (Clock.tickMs * 0.6)
                        |> .ticks
                        |> Expect.equal 1
            , Test.test "negative deltas run nothing" <|
                \_ ->
                    Clock.accumulate Clock.Normal 0 -50
                        |> Expect.equal { ticks = 0, accumulator = 0 }
            , Test.test "the same 2 seconds of play runs about 120 ticks at 60 fps and at 30 fps" <|
                \_ ->
                    ( totalTicks Clock.Normal (List.repeat 120 (1000 / 60))
                    , totalTicks Clock.Normal (List.repeat 60 (1000 / 30))
                    )
                        |> Expect.all
                            [ Tuple.first >> Expect.all [ Expect.atLeast 119, Expect.atMost 120 ]
                            , Tuple.second >> Expect.all [ Expect.atLeast 119, Expect.atMost 120 ]
                            ]
            , Test.test "at double speed, the same 2 seconds of play runs about 240 ticks at 60 fps and at 30 fps" <|
                \_ ->
                    ( totalTicks Clock.Double (List.repeat 120 (1000 / 60))
                    , totalTicks Clock.Double (List.repeat 60 (1000 / 30))
                    )
                        |> Expect.all
                            [ Tuple.first >> Expect.all [ Expect.atLeast 239, Expect.atMost 240 ]
                            , Tuple.second >> Expect.all [ Expect.atLeast 239, Expect.atMost 240 ]
                            ]
            , Test.test "the cap is maxTicksPerFrame at normal speed and twice that at double speed" <|
                \_ ->
                    ( Clock.ticksPerFrameCap Clock.Normal, Clock.ticksPerFrameCap Clock.Double )
                        |> Expect.equal ( Clock.maxTicksPerFrame, 2 * Clock.maxTicksPerFrame )
            , Test.test "at double speed, a 10-second frame runs only the double-speed cap" <|
                \_ ->
                    Clock.accumulate Clock.Double 0 10000
                        |> .ticks
                        |> Expect.equal (2 * Clock.maxTicksPerFrame)
            ]
        , Test.describe "Clock (running or paused)"
            [ Test.fuzz3 speedFuzzer pauseReasonFuzzer Fuzz.float "a paused clock runs no ticks, at either speed and for either reason, whatever the frame delta (including NaN and infinities)" <|
                \speed reason delta ->
                    Clock.start
                        |> Clock.setSpeed speed
                        |> Clock.pause reason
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
                        |> Clock.pause Clock.TabHidden
                        |> Clock.resume
                        |> Clock.advance 70
                        |> Tuple.first
                        |> Expect.equal 4
            , Test.test "isPaused tells the two apart" <|
                \_ ->
                    ( Clock.isPaused Clock.start, Clock.isPaused (Clock.pause Clock.PlayerPaused Clock.start) )
                        |> Expect.equal ( False, True )
            , Test.test "a paused clock remembers why it was paused; a running one has no reason" <|
                \_ ->
                    ( Clock.pausedBecause Clock.start
                    , Clock.pausedBecause (Clock.pause Clock.TabHidden Clock.start)
                    , Clock.pausedBecause (Clock.pause Clock.PlayerPaused Clock.start)
                    )
                        |> Expect.equal ( Nothing, Just Clock.TabHidden, Just Clock.PlayerPaused )
            , Test.test "pausing an already-paused clock keeps the first reason" <|
                \_ ->
                    Clock.start
                        |> Clock.pause Clock.PlayerPaused
                        |> Clock.pause Clock.TabHidden
                        |> Clock.pausedBecause
                        |> Expect.equal (Just Clock.PlayerPaused)
            ]
        , Test.describe "Clock speed"
            [ Test.test "a new clock runs at normal speed" <|
                \_ ->
                    Clock.speed Clock.start |> Expect.equal Clock.Normal
            , Test.test "at double speed, a 70 ms frame runs 8 ticks (4 at normal speed)" <|
                \_ ->
                    Clock.start
                        |> Clock.setSpeed Clock.Double
                        |> Clock.advance 70
                        |> Tuple.first
                        |> Expect.equal 8
            , Test.test "pausing and resuming keeps the speed" <|
                \_ ->
                    Clock.start
                        |> Clock.setSpeed Clock.Double
                        |> Clock.pause Clock.PlayerPaused
                        |> Clock.resume
                        |> Clock.speed
                        |> Expect.equal Clock.Double
            , Test.test "changing speed while paused stays paused" <|
                \_ ->
                    Clock.start
                        |> Clock.pause Clock.PlayerPaused
                        |> Clock.setSpeed Clock.Double
                        |> Expect.all
                            [ Clock.isPaused >> Expect.equal True
                            , Clock.speed >> Expect.equal Clock.Double
                            ]
            , Test.test "restarting keeps the speed but clears a pause" <|
                \_ ->
                    Clock.start
                        |> Clock.setSpeed Clock.Double
                        |> Clock.pause Clock.TabHidden
                        |> Clock.restart
                        |> (\clock -> ( Clock.speed clock, Clock.isPaused clock ))
                        |> Expect.equal ( Clock.Double, False )
            ]
        ]


speedFuzzer : Fuzz.Fuzzer Clock.Speed
speedFuzzer =
    Fuzz.oneOfValues [ Clock.Normal, Clock.Double ]


pauseReasonFuzzer : Fuzz.Fuzzer Clock.PauseReason
pauseReasonFuzzer =
    Fuzz.oneOfValues [ Clock.TabHidden, Clock.PlayerPaused ]


totalTicks : Clock.Speed -> List Float -> Int
totalTicks speed deltas =
    deltas
        |> List.foldl
            (\delta ( ticks, accumulator ) ->
                let
                    result : { ticks : Int, accumulator : Float }
                    result =
                        Clock.accumulate speed accumulator delta
                in
                ( ticks + result.ticks, result.accumulator )
            )
            ( 0, 0 )
        |> Tuple.first

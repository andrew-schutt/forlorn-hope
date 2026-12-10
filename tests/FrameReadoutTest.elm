module FrameReadoutTest exposing (suite)

import Expect
import FrameReadout
import Fuzz
import Test exposing (Test)


suite : Test
suite =
    Test.describe "FrameReadout"
        [ Test.test "starts hidden, with no text" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.summary
                    |> Expect.equal Nothing
        , Test.test "while hidden, frames are not recorded" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.record 16
                    |> FrameReadout.toggle
                    |> FrameReadout.summary
                    |> Expect.equal (Just "Frame time: waiting for frames…")
        , Test.test "shows the average and the worst of the recorded frames" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.toggle
                    |> FrameReadout.record 10
                    |> FrameReadout.record 20
                    |> FrameReadout.record 30
                    |> FrameReadout.summary
                    |> Expect.equal (Just "Frame time: 20.0 ms average (50 fps), worst 30.0 ms, last 3 frames")
        , Test.fuzz (Fuzz.list Fuzz.float) "whatever deltas arrive (even 0, negative, NaN or infinite), the text never shows Infinity or NaN" <|
            \deltas ->
                List.foldl FrameReadout.record (FrameReadout.toggle FrameReadout.hidden) deltas
                    |> FrameReadout.summary
                    |> Maybe.withDefault ""
                    |> (\text -> String.contains "Infinity" text || String.contains "NaN" text)
                    |> Expect.equal False
        , Test.test "a huge but finite delta (found by the fuzzer) is capped at one minute, not shown as Infinity" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.toggle
                    |> FrameReadout.record 1.797693134862316e307
                    |> FrameReadout.summary
                    |> Expect.equal (Just "Frame time: 60000.0 ms average (0 fps), worst 60000.0 ms, last 1 frames")
        , Test.test "a tiny positive delta (found by the fuzzer) is raised to 0.01 ms, so fps stays finite" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.toggle
                    |> FrameReadout.record 2.848094538889218e-306
                    |> FrameReadout.summary
                    |> Expect.equal (Just "Frame time: 0.0 ms average (100000 fps), worst 0.0 ms, last 1 frames")
        , Test.fuzz (Fuzz.list (Fuzz.floatRange 1 100)) "keeps at most the last 60 frames" <|
            \deltas ->
                List.foldl FrameReadout.record (FrameReadout.toggle FrameReadout.hidden) deltas
                    |> FrameReadout.sampleCount
                    |> Expect.equal (min 60 (List.length deltas))
        , Test.test "toggling twice hides it again and forgets the samples" <|
            \_ ->
                FrameReadout.hidden
                    |> FrameReadout.toggle
                    |> FrameReadout.record 16
                    |> FrameReadout.toggle
                    |> Expect.all
                        [ FrameReadout.summary >> Expect.equal Nothing
                        , FrameReadout.toggle >> FrameReadout.sampleCount >> Expect.equal 0
                        ]
        ]

module FrameReadout exposing (FrameReadout, hidden, isShown, record, sampleCount, summary, toggle)

{-| The HUD's frame-time readout, toggled with the F key.

While hidden it records nothing, so a hidden readout never holds stale
samples. While shown it keeps the last `maxSamples` frame deltas.

-}


type FrameReadout
    = ReadoutHidden
    | ReadoutShown (List Float)


maxSamples : Int
maxSamples =
    60


{-| Shortest and longest frame times recorded, in ms. Deltas outside this
range are recorded as the nearest bound, so the arithmetic in `summary` (sums,
`* 10`, `1000 /`) can never overflow to Infinity.
-}
minDeltaMs : Float
minDeltaMs =
    0.01


maxDeltaMs : Float
maxDeltaMs =
    60000


hidden : FrameReadout
hidden =
    ReadoutHidden


toggle : FrameReadout -> FrameReadout
toggle readout =
    case readout of
        ReadoutHidden ->
            ReadoutShown []

        ReadoutShown _ ->
            ReadoutHidden


{-| Record one frame's delta in milliseconds (newest first). Values that
aren't a real frame time (zero, negative, NaN, infinite) are ignored, and
real ones are clamped to 0.01 ms – one minute, so the summary can never
show "Infinity" or "NaN".
-}
record : Float -> FrameReadout -> FrameReadout
record deltaMs readout =
    case readout of
        ReadoutHidden ->
            ReadoutHidden

        ReadoutShown samples ->
            if deltaMs > 0 && not (isInfinite deltaMs) then
                ReadoutShown (List.take maxSamples (clamp minDeltaMs maxDeltaMs deltaMs :: samples))

            else
                readout


isShown : FrameReadout -> Bool
isShown readout =
    readout /= ReadoutHidden


{-| @test-helper: only tests use this so far.
-}
sampleCount : FrameReadout -> Int
sampleCount readout =
    case readout of
        ReadoutHidden ->
            0

        ReadoutShown samples ->
            List.length samples


{-| The text to show, or `Nothing` when the readout is hidden.
-}
summary : FrameReadout -> Maybe String
summary readout =
    case readout of
        ReadoutHidden ->
            Nothing

        ReadoutShown [] ->
            Just "Frame time: waiting for frames…"

        ReadoutShown samples ->
            let
                count : Int
                count =
                    List.length samples

                average : Float
                average =
                    List.sum samples / toFloat count

                worst : Float
                worst =
                    List.maximum samples |> Maybe.withDefault average
            in
            Just
                ("Frame time: "
                    ++ oneDecimal average
                    ++ " ms average ("
                    ++ String.fromInt (round (1000 / average))
                    ++ " fps), worst "
                    ++ oneDecimal worst
                    ++ " ms, last "
                    ++ String.fromInt count
                    ++ " frames"
                )


oneDecimal : Float -> String
oneDecimal value =
    let
        tenths : Int
        tenths =
            round (value * 10)
    in
    String.fromInt (tenths // 10) ++ "." ++ String.fromInt (modBy 10 tenths)

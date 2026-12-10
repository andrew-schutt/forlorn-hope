module Game.Clock exposing
    ( Clock
    , accumulate
    , advance
    , isPaused
    , maxTicksPerFrame
    , pause
    , resume
    , start
    , tickMs
    )

{-| Turns browser frame times into a whole number of fixed simulation ticks.

The simulation always advances in steps of exactly `tickMs`, so it behaves the
same at any frame rate. Leftover time is carried to the next frame.

Safety: browsers pause animation frames in background tabs, and the first
frame back can report many seconds. Each frame's delta is clamped to
`maxFrameDeltaMs`, at most `maxTicksPerFrame` ticks run per frame, and any
excess time is dropped instead of caught up.

-}


{-| Either running (with the time carried over from the last frame, in
milliseconds) or paused. A paused clock has no carried-over time, so a stale
accumulator can't survive a pause.
-}
type Clock
    = Running Float
    | Paused


{-| One simulation tick: 1/60 of a second, in milliseconds.
-}
tickMs : Float
tickMs =
    1000 / 60


maxFrameDeltaMs : Float
maxFrameDeltaMs =
    250


maxTicksPerFrame : Int
maxTicksPerFrame =
    5


start : Clock
start =
    Running 0


pause : Clock -> Clock
pause _ =
    Paused


resume : Clock -> Clock
resume clock =
    case clock of
        Paused ->
            Running 0

        Running _ ->
            clock


isPaused : Clock -> Bool
isPaused clock =
    clock == Paused


{-| Feed one frame's delta (milliseconds) to the clock. Returns how many ticks
to run now, and the updated clock.
-}
advance : Float -> Clock -> ( Int, Clock )
advance deltaMs clock =
    case clock of
        Paused ->
            ( 0, Paused )

        Running carried ->
            let
                result : { ticks : Int, accumulator : Float }
                result =
                    accumulate carried deltaMs
            in
            ( result.ticks, Running result.accumulator )


{-| The pure accumulator step: carried-over time and a frame delta in, ticks to
run and new carried-over time out.

Guarantees, for any inputs (including NaN and infinities):
`0 <= ticks <= maxTicksPerFrame` and `0 <= accumulator < tickMs`.

-}
accumulate : Float -> Float -> { ticks : Int, accumulator : Float }
accumulate carried deltaMs =
    let
        total : Float
        total =
            sanitize tickMs carried + sanitize maxFrameDeltaMs deltaMs

        wholeTicks : Int
        wholeTicks =
            floor (total / tickMs)

        leftover : Float
        leftover =
            total - toFloat wholeTicks * tickMs
    in
    { ticks = min maxTicksPerFrame wholeTicks
    , accumulator =
        -- Guard against floating-point rounding putting the leftover a hair
        -- outside [0, tickMs).
        if leftover >= 0 && leftover < tickMs then
            leftover

        else
            0
    }


{-| Clamp to [0, upper]; NaN and negative values become 0.
-}
sanitize : Float -> Float -> Float
sanitize upper value =
    if value > 0 then
        min upper value

    else
        0

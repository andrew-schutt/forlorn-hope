module Game.Clock exposing
    ( Clock
    , PauseReason(..)
    , Speed(..)
    , accumulate
    , advance
    , isPaused
    , maxTicksPerFrame
    , pause
    , pausedBecause
    , restart
    , resume
    , setSpeed
    , speed
    , start
    , tickMs
    , ticksPerFrameCap
    , toSeconds
    )

{-| Turns browser frame times into a whole number of fixed simulation ticks.

The simulation always advances in steps of exactly `tickMs`, so it behaves the
same at any frame rate. Leftover time is carried to the next frame. At double
speed each frame counts for twice its time, so twice as many ticks run.

Safety: browsers pause animation frames in background tabs, and the first
frame back can report many seconds. Each frame's delta is clamped to
`maxFrameDeltaMs`, at most `ticksPerFrameCap` ticks run per frame
(`maxTicksPerFrame` at normal speed, twice that at double speed), and any
excess time is dropped instead of caught up.

-}

import Game.Ticks as Ticks exposing (Ticks)


{-| A speed, and either running (with the time carried over from the last
frame, in milliseconds) or paused for a reason. A paused clock has no
carried-over time, so a stale accumulator can't survive a pause.
-}
type Clock
    = Clock Speed Run


type Run
    = Running Float
    | Paused PauseReason


{-| How fast the game runs: one tick per `tickMs` of real time, or two.
-}
type Speed
    = Normal
    | Double


{-| Why a clock is paused: the browser tab was hidden, or the player pressed
Pause.
-}
type PauseReason
    = TabHidden
    | PlayerPaused


{-| One simulation tick: 1/60 of a second, in milliseconds.
-}
tickMs : Float
tickMs =
    1000 / 60


maxFrameDeltaMs : Float
maxFrameDeltaMs =
    250


{-| The most ticks one frame runs at normal speed.
-}
maxTicksPerFrame : Int
maxTicksPerFrame =
    5


{-| The most ticks one frame runs at this speed.
-}
ticksPerFrameCap : Speed -> Int
ticksPerFrameCap clockSpeed =
    factor clockSpeed * maxTicksPerFrame


factor : Speed -> Int
factor clockSpeed =
    case clockSpeed of
        Normal ->
            1

        Double ->
            2


{-| Running, at normal speed.
-}
start : Clock
start =
    Clock Normal (Running 0)


{-| A clock for a new game on the same level: running, with no pause carried
over, at the speed the player chose.
-}
restart : Clock -> Clock
restart (Clock clockSpeed _) =
    Clock clockSpeed (Running 0)


{-| Pause the clock. Pausing an already paused clock keeps the first reason.
-}
pause : PauseReason -> Clock -> Clock
pause reason (Clock clockSpeed run) =
    case run of
        Paused _ ->
            Clock clockSpeed run

        Running _ ->
            Clock clockSpeed (Paused reason)


resume : Clock -> Clock
resume (Clock clockSpeed run) =
    case run of
        Paused _ ->
            Clock clockSpeed (Running 0)

        Running _ ->
            Clock clockSpeed run


isPaused : Clock -> Bool
isPaused clock =
    pausedBecause clock /= Nothing


pausedBecause : Clock -> Maybe PauseReason
pausedBecause (Clock _ run) =
    case run of
        Paused reason ->
            Just reason

        Running _ ->
            Nothing


speed : Clock -> Speed
speed (Clock clockSpeed _) =
    clockSpeed


{-| Change speed. A paused clock stays paused.
-}
setSpeed : Speed -> Clock -> Clock
setSpeed clockSpeed (Clock _ run) =
    Clock clockSpeed run


{-| Feed one frame's delta (milliseconds) to the clock. Returns how many ticks
to run now, and the updated clock.
-}
advance : Float -> Clock -> ( Int, Clock )
advance deltaMs (Clock clockSpeed run) =
    case run of
        Paused _ ->
            ( 0, Clock clockSpeed run )

        Running carried ->
            let
                result : { ticks : Int, accumulator : Float }
                result =
                    accumulate clockSpeed carried deltaMs
            in
            ( result.ticks, Clock clockSpeed (Running result.accumulator) )


{-| The pure accumulator step: a speed, carried-over time and a frame delta
in, ticks to run and new carried-over time out. The frame's delta is clamped
first, then scaled by the speed.

Guarantees, for any inputs (including NaN and infinities):
`0 <= ticks <= ticksPerFrameCap speed` and `0 <= accumulator < tickMs`.

-}
accumulate : Speed -> Float -> Float -> { ticks : Int, accumulator : Float }
accumulate clockSpeed carried deltaMs =
    let
        total : Float
        total =
            sanitize tickMs carried + toFloat (factor clockSpeed) * sanitize maxFrameDeltaMs deltaMs

        wholeTicks : Int
        wholeTicks =
            floor (total / tickMs)

        leftover : Float
        leftover =
            total - toFloat wholeTicks * tickMs
    in
    { ticks = min (ticksPerFrameCap clockSpeed) wholeTicks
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


{-| How long this many ticks last at 1× speed, in whole seconds, rounded up
(so a countdown shows 0 only once it is over).
-}
toSeconds : Ticks -> Int
toSeconds ticks =
    let
        -- Whole numbers only: in floating point 900 ticks come to a hair
        -- over 15 s, which would round up to 16.
        perSecond : Int
        perSecond =
            round (1000 / tickMs)
    in
    (Ticks.toInt ticks + perSecond - 1) // perSecond

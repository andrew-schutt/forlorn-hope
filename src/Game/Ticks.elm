module Game.Ticks exposing (Ticks, countDown, fromInt, isZero, toInt, zero)

{-| A count of simulation ticks (`Game.Clock.tickMs` each): a cooldown, a
reload, how long something lasts. It is its own type so a count of ticks
can't be mixed up with HP, damage or budget, and it is never negative: a
negative number becomes zero, and counting down stops there.
-}


type Ticks
    = Ticks Int


zero : Ticks
zero =
    Ticks 0


{-| That many ticks; a negative number counts as zero.
-}
fromInt : Int -> Ticks
fromInt n =
    Ticks (max 0 n)


toInt : Ticks -> Int
toInt (Ticks n) =
    n


{-| One tick less, but never below zero.
-}
countDown : Ticks -> Ticks
countDown (Ticks n) =
    Ticks (max 0 (n - 1))


isZero : Ticks -> Bool
isZero (Ticks n) =
    n == 0

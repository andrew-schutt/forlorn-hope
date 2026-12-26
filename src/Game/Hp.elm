module Game.Hp exposing (Hp, damage, fraction, full, heal, isEmpty, isFull, left, most, upTo)

{-| Hit points that can't leave their range: from 0 up to a maximum of at
least 1. Damage stops at 0 and healing stops at the maximum, so no rule
can push HP out of range; a unit's, tower's, gate's or the keep's HP is
always one of these.
-}


{-| HP left, and the most there can be.
-}
type Hp
    = Hp { left : Int, most : Int }


{-| Full HP: the maximum given (at least 1).
-}
full : Int -> Hp
full maximum =
    let
        most_ : Int
        most_ =
            max 1 maximum
    in
    Hp { left = most_, most = most_ }


{-| `upTo maximum amount`: `amount` HP, kept between 0 and the maximum (at
least 1). For setting up a battle part-way through.
-}
upTo : Int -> Int -> Hp
upTo maximum amount =
    let
        most_ : Int
        most_ =
            max 1 maximum
    in
    Hp { left = clamp 0 most_ amount, most = most_ }


{-| Take HP away, stopping at 0. Negative damage does nothing.
-}
damage : Int -> Hp -> Hp
damage amount (Hp hp) =
    Hp { hp | left = max 0 (hp.left - max 0 amount) }


{-| Give HP back, stopping at the maximum. Negative healing does nothing.
-}
heal : Int -> Hp -> Hp
heal amount (Hp hp) =
    Hp { hp | left = min hp.most (hp.left + max 0 amount) }


left : Hp -> Int
left (Hp hp) =
    hp.left


most : Hp -> Int
most (Hp hp) =
    hp.most


isEmpty : Hp -> Bool
isEmpty (Hp hp) =
    hp.left == 0


isFull : Hp -> Bool
isFull (Hp hp) =
    hp.left == hp.most


{-| The share of the maximum left, from 0 to 1.
-}
fraction : Hp -> Float
fraction (Hp hp) =
    toFloat hp.left / toFloat hp.most

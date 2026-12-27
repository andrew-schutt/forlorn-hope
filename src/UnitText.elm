module UnitText exposing (summary, trainedIn)

{-| A unit's numbers in words, the same in the HUD and the armory.
-}

import Game.Unit as Unit
import Speed


{-| What a unit does, then its numbers.
-}
summary : Unit.Stats -> String
summary stats =
    Unit.describe stats
        ++ " "
        ++ String.fromInt stats.maxHp
        ++ " HP, speed "
        ++ String.fromFloat (toFloat (round (Speed.inMetersPerSecond stats.speed * 100)) / 100)
        ++ ", hits the keep for "
        ++ String.fromInt stats.keepDamage
        ++ "."


{-| The names of a unit's upgrades, as a sentence after its summary, or nothing
if it has none. Not every upgrade changes a number the summary shows.
-}
trainedIn : List String -> String
trainedIn names =
    if List.isEmpty names then
        ""

    else
        " Trained: " ++ String.join ", " names ++ "."

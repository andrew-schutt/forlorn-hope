module Aim exposing (Aim(..), inForce)

{-| Whether the player has picked a command and the next click on the board
says where to use it. The clicks (`Main`) and the panel (`Hud`) both go by
`inForce`.
-}

import Game exposing (Game)
import Game.Command exposing (Command)


type Aim
    = NotAiming
    | Aiming Command


{-| The aim that counts right now: a command picked but not usable (no
assault, no units on the field, too dear, or cooling down) counts as not
aiming, so the board goes back to sending units.
-}
inForce : Game -> Aim -> Aim
inForce game aim =
    case aim of
        Aiming command ->
            if Game.canCommand command game then
                aim

            else
                NotAiming

        NotAiming ->
            NotAiming

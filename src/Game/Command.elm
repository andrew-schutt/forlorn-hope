module Game.Command exposing (Command(..), Effect(..), Stats, after, all, stats)

{-| The commander's abilities: what the player can do on the field during
an assault, besides sending units. Each is paid from the budget and then
waits out a cooldown. A level offers some of them (`Game.Level.commands`).
-}

import Game.Ticks as Ticks exposing (Ticks)
import Length exposing (Length)


type Command
    = Rally


{-| Every command in the game, in order: from rally, each command's
`after`, until there is none. Levels choose which of them to offer
(`Game.Level.commands`).

@test-helper: tests fuzz over every command.

-}
all : List Command
all =
    allFrom Rally


allFrom : Command -> List Command
allFrom command =
    case after command of
        Just next ->
            command :: allFrom next

        Nothing ->
            [ command ]


{-| The command after this one in `all`, or nothing for the last. It names
every command, so a new one is a compile error here until it has a place
in the list.

@test-helper: only `all` and its test use it.

-}
after : Command -> Maybe Command
after command =
    case command of
        Rally ->
            Nothing


{-| `description` is one line for the HUD. Using a command costs `cost`
from the budget, and it can't be used again for `cooldownTicks`.
-}
type alias Stats =
    { name : String
    , description : String
    , cost : Int
    , cooldownTicks : Ticks
    , effect : Effect
    }


{-| What a command does where the player aims it.

  - `Hasten`: every unit within `radius` walks `fasterPercent` faster for
    `durationTicks` (`Game.command`).

-}
type Effect
    = Hasten { radius : Length, fasterPercent : Int, durationTicks : Ticks }


stats : Command -> Stats
stats command =
    case command of
        Rally ->
            { name = "Rally"
            , description = "Units within 2.5 m of where you click walk 50% faster for 4 s."
            , cost = 15
            , cooldownTicks = Ticks.fromInt 300
            , effect = Hasten { radius = Length.meters 2.5, fasterPercent = 50, durationTicks = Ticks.fromInt 240 }
            }

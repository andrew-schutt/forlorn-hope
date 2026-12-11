module Game.Tower exposing (Stats, Targeting(..), TowerKind(..), all, stats)

{-| The kinds of defending tower a level can place, and their numbers.
-}

import Length exposing (Length)


type TowerKind
    = Archer


{-| @test-helper: only tests use this so far.
-}
all : List TowerKind
all =
    [ Archer ]


{-| `cooldownTicks` is the wait between shots, in simulation ticks (60 per
second). Damage per hit is a random whole number from `damageMin` to
`damageMax`, both included.
-}
type alias Stats =
    { name : String
    , range : Length
    , cooldownTicks : Int
    , damageMin : Int
    , damageMax : Int
    , maxHp : Int
    , targeting : Targeting
    }


{-| Which unit in range a tower shoots (`Game.chooseTarget`).

  - `Nearest`: the nearest unit, ties to the lowest id. A unit whose kind
    taunts (the shieldbearer) overrides it.

-}
type Targeting
    = Nearest


stats : TowerKind -> Stats
stats kind =
    case kind of
        Archer ->
            { name = "Archer tower", range = Length.meters 2.5, cooldownTicks = 40, damageMin = 8, damageMax = 12, maxHp = 100, targeting = Nearest }

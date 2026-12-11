module Game.Tower exposing (Damage(..), Stats, Targeting(..), TowerKind(..), all, stats)

{-| The kinds of defending tower a level can place, and their numbers.
-}

import Length exposing (Length)


type TowerKind
    = Archer
    | Ballista


{-| @test-helper: only tests use this so far.
-}
all : List TowerKind
all =
    [ Archer, Ballista ]


{-| `cooldownTicks` is the wait between shots, in simulation ticks (60 per
second). `damage` is what one hit does (see `Damage`).
-}
type alias Stats =
    { name : String
    , range : Length
    , cooldownTicks : Int
    , damage : Damage
    , maxHp : Int
    , targeting : Targeting
    }


{-| What one hit does to the unit it strikes.

  - `Roll`: a random whole number from `min` to `max`, both included.
  - `ShareOfMaxHp`: that percentage of the struck unit's kind's maximum
    HP, rounded up, whatever HP it has left. At 50%, any unit falls to two
    hits, and the costliest units lose the most to each.

-}
type Damage
    = Roll { min : Int, max : Int }
    | ShareOfMaxHp { percent : Int }


{-| Which unit in range a tower shoots (`Game.chooseTarget`).

  - `Nearest`: the nearest unit, ties to the lowest id.
  - `MostHp`: the unit with the most HP left, ties to the nearer unit,
    then the lowest id.

Both shoot one unit at a time, so a unit in range whose kind taunts (the
shieldbearer) must be shot first: the rule then picks among taunting units
only.

-}
type Targeting
    = Nearest
    | MostHp


stats : TowerKind -> Stats
stats kind =
    case kind of
        Archer ->
            { name = "Archer tower", range = Length.meters 2.5, cooldownTicks = 40, damage = Roll { min = 8, max = 12 }, maxHp = 100, targeting = Nearest }

        Ballista ->
            { name = "Ballista", range = Length.meters 3.5, cooldownTicks = 120, damage = ShareOfMaxHp { percent = 50 }, maxHp = 100, targeting = MostHp }

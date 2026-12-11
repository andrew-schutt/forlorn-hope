module Game.Tower exposing (Damage(..), Stats, Targeting(..), TowerKind(..), all, stats)

{-| The kinds of defending tower a level can place, and their numbers.
-}

import Length exposing (Length)


type TowerKind
    = Archer
    | Ballista
    | Cauldron
    | Lookout


{-| @test-helper: only tests use this so far.
-}
all : List TowerKind
all =
    [ Archer, Ballista, Cauldron, Lookout ]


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

  - `Everyone`: every living unit in range at once, each for the tower's
    damage. The taunt changes nothing.

  - `Spotter`: nobody. Instead, every other tower within this one's range
    fires `fasterPercent` faster while this one stands: it waits
    100 / (100 + `fasterPercent`) of its usual cooldown, rounded up.
    Spotters don't stack; the biggest speed-up in reach applies.

`Nearest` and `MostHp` shoot one unit at a time, so a unit in range whose
kind taunts (the shieldbearer) must be shot first: the rule then picks
among taunting units only.

-}
type Targeting
    = Nearest
    | MostHp
    | Everyone
    | Spotter { fasterPercent : Int }


stats : TowerKind -> Stats
stats kind =
    case kind of
        Archer ->
            { name = "Archer tower", range = Length.meters 2.5, cooldownTicks = 40, damage = Roll { min = 8, max = 12 }, maxHp = 100, targeting = Nearest }

        Ballista ->
            { name = "Ballista", range = Length.meters 3.5, cooldownTicks = 120, damage = ShareOfMaxHp { percent = 50 }, maxHp = 100, targeting = MostHp }

        Cauldron ->
            { name = "Oil cauldron", range = Length.meters 1.5, cooldownTicks = 150, damage = Roll { min = 15, max = 15 }, maxHp = 100, targeting = Everyone }

        Lookout ->
            -- It never fires, so its cooldown and damage are never used.
            { name = "Lookout tower", range = Length.meters 2, cooldownTicks = 60, damage = Roll { min = 0, max = 0 }, maxHp = 100, targeting = Spotter { fasterPercent = 25 } }

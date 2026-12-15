module Game.Tower exposing (Damage(..), Role(..), Shooting, Stats, Targeting(..), TowerKind(..), all, shooting, stats)

{-| The kinds of defending tower a level can place, and their numbers.
-}

import Game.Ticks as Ticks exposing (Ticks)
import Length exposing (Length)


type TowerKind
    = Archer
    | Ballista
    | Cauldron
    | Lookout


{-| Every kind, in the order the HUD lists them.
-}
all : List TowerKind
all =
    [ Archer, Ballista, Cauldron, Lookout ]


{-| Every tower has a `range` and HP; what it does is its `role`. For a
shooter, `range` is how far it shoots; for a spotter, how far its
speed-up reaches. `description` is one line for the HUD saying what it
does.
-}
type alias Stats =
    { name : String
    , description : String
    , range : Length
    , maxHp : Int
    , role : Role
    }


{-| What a tower does.

  - `Shoots`: it fires at units in range (see `Shooting`).
  - `Spots`: it never fires. Instead, every other tower within its range
    fires `fasterPercent` faster while it stands: the other tower waits
    100 / (100 + `fasterPercent`) of its usual cooldown, rounded up.
    Spotters don't stack; the biggest speed-up in reach applies
    (`Game.cooldownAfterShot`).

-}
type Role
    = Shoots Shooting
    | Spots { fasterPercent : Int }


{-| A shooter's numbers. `cooldownTicks` is the wait between shots, in
simulation ticks (60 per second). `damage` is what one hit does to each
unit hit, and `targeting` which units are hit.
-}
type alias Shooting =
    { cooldownTicks : Ticks
    , damage : Damage
    , targeting : Targeting
    }


{-| What one hit does to the unit it strikes.

  - `Roll`: a random whole number from `min` to `max`, both included,
    drawn from the game's seed.
  - `Fixed`: always that amount; the seed isn't used.
  - `ShareOfMaxHp`: that percentage of the struck unit's kind's maximum
    HP, rounded up, whatever HP it has left. At 50%, any unit falls to two
    hits, and the costliest units lose the most to each. The seed isn't
    used.

-}
type Damage
    = Roll { min : Int, max : Int }
    | Fixed Int
    | ShareOfMaxHp { percent : Int }


{-| Which units in range a shooter hits (`Game.chooseTargets`).

  - `Nearest`: the nearest unit, ties to the lowest id.

  - `MostHp`: the unit with the most HP left, ties to the nearer unit,
    then the lowest id.

  - `Everyone`: every living unit in range at once, each for the tower's
    damage. The taunt changes nothing.

`Nearest` and `MostHp` shoot one unit at a time, so a unit in range whose
kind taunts (the shieldbearer) must be shot first: the rule then picks
among taunting units only.

-}
type Targeting
    = Nearest
    | MostHp
    | Everyone


stats : TowerKind -> Stats
stats kind =
    case kind of
        Archer ->
            { name = "Archer tower", description = "Shoots the nearest unit in range, quickly, for light damage.", range = Length.meters 2.5, maxHp = 100, role = Shoots { cooldownTicks = Ticks.fromInt 40, damage = Roll { min = 8, max = 12 }, targeting = Nearest } }

        Ballista ->
            { name = "Ballista", description = "Long reach, slow to reload. Shoots the unit with the most HP; each hit takes half its max HP.", range = Length.meters 3.5, maxHp = 100, role = Shoots { cooldownTicks = Ticks.fromInt 120, damage = ShareOfMaxHp { percent = 50 }, targeting = MostHp } }

        Cauldron ->
            { name = "Oil cauldron", description = "Short reach. Pours boiling oil on every unit near it at once.", range = Length.meters 1.5, maxHp = 100, role = Shoots { cooldownTicks = Ticks.fromInt 150, damage = Fixed 15, targeting = Everyone } }

        Lookout ->
            { name = "Lookout tower", description = "Never shoots. Other towers within 2 m fire 25% faster while it stands.", range = Length.meters 2, maxHp = 100, role = Spots { fasterPercent = 25 } }


{-| A kind's shooting numbers, or nothing if it doesn't shoot.
-}
shooting : TowerKind -> Maybe Shooting
shooting kind =
    case (stats kind).role of
        Shoots numbers ->
            Just numbers

        Spots _ ->
            Nothing

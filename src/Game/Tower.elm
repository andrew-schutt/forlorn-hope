module Game.Tower exposing (Damage(..), Rank(..), Role(..), Shooting, Stats, Targeting(..), TowerKind(..), after, all, blindSpot, fasterPercent, maxHp, rankName, ranks, shooting, stats)

{-| The kinds of defending tower a level can place, and their numbers.
-}

import Game.Ticks as Ticks exposing (Ticks)
import Length exposing (Length)


type TowerKind
    = Archer
    | Ballista
    | Cauldron
    | Lookout
    | Cannon
    | Mortar
    | Spire
    | Sniper


{-| Every kind, in the order the HUD lists them: from the archer tower,
each kind's `after`, until there is none.
-}
all : List TowerKind
all =
    allFrom Archer


allFrom : TowerKind -> List TowerKind
allFrom kind =
    case after kind of
        Just next ->
            kind :: allFrom next

        Nothing ->
            [ kind ]


{-| The kind after this one in `all`, or nothing for the last. It names
every kind, so a new kind is a compile error here until it has a place in
the list.

@test-helper: only `all` and its test use it.

-}
after : TowerKind -> Maybe TowerKind
after kind =
    case kind of
        Archer ->
            Just Ballista

        Ballista ->
            Just Cauldron

        Cauldron ->
            Just Lookout

        Lookout ->
            Just Cannon

        Cannon ->
            Just Mortar

        Mortar ->
            Just Spire

        Spire ->
            Just Sniper

        Sniper ->
            Nothing


{-| Every tower has a `range` and HP; what it does is its `role`. For a
shooter, `range` is how far it shoots; for a spotter, how far its
speed-up reaches. `description` is one line for the HUD saying what it
does. `maxHp` is a rank I tower's; read a tower's own from `maxHp`.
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
    100 / (100 + `fasterPercent`) of its usual cooldown, rounded up (the
    other tower's rank adds to the percentage).
    Spotters don't stack; the biggest speed-up in reach applies
    (`Battle.cooldownAfterShot`).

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
  - `ShareOfMaxHp`: that percentage of the struck unit's own maximum
    HP, rounded up, whatever HP it has left. At 50%, any unit falls to two
    hits, and the costliest units lose the most to each. The seed isn't
    used.

-}
type Damage
    = Roll { min : Int, max : Int }
    | Fixed Int
    | ShareOfMaxHp { percent : Int }


{-| Which units in range a shooter hits (`Battle.aimAt`).

  - `Nearest`: the nearest unit, ties to the lowest id.

  - `MostHp`: the unit with the most HP left, ties to the nearer unit,
    then the lowest id.

  - `Everyone`: every living unit in range at once, each for the tower's
    damage. The taunt changes nothing.

  - `SpecialistsFirst`: the nearest unit with a craft (`Unit.isSpecialist`:
    a sapper, catapult or priest); with none in range, the nearest unit.

  - `ThroughNearest`: a ball flying at the nearest unit and on to the end
    of the tower's range. It hits every unit within `halfWidth` of its line,
    so a column walking straight at the tower is all in its way, and one
    crossing in front of it hardly is.

  - `Lob`: a shell at where the nearest unit stands, which lands
    `flightTicks` later and hits every unit within `radius` of that point
    then. It can't be aimed at a unit nearer than `blindSpot`.

  - `JumpingFromNearest`: the nearest unit, then up to `jumps` more, each
    the nearest to the last that hasn't been hit, if it is within `reach`
    of it, inside the tower's range or not. `reach` is a little less than
    the distance along the road between units marching in line, so it is
    crowds that suffer; at a bend, where a column is closer together than
    that in a straight line, a spark can pass on once or twice.

All but `Everyone` aim at one unit, so a unit in range whose kind taunts
(the shieldbearer) must be aimed at first: the rule then picks among
taunting units only.

-}
type Targeting
    = Nearest
    | MostHp
    | Everyone
    | SpecialistsFirst
    | ThroughNearest { halfWidth : Length }
    | Lob { radius : Length, flightTicks : Ticks, blindSpot : Length }
    | JumpingFromNearest { jumps : Int, reach : Length }


stats : TowerKind -> Stats
stats kind =
    case kind of
        Archer ->
            archer

        Ballista ->
            ballista

        Cauldron ->
            cauldron

        Lookout ->
            lookout

        Cannon ->
            cannon

        Mortar ->
            mortar

        Spire ->
            spire

        Sniper ->
            sniper



-- Each kind's numbers are a constant, so asking for them in every tick, for every
-- tower and unit, builds nothing.


archer : Stats
archer =
    { name = "Archer tower"
    , description = "Quick, light shots at the nearest unit."
    , range = Length.meters 2.5
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 40, damage = Roll { min = 8, max = 12 }, targeting = Nearest }
    }


ballista : Stats
ballista =
    { name = "Ballista"
    , description = "Long reach, slow to reload. Shoots the unit with the most HP; each hit takes half its max HP."
    , range = Length.meters 3.5
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 120, damage = ShareOfMaxHp { percent = 50 }, targeting = MostHp }
    }


cauldron : Stats
cauldron =
    { name = "Oil cauldron"
    , description = "Scalds every unit close to it at once."
    , range = Length.meters 1.5
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 150, damage = Fixed 15, targeting = Everyone }
    }


lookout : Stats
lookout =
    { name = "Lookout tower"
    , description = "Never shoots. Other towers within 2 m fire 25% faster while it stands."
    , range = Length.meters 2
    , maxHp = 100
    , role = Spots { fasterPercent = 25 }
    }


cannon : Stats
cannon =
    { name = "Cannon"
    , description = "Its ball goes through everyone in a line. Deadly looking down a straight road."
    , range = Length.meters 4
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 120, damage = Fixed 20, targeting = ThroughNearest { halfWidth = Length.meters 0.35 } }
    }


mortar : Stats
mortar =
    { name = "Mortar"
    , description = "Slow shells burst on whoever stands still or bunches up. Can't hit within 1.5 m."
    , range = Length.meters 5
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 150, damage = Fixed 20, targeting = Lob { radius = Length.meters 0.9, flightTicks = Ticks.fromInt 45, blindSpot = Length.meters 1.5 } }
    }


spire : Stats
spire =
    { name = "Storm spire"
    , description = "Lightning that jumps between units close together, five at most."
    , range = Length.meters 2.5
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 75, damage = Fixed 16, targeting = JumpingFromNearest { jumps = 4, reach = Length.meters 0.7 } }
    }


sniper : Stats
sniper =
    { name = "Sniper"
    , description = "Very long reach. Shoots sappers, catapults and priests first, unless a shieldbearer is in range."
    , range = Length.meters 6
    , maxHp = 100
    , role = Shoots { cooldownTicks = Ticks.fromInt 180, damage = Fixed 60, targeting = SpecialistsFirst }
    }


{-| How far the defenders have built a tower up. A rank is the same tower,
harder to bring down and quicker to fire (`maxHp`, `fasterPercent`); it hits
no harder and no further. Ranks rise over the campaign, as the player's army
is trained.
-}
type Rank
    = RankOne
    | RankTwo
    | RankThree


{-| Every rank, lowest first: from rank I, each one's `rankAfter`.
-}
ranks : List Rank
ranks =
    ranksFrom RankOne


ranksFrom : Rank -> List Rank
ranksFrom rank =
    case rankAfter rank of
        Just next ->
            rank :: ranksFrom next

        Nothing ->
            [ rank ]


{-| The next rank up, or nothing for the highest. It names every rank, so a
new one is a compile error here until it has a place.
-}
rankAfter : Rank -> Maybe Rank
rankAfter rank =
    case rank of
        RankOne ->
            Just RankTwo

        RankTwo ->
            Just RankThree

        RankThree ->
            Nothing


{-| How many ranks above the first.
-}
stepsUp : Rank -> Int
stepsUp rank =
    case rank of
        RankOne ->
            0

        RankTwo ->
            1

        RankThree ->
            2


{-| As the HUD writes it: "II" for the second.
-}
rankName : Rank -> String
rankName rank =
    String.repeat (1 + stepsUp rank) "I"


{-| A tower's full HP: its kind's, and 40 more for each rank above the first.
-}
maxHp : Rank -> TowerKind -> Int
maxHp rank kind =
    (stats kind).maxHp + 40 * stepsUp rank


{-| How much faster a tower fires than one of rank I, in percent. A
lookout's speed-up is added to it (`Battle.cooldownAfterShot`).
-}
fasterPercent : Rank -> Int
fasterPercent rank =
    20 * stepsUp rank


{-| A kind's shooting numbers, or nothing if it doesn't shoot.
-}
shooting : TowerKind -> Maybe Shooting
shooting kind =
    case (stats kind).role of
        Shoots numbers ->
            Just numbers

        Spots _ ->
            Nothing


{-| How near a unit can stand and be safe from this kind's shots, for the
one kind that has a blind spot.
-}
blindSpot : TowerKind -> Maybe Length
blindSpot kind =
    case shooting kind |> Maybe.map .targeting of
        Just (Lob lob) ->
            Just lob.blindSpot

        Just Nearest ->
            Nothing

        Just MostHp ->
            Nothing

        Just Everyone ->
            Nothing

        Just SpecialistsFirst ->
            Nothing

        Just (ThroughNearest _) ->
            Nothing

        Just (JumpingFromNearest _) ->
            Nothing

        Nothing ->
            Nothing

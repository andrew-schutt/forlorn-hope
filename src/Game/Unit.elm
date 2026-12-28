module Game.Unit exposing (Ability(..), Healing, Ranged, Stats, UnitKind(..), after, all, describe, healing, isSpecialist, mapHeal, mapSap, mapShell, ranged, saps, stats, taunts, towerDamage)

{-| The kinds of attacking unit the player can deploy, and their numbers.
-}

import Game.Ticks as Ticks exposing (Ticks)
import Length exposing (Length)
import Speed exposing (Speed)


type UnitKind
    = Footman
    | Ram
    | Scout
    | Shieldbearer
    | Sapper
    | Catapult
    | Priest


{-| Every kind of unit in the game, in order: from the footman, each
kind's `after`, until there is none. Levels choose which of them to offer
(`Game.Level.units`). `Game.Level` also walks it to check a level's unit
limits, and tests fuzz over it.
-}
all : List UnitKind
all =
    allFrom Footman


allFrom : UnitKind -> List UnitKind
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
after : UnitKind -> Maybe UnitKind
after kind =
    case kind of
        Footman ->
            Just Ram

        Ram ->
            Just Scout

        Scout ->
            Just Shieldbearer

        Shieldbearer ->
            Just Sapper

        Sapper ->
            Just Catapult

        Catapult ->
            Just Priest

        Priest ->
            Nothing


{-| `description` is one line for the HUD saying what the unit is for.
`gateDamage` is dealt per hit, one hit every `attackCooldownTicks`,
standing at a gate. Anything a kind does beyond walking and hitting gates
is its `ability`.
-}
type alias Stats =
    { name : String
    , description : String
    , cost : Int
    , maxHp : Int
    , speed : Speed
    , keepDamage : Int
    , gateDamage : Int
    , attackCooldownTicks : Ticks
    , ability : Ability
    }


{-| A unit kind's special ability; at most one per kind.

  - `Taunt`: towers that shoot one unit at a time must shoot this unit
    when it is in range (`Battle.aimAt`).
  - `Sap`: stops beside the first standing tower next to its lane and hits
    it for `towerDamage` every `attackCooldownTicks` until it falls.
  - `Shell`: a ranged attack on towers and gates, fired while walking or
    stopped.
  - `Heal`: heals every other living unit within reach, walking or
    stopped, whenever one of them is hurt (`Battle.healUnits`).

-}
type Ability
    = NoAbility
    | Taunt
    | Sap { towerDamage : Int }
    | Shell Ranged
    | Heal Healing


{-| A ranged attack: `damage` to the nearest standing tower or gate within
`range`, then `cooldownTicks` to reload.
-}
type alias Ranged =
    { range : Length
    , damage : Int
    , cooldownTicks : Ticks
    }


{-| A heal: `amount` HP to every other living unit within `range`, never
above its own max HP, then `cooldownTicks` until the next.
-}
type alias Healing =
    { range : Length
    , amount : Int
    , cooldownTicks : Ticks
    }


{-| Whether towers must shoot a unit with these stats first.
-}
taunts : Stats -> Bool
taunts given =
    case given.ability of
        Taunt ->
            True

        NoAbility ->
            False

        Sap _ ->
            False

        Shell _ ->
            False

        Heal _ ->
            False


{-| Whether a unit with these stats has a craft a sniper looks for: it saps,
shells or heals.
-}
isSpecialist : Stats -> Bool
isSpecialist given =
    case given.ability of
        Sap _ ->
            True

        Shell _ ->
            True

        Heal _ ->
            True

        Taunt ->
            False

        NoAbility ->
            False


{-| Whether a unit with these stats stops to sap towers.
-}
saps : Stats -> Bool
saps given =
    case given.ability of
        Sap _ ->
            True

        NoAbility ->
            False

        Taunt ->
            False

        Shell _ ->
            False

        Heal _ ->
            False


{-| Damage per hit to a tower a unit with these stats is sapping; 0 if it
doesn't sap.
-}
towerDamage : Stats -> Int
towerDamage given =
    case given.ability of
        Sap sap ->
            sap.towerDamage

        NoAbility ->
            0

        Taunt ->
            0

        Shell _ ->
            0

        Heal _ ->
            0


{-| The ranged attack in these stats, if there is one. The battle reads a
unit's own `Battle.AbilityState`; this is for showing the numbers.
-}
ranged : Stats -> Maybe Ranged
ranged given =
    case given.ability of
        Shell attack ->
            Just attack

        NoAbility ->
            Nothing

        Taunt ->
            Nothing

        Sap _ ->
            Nothing

        Heal _ ->
            Nothing


{-| The heal in these stats, if there is one, as `ranged`.
-}
healing : Stats -> Maybe Healing
healing given =
    case given.ability of
        Heal heal ->
            Just heal

        NoAbility ->
            Nothing

        Taunt ->
            Nothing

        Sap _ ->
            Nothing

        Shell _ ->
            Nothing


{-| One line for the HUD on what a unit with these stats does. A healer's
reach and strength are part of it, so it stays true when upgrades change
them (`Game.Armory`).
-}
describe : Stats -> String
describe given =
    case given.ability of
        Heal heal ->
            "Heals the units just ahead and behind (within "
                ++ String.fromFloat (Length.inMeters heal.range)
                ++ " m) by "
                ++ String.fromInt (heal.amount * 60 // max 1 (Ticks.toInt heal.cooldownTicks))
                ++ " HP a second."

        NoAbility ->
            given.description

        Taunt ->
            given.description

        Sap _ ->
            given.description

        Shell _ ->
            given.description


{-| Change a sapper's numbers. An ability that isn't sapping stays as it is.
-}
mapSap : ({ towerDamage : Int } -> { towerDamage : Int }) -> Ability -> Ability
mapSap change ability =
    case ability of
        Sap sap ->
            Sap (change sap)

        NoAbility ->
            ability

        Taunt ->
            ability

        Shell _ ->
            ability

        Heal _ ->
            ability


{-| Change a ranged attack's numbers. An ability that isn't one stays as it
is.
-}
mapShell : (Ranged -> Ranged) -> Ability -> Ability
mapShell change ability =
    case ability of
        Shell shell ->
            Shell (change shell)

        NoAbility ->
            ability

        Taunt ->
            ability

        Sap _ ->
            ability

        Heal _ ->
            ability


{-| Change a heal's numbers. An ability that isn't one stays as it is.
-}
mapHeal : (Healing -> Healing) -> Ability -> Ability
mapHeal change ability =
    case ability of
        Heal heal ->
            Heal (change heal)

        NoAbility ->
            ability

        Taunt ->
            ability

        Sap _ ->
            ability

        Shell _ ->
            ability


{-| A kind's numbers with no upgrades. In play, a unit's numbers come from
`Game.Armory.stats`, which counts the army's upgrades.
-}
stats : UnitKind -> Stats
stats kind =
    case kind of
        Footman ->
            { name = "Footman"
            , description = "Quick and cheap: the backbone of any assault."
            , cost = 10
            , maxHp = 30
            , speed = Speed.metersPerSecond 1.6
            , keepDamage = 10
            , gateDamage = 2
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = NoAbility
            }

        Ram ->
            { name = "Ram"
            , description = "Slow and tough. Breaks gates faster than anything else."
            , cost = 30
            , maxHp = 120
            , speed = Speed.metersPerSecond 0.8
            , keepDamage = 10
            , gateDamage = 30
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = NoAbility
            }

        Scout ->
            { name = "Scout"
            , description = "Fast and fragile. Sent after footmen, scouts catch up and draw the towers' fire."
            , cost = 5
            , maxHp = 15
            , speed = Speed.metersPerSecond 2.4
            , keepDamage = 3
            , gateDamage = 1
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = NoAbility
            }

        Shieldbearer ->
            { name = "Shieldbearer"
            , description = "Towers in range must shoot a shieldbearer before anything else."
            , cost = 20
            , maxHp = 70
            , speed = Speed.metersPerSecond 1.2
            , keepDamage = 10
            , gateDamage = 3
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = Taunt
            }

        Sapper ->
            { name = "Sapper"
            , description = "Stops at each tower beside its road, tears it down, then walks on."
            , cost = 25
            , maxHp = 60
            , speed = Speed.metersPerSecond 1.4
            , keepDamage = 5
            , gateDamage = 1
            , attackCooldownTicks = Ticks.fromInt 30
            , ability = Sap { towerDamage = 25 }
            }

        Catapult ->
            { name = "Catapult"
            , description = "Slow. Shells towers and gates from afar as it walks on."
            , cost = 45
            , maxHp = 80
            , speed = Speed.metersPerSecond 0.6
            , keepDamage = 20
            , gateDamage = 5
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = Shell { range = Length.meters 3.5, damage = 25, cooldownTicks = Ticks.fromInt 90 }
            }

        Priest ->
            { name = "War priest"
            , description = "Heals the units just ahead and behind."
            , cost = 30
            , maxHp = 50
            , speed = Speed.metersPerSecond 1.2
            , keepDamage = 5
            , gateDamage = 1
            , attackCooldownTicks = Ticks.fromInt 60
            , ability = Heal { range = Length.meters 1, amount = 6, cooldownTicks = Ticks.fromInt 60 }
            }

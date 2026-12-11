module Game.Unit exposing (Ability(..), Ranged, Stats, UnitKind(..), all, ranged, saps, stats, taunts, towerDamage)

{-| The kinds of attacking unit the player can deploy, and their numbers.
-}

import Length exposing (Length)
import Speed exposing (Speed)


type UnitKind
    = Footman
    | Ram
    | Scout
    | Shieldbearer
    | Sapper
    | Catapult


{-| Every kind of unit in the game. Levels choose which of them to offer
(`Game.Level.units`).

@test-helper: tests fuzz over every kind.

-}
all : List UnitKind
all =
    [ Footman, Ram, Scout, Shieldbearer, Sapper, Catapult ]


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
    , attackCooldownTicks : Int
    , ability : Ability
    }


{-| A unit kind's special ability; at most one per kind.

  - `Taunt`: towers that shoot one unit at a time must shoot this unit
    when it is in range (`Game.chooseTargets`).
  - `Sap`: stops beside the first standing tower next to its lane and hits
    it for `towerDamage` every `attackCooldownTicks` until it falls.
  - `Shell`: a ranged attack on towers and gates, fired while walking or
    stopped.

-}
type Ability
    = NoAbility
    | Taunt
    | Sap { towerDamage : Int }
    | Shell Ranged


{-| A ranged attack: `damage` to the nearest standing tower or gate within
`range`, then `cooldownTicks` to reload.
-}
type alias Ranged =
    { range : Length
    , damage : Int
    , cooldownTicks : Int
    }


{-| Whether towers must shoot this kind first.
-}
taunts : UnitKind -> Bool
taunts kind =
    (stats kind).ability == Taunt


{-| Whether this kind stops to sap towers.
-}
saps : UnitKind -> Bool
saps kind =
    case (stats kind).ability of
        Sap _ ->
            True

        _ ->
            False


{-| Damage per hit to a tower this kind is sapping; 0 for kinds that don't
sap.
-}
towerDamage : UnitKind -> Int
towerDamage kind =
    case (stats kind).ability of
        Sap sap ->
            sap.towerDamage

        _ ->
            0


{-| This kind's ranged attack, if it has one.
-}
ranged : UnitKind -> Maybe Ranged
ranged kind =
    case (stats kind).ability of
        Shell attack ->
            Just attack

        _ ->
            Nothing


stats : UnitKind -> Stats
stats kind =
    case kind of
        Footman ->
            { name = "Footman", description = "Quick and cheap: the backbone of any assault.", cost = 10, maxHp = 30, speed = Speed.metersPerSecond 1.6, keepDamage = 10, gateDamage = 2, attackCooldownTicks = 60, ability = NoAbility }

        Ram ->
            { name = "Ram", description = "Slow and tough. Breaks gates and hits the keep hard.", cost = 30, maxHp = 120, speed = Speed.metersPerSecond 0.8, keepDamage = 40, gateDamage = 30, attackCooldownTicks = 60, ability = NoAbility }

        Scout ->
            { name = "Scout", description = "Fast and fragile. Sent after footmen, scouts catch up and draw the towers' fire.", cost = 5, maxHp = 15, speed = Speed.metersPerSecond 2.4, keepDamage = 3, gateDamage = 1, attackCooldownTicks = 60, ability = NoAbility }

        Shieldbearer ->
            { name = "Shieldbearer", description = "Towers in range must shoot a shieldbearer before anything else.", cost = 20, maxHp = 70, speed = Speed.metersPerSecond 1.2, keepDamage = 10, gateDamage = 3, attackCooldownTicks = 60, ability = Taunt }

        Sapper ->
            { name = "Sapper", description = "Stops at the first tower beside its road and tears it down, then walks on.", cost = 25, maxHp = 60, speed = Speed.metersPerSecond 1.4, keepDamage = 5, gateDamage = 1, attackCooldownTicks = 30, ability = Sap { towerDamage = 25 } }

        Catapult ->
            { name = "Catapult", description = "Slow and costly. Shells towers and gates from beyond an archer's reach as it walks.", cost = 45, maxHp = 80, speed = Speed.metersPerSecond 0.6, keepDamage = 20, gateDamage = 5, attackCooldownTicks = 60, ability = Shell { range = Length.meters 3.5, damage = 25, cooldownTicks = 90 } }

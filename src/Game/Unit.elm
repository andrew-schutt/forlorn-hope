module Game.Unit exposing (Stats, UnitKind(..), all, stats)

{-| The kinds of attacking unit the player can deploy, and their numbers.
-}

import Speed exposing (Speed)


type UnitKind
    = Footman
    | Ram
    | Scout
    | Shieldbearer
    | Sapper


{-| Every kind of unit in the game. Levels choose which of them to offer
(`Game.Level.units`).

@test-helper: tests fuzz over every kind.

-}
all : List UnitKind
all =
    [ Footman, Ram, Scout, Shieldbearer, Sapper ]


{-| `description` is one line for the HUD saying what the unit is for.
`gateDamage` and `towerDamage` are dealt per hit, one hit every
`attackCooldownTicks`. Only sappers damage towers.
-}
type alias Stats =
    { name : String
    , description : String
    , cost : Int
    , maxHp : Int
    , speed : Speed
    , keepDamage : Int
    , gateDamage : Int
    , towerDamage : Int
    , attackCooldownTicks : Int
    }


stats : UnitKind -> Stats
stats kind =
    case kind of
        Footman ->
            { name = "Footman", description = "Quick and cheap: the backbone of any assault.", cost = 10, maxHp = 30, speed = Speed.metersPerSecond 1.6, keepDamage = 10, gateDamage = 2, towerDamage = 0, attackCooldownTicks = 60 }

        Ram ->
            { name = "Ram", description = "Slow and tough. Breaks gates and hits the keep hard.", cost = 30, maxHp = 120, speed = Speed.metersPerSecond 0.8, keepDamage = 40, gateDamage = 30, towerDamage = 0, attackCooldownTicks = 60 }

        Scout ->
            { name = "Scout", description = "Fast and fragile. Sent after footmen, scouts catch up and draw the towers' fire.", cost = 5, maxHp = 15, speed = Speed.metersPerSecond 2.4, keepDamage = 3, gateDamage = 1, towerDamage = 0, attackCooldownTicks = 60 }

        Shieldbearer ->
            { name = "Shieldbearer", description = "Towers in range must shoot a shieldbearer before anything else.", cost = 20, maxHp = 70, speed = Speed.metersPerSecond 1.2, keepDamage = 10, gateDamage = 3, towerDamage = 0, attackCooldownTicks = 60 }

        Sapper ->
            { name = "Sapper", description = "Stops at the first tower beside its road and tears it down, then walks on.", cost = 25, maxHp = 40, speed = Speed.metersPerSecond 1.4, keepDamage = 5, gateDamage = 1, towerDamage = 20, attackCooldownTicks = 30 }

module Game.Unit exposing (Stats, UnitKind(..), all, stats)

{-| The kinds of attacking unit the player can deploy, and their numbers.
-}

import Speed exposing (Speed)


type UnitKind
    = Footman
    | Ram


{-| Every kind of unit in the game. Levels choose which of them to offer
(`Game.Level.units`).

@test-helper: tests fuzz over every kind.

-}
all : List UnitKind
all =
    [ Footman, Ram ]


type alias Stats =
    { name : String
    , cost : Int
    , maxHp : Int
    , speed : Speed
    , keepDamage : Int
    , gateDamage : Int
    , attackCooldownTicks : Int
    }


stats : UnitKind -> Stats
stats kind =
    case kind of
        Footman ->
            { name = "Footman", cost = 10, maxHp = 30, speed = Speed.metersPerSecond 1.6, keepDamage = 10, gateDamage = 2, attackCooldownTicks = 60 }

        Ram ->
            { name = "Ram", cost = 30, maxHp = 120, speed = Speed.metersPerSecond 0.8, keepDamage = 40, gateDamage = 30, attackCooldownTicks = 60 }

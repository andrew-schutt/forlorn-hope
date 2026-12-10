module Game exposing
    ( Battle
    , Game
    , Order
    , Phase(..)
    , Unit
    , canAfford
    , deploy
    , init
    , spawnSpacing
    , startAssault
    , startingBudget
    , steps
    , unitPosition
    )

{-| The siege simulation: pure, deterministic, advanced one fixed tick at a
time by `step`. Nothing here knows about rendering or the browser.
-}

import Duration exposing (Duration)
import Game.Clock as Clock
import Game.Level as Level exposing (Lane)
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Quantity


type alias Game =
    { budget : Int
    , phase : Phase
    }


{-| Where the siege stands.

  - `Planning orders`: the player is choosing units; `orders` are deployments
    paid for but not yet on the field. Nothing moves.
  - `Assault battle`: the attack is under way and the simulation runs.

-}
type Phase
    = Planning (List Order)
    | Assault Battle


{-| A unit the player has paid for, assigned to a lane, not yet on the field.
-}
type alias Order =
    { kind : UnitKind
    , lane : Lane
    }


type alias Battle =
    { units : List Unit
    , waiting : List Order
    , nextUnitId : Int
    }


type alias Unit =
    { id : Int
    , kind : UnitKind
    , lane : Lane
    , progress : Length
    , hp : Int
    }


startingBudget : Int
startingBudget =
    200


{-| How far the last unit on a lane must have walked before the next one
waiting for that lane may enter.
-}
spawnSpacing : Length
spawnSpacing =
    Length.meters 0.75


init : Game
init =
    { budget = startingBudget
    , phase = Planning []
    }


canAfford : UnitKind -> Game -> Bool
canAfford kind game =
    (Unit.stats kind).cost <= game.budget


{-| Pay for a unit and send it to a lane. Does nothing if the player can't
afford it or the lane is not part of the level.
-}
deploy : UnitKind -> Lane -> Game -> Game
deploy kind lane game =
    if canAfford kind game && List.member lane Level.level.lanes then
        let
            order : Order
            order =
                { kind = kind, lane = lane }

            paid : Game
            paid =
                { game | budget = game.budget - (Unit.stats kind).cost }
        in
        case game.phase of
            Planning orders ->
                { paid | phase = Planning (orders ++ [ order ]) }

            Assault battle ->
                { paid | phase = Assault { battle | waiting = battle.waiting ++ [ order ] } }

    else
        game


startAssault : Game -> Game
startAssault game =
    case game.phase of
        Planning orders ->
            { game | phase = Assault { units = [], waiting = orders, nextUnitId = 0 } }

        Assault _ ->
            game


{-| Advance the simulation by one fixed tick (`Game.Clock.tickMs`).
-}
step : Game -> Game
step game =
    case game.phase of
        Planning _ ->
            game

        Assault battle ->
            { game | phase = Assault (battle |> moveUnits |> spawnWaiting) }


{-| Run `step` n times.
-}
steps : Int -> Game -> Game
steps n game =
    if n <= 0 then
        game

    else
        steps (n - 1) (step game)


unitPosition : Unit -> Point2d Meters WorldCoordinates
unitPosition unit =
    Level.pointOnLane unit.lane unit.progress



-- INTERNALS


tickDuration : Duration
tickDuration =
    Duration.milliseconds Clock.tickMs


moveUnits : Battle -> Battle
moveUnits battle =
    { battle | units = List.map moveUnit battle.units }


moveUnit : Unit -> Unit
moveUnit unit =
    let
        walked : Length
        walked =
            (Unit.stats unit.kind).speed |> Quantity.for tickDuration
    in
    { unit | progress = unit.progress |> Quantity.plus walked |> Quantity.min (Level.laneLength unit.lane) }


{-| Let waiting orders onto the field, in order, at most one per lane per
tick, and only onto a lane whose last unit has walked `spawnSpacing`.
-}
spawnWaiting : Battle -> Battle
spawnWaiting battle =
    let
        ( spawned, stillWaiting, nextId ) =
            List.foldl
                (\order ( new, waiting, id ) ->
                    if isLaneClear order.lane (battle.units ++ new) then
                        ( new ++ [ newUnit id order ], waiting, id + 1 )

                    else
                        ( new, waiting ++ [ order ], id )
                )
                ( [], [], battle.nextUnitId )
                battle.waiting
    in
    { battle
        | units = battle.units ++ spawned
        , waiting = stillWaiting
        , nextUnitId = nextId
    }


isLaneClear : Lane -> List Unit -> Bool
isLaneClear lane units =
    List.all (\unit -> unit.lane /= lane || (unit.progress |> Quantity.greaterThanOrEqualTo spawnSpacing)) units


newUnit : Int -> Order -> Unit
newUnit id order =
    { id = id
    , kind = order.kind
    , lane = order.lane
    , progress = Quantity.zero
    , hp = (Unit.stats order.kind).maxHp
    }

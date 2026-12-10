module Game exposing
    ( Battle
    , Game
    , Order
    , Phase(..)
    , Shot
    , Tower
    , Unit
    , canAfford
    , deploy
    , init
    , maxShots
    , shotLifetimeTicks
    , spawnSpacing
    , startAssault
    , startingBudget
    , steps
    , towerCooldownTicks
    , towerDamageMax
    , towerDamageMin
    , unitPosition
    )

{-| The siege simulation: pure, deterministic, advanced one fixed tick at a
time by `step`. Nothing here knows about rendering or the browser.
-}

import Duration exposing (Duration)
import Game.Board as Board exposing (Tile)
import Game.Clock as Clock
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Quantity
import Random


{-| `level` is fixed for the whole game. `seed` is the simulation's own
random state; it is stepped explicitly, so the same seed and the same inputs
always give the same game.
-}
type alias Game =
    { level : Level
    , budget : Int
    , seed : Random.Seed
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
    , towers : List Tower
    , shots : List Shot
    }


{-| A defender's tower during the assault. `cooldown` is the number of ticks
until it may fire again (0 = ready).
-}
type alias Tower =
    { tile : Tile
    , cooldown : Int
    }


{-| A purely visual bolt from a tower to the unit it hit. The hit itself is
instant; the bolt just shows it for `ticksLeft` more ticks.
-}
type alias Shot =
    { from : Point2d Meters WorldCoordinates
    , to : Point2d Meters WorldCoordinates
    , ticksLeft : Int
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


towerRange : Length
towerRange =
    Length.meters 2.5


{-| 0.75 seconds between shots.
-}
towerCooldownTicks : Int
towerCooldownTicks =
    45


towerDamageMin : Int
towerDamageMin =
    6


towerDamageMax : Int
towerDamageMax =
    10


shotLifetimeTicks : Int
shotLifetimeTicks =
    8


{-| Upper bound on live bolts. When a new bolt would exceed it, the oldest is
dropped.
-}
maxShots : Int
maxShots =
    32


init : Level -> Random.Seed -> Game
init level seed =
    { level = level
    , budget = startingBudget
    , seed = seed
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
    if canAfford kind game && List.member lane game.level.lanes then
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
            { game
                | phase =
                    Assault
                        { units = []
                        , waiting = orders
                        , nextUnitId = 0
                        , towers = List.map (\site -> { tile = site.tile, cooldown = 0 }) game.level.towers
                        , shots = []
                        }
            }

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
            let
                ( afterFiring, seed ) =
                    battle
                        |> moveUnits
                        |> ageShots
                        |> fireTowers game.seed
            in
            { game
                | seed = seed
                , phase = Assault (afterFiring |> removeDead |> spawnWaiting)
            }


{-| Run `step` n times (n fixed ticks).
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



-- TOWERS


ageShots : Battle -> Battle
ageShots battle =
    { battle
        | shots =
            battle.shots
                |> List.map (\shot -> { shot | ticksLeft = shot.ticksLeft - 1 })
                |> List.filter (\shot -> shot.ticksLeft > 0)
    }


{-| Every tower counts down its cooldown; a ready tower hits the nearest unit
in range (ties go to the lowest unit id) for a random amount of damage.
Towers act in level order, each seeing the damage dealt by the ones before.
-}
fireTowers : Random.Seed -> Battle -> ( Battle, Random.Seed )
fireTowers seed battle =
    List.foldl
        (\tower ( current, currentSeed, towers ) ->
            let
                cooldown : Int
                cooldown =
                    max 0 (tower.cooldown - 1)
            in
            case ( cooldown, nearestTarget tower current.units ) of
                ( 0, Just target ) ->
                    let
                        ( damage, nextSeed ) =
                            Random.step (Random.int towerDamageMin towerDamageMax) currentSeed
                    in
                    ( { current
                        | units = List.map (damageIf target.id damage) current.units
                        , shots = addShot { from = Board.tileCenter tower.tile, to = unitPosition target, ticksLeft = shotLifetimeTicks } current.shots
                      }
                    , nextSeed
                    , towers ++ [ { tower | cooldown = towerCooldownTicks } ]
                    )

                _ ->
                    ( current, currentSeed, towers ++ [ { tower | cooldown = cooldown } ] )
        )
        ( battle, seed, [] )
        battle.towers
        |> (\( fired, nextSeed, towers ) -> ( { fired | towers = towers }, nextSeed ))


nearestTarget : Tower -> List Unit -> Maybe Unit
nearestTarget tower units =
    let
        towerPoint : Point2d Meters WorldCoordinates
        towerPoint =
            Board.tileCenter tower.tile

        distanceTo : Unit -> Length
        distanceTo unit =
            Point2d.distanceFrom towerPoint (unitPosition unit)
    in
    units
        |> List.filter (\unit -> unit.hp > 0 && (distanceTo unit |> Quantity.lessThanOrEqualTo towerRange))
        |> List.sortBy (\unit -> ( Length.inMeters (distanceTo unit), unit.id ))
        |> List.head


damageIf : Int -> Int -> Unit -> Unit
damageIf id damage unit =
    if unit.id == id then
        { unit | hp = max 0 (unit.hp - damage) }

    else
        unit


addShot : Shot -> List Shot -> List Shot
addShot shot shots =
    List.drop (List.length shots + 1 - maxShots) shots ++ [ shot ]


removeDead : Battle -> Battle
removeDead battle =
    { battle | units = List.filter (\unit -> unit.hp > 0) battle.units }

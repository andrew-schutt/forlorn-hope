module Game exposing
    ( AbilityState(..)
    , BrokenGate
    , Game
    , Gate
    , Hurry(..)
    , Order
    , Outcome(..)
    , Progress(..)
    , ReserveTarget(..)
    , Setup
    , Shot
    , Status(..)
    , Tower
    , TowerCondition(..)
    , Unit
    , UnitAction(..)
    , UnitSetup
    , assaultUnderWay
    , brokenGates
    , budget
    , canAfford
    , canCommand
    , canDeploy
    , comingWave
    , command
    , commandCooldown
    , deploy
    , gates
    , init
    , keepHp
    , level
    , maxShots
    , maxUnitsOnField
    , remaining
    , reserveAnswered
    , reserveTarget
    , restart
    , seed
    , setTowerHp
    , shotLifetimeTicks
    , shots
    , spawnSpacing
    , spedUpBy
    , startAssault
    , status
    , steps
    , survivors
    , takeBack
    , towers
    , unitPosition
    , units
    , waiting
    , wave
    , waveCount
    )

{-| The siege simulation: pure, deterministic, advanced one fixed tick at a
time by `step`. Nothing here knows about rendering or the browser.
-}

import Dict exposing (Dict)
import Duration exposing (Duration)
import Game.Board as Board exposing (Tile)
import Game.Clock as Clock
import Game.Command as Command exposing (Command)
import Game.Hp as Hp exposing (Hp)
import Game.Level as Level exposing (Lane, Level, WaveNumber)
import Game.Ticks as Ticks exposing (Ticks)
import Game.Tower as Tower exposing (TowerKind)
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Quantity
import Random


{-| A game in progress. It is opaque: other modules read it through the
functions below (`status`, `budget`, `units`, ...) and change it only through
the game's own rules (`deploy`, `startAssault`, `steps`, `restart`), so no
module can build a state the rules can't reach.

`level` is fixed for the whole game. `seed` is the simulation's own random
state; it is stepped explicitly, so the same seed and the same inputs always
give the same game. `bought` is every unit bought this game with the lane
it was sent to, in order, including units since killed or gone into the
keep (an order taken back leaves it). It is what the level's unit limits
count (`remaining`), across every wave, and what the defender's reserve
goes by (`readPlayer`).

-}
type Game
    = Game
        { level : Level
        , budget : Int
        , seed : Random.Seed
        , phase : Phase
        , bought : List Order
        }


{-| Where the siege stands (internal; read it with `status`).

  - `PlanningPhase orders`: before the first assault (wave 1); `orders`
    are deployments paid for but not yet on the field. Nothing moves.
  - `AssaultPhase wave battle`: wave `wave` (from 1) is under way and the
    simulation runs.
  - `RegroupPhase wave orders defences`: the break before wave `wave` (2
    or later). The last wave's field cleared; `defences` is what carries
    over (towers, with the new wave's added, gates and the keep's HP),
    and `orders` are the next wave's units, paid for. Nothing moves.
  - `OverPhase outcome wave battle`: the game ended in wave `wave`;
    `battle` is frozen as it was on the last tick so it can still be
    shown.

The wave number lives in the phases that have one, so "planning, but
wave 2" can't be written: planning is always wave 1.

-}
type Phase
    = PlanningPhase (List Order)
    | AssaultPhase WaveNumber Battle
    | RegroupPhase WaveNumber (List Order) Defences
    | OverPhase Outcome WaveNumber Battle


{-| What carries over from one wave to the next. There is no field here:
during a break nothing is on it, waiting or in the air. `answered` is
where the new wave's reserve went up, if it had one; it is kept because
orders for the new wave can change which lane is busiest.
-}
type alias Defences =
    { towers : Dict Int Tower
    , gates : Dict Int Gate
    , broken : List BrokenGate
    , keepHp : Hp
    , nextUnitId : Int
    , struckKeep : Int
    , answered : Maybe ReserveTarget
    }


{-| Where a wave's reserve goes: beside one lane, or beside every lane.
-}
type ReserveTarget
    = EveryLane
    | Beside Lane


{-| The phase as other modules see it: which stage the game is in, with no
data to build anything from.
-}
type Status
    = Planning
    | BetweenWaves
    | Assault Progress
    | Over Outcome


{-| How an assault under way is going.

  - `Running`: something can still happen without the player: units on
    the field or waiting to enter, bolts in flight, or a broken gate being
    rebuilt (so waiting with an empty field costs the open gate).
  - `Stalled`: nothing can happen until the player acts: no units on the
    field, none waiting to enter, and no bolts still in flight, in the
    last wave (before it, an empty field begins the break on the next
    tick). The game isn't lost, because there is money left to send more
    (otherwise the last tick would have declared defeat). Nothing moves
    until the player deploys again, restarts or leaves.

-}
type Progress
    = Running
    | Stalled


type Outcome
    = Victory
    | Defeat


{-| A unit the player has paid for, assigned to a lane, not yet on the field.
-}
type alias Order =
    { kind : UnitKind
    , lane : Lane
    }


{-| The field during a wave. `cooldowns` are the commands used this wave
that can't be used again yet, each with the ticks left (never zero: a
command whose cooldown runs out leaves the list). `struckKeep` counts the
units that reached the keep, in this wave and those before it (they leave
the field, but no tower killed them; see `survivors`).
-}
type alias Battle =
    { units : List Unit
    , waiting : List Order
    , nextUnitId : Int
    , towers : Dict Int Tower
    , gates : Dict Int Gate
    , broken : List BrokenGate
    , shots : List Shot
    , keepHp : Hp
    , struckKeep : Int
    , cooldowns : List ( Command, Ticks )
    }


{-| A gate still standing, with its HP (up to the HP the level gave it,
`Hp.most`). A gate whose HP reaches 0 is removed from the battle.
-}
type alias Gate =
    { id : GateId
    , tile : Tile
    , hp : Hp
    }


{-| A defender's tower during the assault.
-}
type alias Tower =
    { id : TowerId
    , tile : Tile
    , kind : TowerKind
    , condition : TowerCondition
    }


{-| Which tower: numbered in the level's order from 1, and a later wave's
towers after them. Only the game makes one, so a unit sapping a tower
holds the id of a tower the game made. The battle keeps towers in a map
by id, and a destroyed tower keeps its id.
-}
type TowerId
    = TowerId Int


{-| A gate that fell on a level whose gates are rebuilt: the gate, and the
ticks until it stands again (zero: due, and only waiting for the units in
its gateway to pass).
-}
type alias BrokenGate =
    { gate : Gate
    , left : Ticks
    }


{-| Which gate: numbered in the level's order from 1. A gate that falls
leaves the battle, and its id with it.
-}
type GateId
    = GateId Int


towerKey : TowerId -> Int
towerKey (TowerId key) =
    key


gateKey : GateId -> Int
gateKey (GateId key) =
    key


{-| Towers in a map by id. Its values come out in id order, which is the
level's order.
-}
towerMap : List Tower -> Dict Int Tower
towerMap list =
    Dict.fromList (List.map (\tower -> ( towerKey tower.id, tower )) list)


{-| A standing tower has HP (up to its kind's `maxHp`) and a `cooldown`,
the ticks until it may fire again (0 = ready). A destroyed tower is rubble:
it has neither, so it can't fire and can't have HP below zero.
-}
type TowerCondition
    = Standing { hp : Hp, cooldown : Ticks }
    | Destroyed


{-| A purely visual bolt from a tower to the unit it hit, or from a
catapult to the tower or gate it hit. The hit itself is instant; the bolt
just shows it for `ticksLeft` more ticks.
-}
type alias Shot =
    { from : Point2d Meters WorldCoordinates
    , to : Point2d Meters WorldCoordinates
    , ticksLeft : Ticks
    }


{-| A unit on the field. `ability` is its kind's ability with its timer,
if the ability has one (see `AbilityState`). `hurry` is whether a rally
has it walking faster.
-}
type alias Unit =
    { id : Int
    , kind : UnitKind
    , lane : Lane
    , progress : Length
    , hp : Hp
    , action : UnitAction
    , ability : AbilityState
    , hurry : Hurry
    }


{-| Whether a unit walks faster than its kind (`Command.Hasten`).

  - `NotHurried`: it walks at its kind's speed.
  - `Hurried`: it walks `fasterPercent` faster for `ticksLeft` more
    ticks (at least 1; on the last, it goes back to `NotHurried`). Tar
    still halves the step.

-}
type Hurry
    = NotHurried
    | Hurried { fasterPercent : Int, ticksLeft : Ticks }


{-| A unit's ability as it stands on the field, with its timer: the ticks
until it may be used again (zero means ready).

  - `NoTimedAbility`: the kind has no ability, or one with no timer (the
    shieldbearer's taunt, the sapper's sapping, which keeps its own
    cooldown in `Sapping`). There is no cooldown to read.
  - `Shells`: the catapult's ranged attack (`Unit.Shell`) and its reload.
  - `Heals`: the priest's heal (`Unit.Heal`) and its cooldown.

A unit gets its state from its kind when it enters the field
(`abilityStateOf`), and keeps that case for life: only the timer changes.

-}
type AbilityState
    = NoTimedAbility
    | Shells Unit.Ranged Ticks
    | Heals Unit.Healing Ticks


{-| What a unit on the field is doing.

  - `Walking`: moving along its lane.
  - `Attacking { gate, cooldown }`: stopped in front of the gate at that
    tile, hitting it whenever `cooldown` (ticks) runs out.
  - `Sapping { tower, cooldown }`: a sapper stopped beside the tower at
    that tile (see `Level.sapStop`), hitting it whenever `cooldown` runs
    out. Only sappers sap.

-}
type UnitAction
    = Walking
    | Attacking { gate : GateId, cooldown : Ticks }
    | Sapping { tower : TowerId, cooldown : Ticks }


{-| How far the last unit on a lane must have walked before the next one
waiting for that lane may enter.
-}
spawnSpacing : Length
spawnSpacing =
    Length.meters 0.75


shotLifetimeTicks : Ticks
shotLifetimeTicks =
    Ticks.fromInt 8


{-| Upper bound on units on the field at once: the number the 200-unit
performance check measured (60 fps). A level's budget can buy more; the rest
wait their turn to enter.
-}
maxUnitsOnField : Int
maxUnitsOnField =
    200


{-| Upper bound on live bolts. When a new bolt would exceed it, the oldest is
dropped.
-}
maxShots : Int
maxShots =
    32


init : Level -> Random.Seed -> Game
init givenLevel givenSeed =
    Game
        { level = givenLevel
        , budget = Level.budget givenLevel
        , seed = givenSeed
        , phase = PlanningPhase []
        , bought = []
        }


{-| A fresh game on the same level. Its seed is the old game's current seed,
so a replay gets different rolls but is still deterministic.
-}
restart : Game -> Game
restart (Game game) =
    init game.level game.seed



-- READING THE GAME


status : Game -> Status
status (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Planning

        RegroupPhase _ _ _ ->
            BetweenWaves

        AssaultPhase current battle ->
            Assault (progress current battle game.level)

        OverPhase outcome _ _ ->
            Over outcome


progress : WaveNumber -> Battle -> Level -> Progress
progress current battle givenLevel =
    -- Before the last wave, an empty field isn't stuck: the next tick
    -- begins the break.
    if List.isEmpty battle.units && List.isEmpty battle.waiting && List.isEmpty battle.shots && List.isEmpty battle.broken && Level.isLastWave current givenLevel then
        Stalled

    else
        Running


level : Game -> Level
level (Game game) =
    game.level


{-| The wave being planned or fought, from 1.
-}
wave : Game -> Int
wave (Game game) =
    Level.waveNumber (currentWave game.phase)


currentWave : Phase -> WaveNumber
currentWave phase =
    case phase of
        PlanningPhase _ ->
            Level.firstWave

        AssaultPhase current _ ->
            current

        RegroupPhase next _ _ ->
            next

        OverPhase _ current _ ->
            current


{-| Between waves, the wave about to start: its budget is already added
and its towers already stand. Nothing at any other time.
-}
comingWave : Game -> Maybe Level.Wave
comingWave (Game game) =
    case game.phase of
        RegroupPhase next _ _ ->
            Level.laterWave next game.level

        PlanningPhase _ ->
            Nothing

        AssaultPhase _ _ ->
            Nothing

        OverPhase _ _ _ ->
            Nothing


{-| Between waves, where the new wave's reserve has just gone up. Nothing
if the wave had no reserve, or at any other time.
-}
reserveAnswered : Game -> Maybe ReserveTarget
reserveAnswered (Game game) =
    case game.phase of
        RegroupPhase _ _ defences ->
            defences.answered

        PlanningPhase _ ->
            Nothing

        AssaultPhase _ _ ->
            Nothing

        OverPhase _ _ _ ->
            Nothing


{-| Where the reserve would go if the next wave with one began now
(`readPlayer`). Nothing once no wave with a reserve is still to come, and
after the end. The HUD shows it, so the player can see the defender's mind
change as they send units, and trick it.
-}
reserveTarget : Game -> Maybe ReserveTarget
reserveTarget (Game game) =
    let
        reserveToCome : WaveNumber -> Bool
        reserveToCome current =
            case Level.waveAfter current game.level of
                Just ( next, coming ) ->
                    not (List.isEmpty coming.reserve) || reserveToCome next

                Nothing ->
                    False

        targetFrom : WaveNumber -> Maybe ReserveTarget
        targetFrom current =
            if reserveToCome current then
                Just (readPlayer game.level game.bought)

            else
                Nothing
    in
    case game.phase of
        PlanningPhase _ ->
            targetFrom Level.firstWave

        AssaultPhase current _ ->
            targetFrom current

        RegroupPhase next _ _ ->
            targetFrom next

        OverPhase _ _ _ ->
            Nothing


{-| What the defender makes of the units sent this game: the lane most
went down, each unit counting once whatever it cost, a tie going to the
lane the level lists first. With fewer than `Level.fewestToRead` sent in
all, it can't tell, and covers every lane.
-}
readPlayer : Level -> List Order -> ReserveTarget
readPlayer givenLevel orders =
    let
        sentDown : Lane -> Int
        sentDown lane =
            List.length (List.filter (\order -> Level.laneName order.lane == Level.laneName lane) orders)

        busier : Lane -> Lane -> Lane
        busier lane busiest =
            if sentDown lane > sentDown busiest then
                lane

            else
                busiest
    in
    if List.length orders < Level.fewestToRead then
        EveryLane

    else
        Beside (List.foldl busier (Level.firstLane givenLevel) (Level.lanes givenLevel))


{-| How many waves the level has: 1 for a single assault.
-}
waveCount : Game -> Int
waveCount (Game game) =
    1 + List.length (Level.waves game.level)


{-| How much the player can still spend.
-}
budget : Game -> Int
budget (Game game) =
    game.budget


{-| The simulation's current random state. The next level chosen starts
from it, so playing again rolls differently.
-}
seed : Game -> Random.Seed
seed (Game game) =
    game.seed


{-| The keep's current HP: the level's starting value until the assault
begins, then the battle's.
-}
keepHp : Game -> Int
keepHp (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Level.keepHp game.level

        RegroupPhase _ _ defences ->
            Hp.left defences.keepHp

        AssaultPhase _ battle ->
            Hp.left battle.keepHp

        OverPhase _ _ battle ->
            Hp.left battle.keepHp


{-| Units on the field. None while planning.
-}
units : Game -> List Unit
units =
    battleField .units


{-| How many units, over every wave so far, entered the field and weren't
killed: those that struck the keep (they leave the field, but no tower
killed them) and those on the field now. Units still waiting to enter
don't count: they risked nothing.
-}
survivors : Game -> Int
survivors (Game game) =
    case game.phase of
        PlanningPhase _ ->
            0

        RegroupPhase _ _ defences ->
            defences.struckKeep

        AssaultPhase _ battle ->
            battle.struckKeep + List.length battle.units

        OverPhase _ _ battle ->
            battle.struckKeep + List.length battle.units


{-| Orders paid for but not yet on the field: everything ordered while
planning, then whatever is still waiting for its lane to clear.
-}
waiting : Game -> List Order
waiting (Game game) =
    case game.phase of
        PlanningPhase orders ->
            orders

        RegroupPhase _ orders _ ->
            orders

        AssaultPhase _ battle ->
            battle.waiting

        OverPhase _ _ battle ->
            battle.waiting


{-| The defenders' towers, standing (with HP and cooldown) or destroyed:
the level's towers, standing at full HP and ready, while planning, then
the battle's.
-}
towers : Game -> List Tower
towers (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Dict.values (readyTowers game.level)

        RegroupPhase _ _ defences ->
            Dict.values defences.towers

        AssaultPhase _ battle ->
            Dict.values battle.towers

        OverPhase _ _ battle ->
            Dict.values battle.towers


{-| The gates that fell and are being rebuilt. Always none on a level whose
gates stay broken.
-}
brokenGates : Game -> List BrokenGate
brokenGates (Game game) =
    case game.phase of
        PlanningPhase _ ->
            []

        RegroupPhase _ _ defences ->
            defences.broken

        AssaultPhase _ battle ->
            battle.broken

        OverPhase _ _ battle ->
            battle.broken


{-| The gates still standing: the level's gates at full HP while planning,
then the battle's.
-}
gates : Game -> List Gate
gates (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Dict.values (levelGates game.level)

        RegroupPhase _ _ defences ->
            Dict.values defences.gates

        AssaultPhase _ battle ->
            Dict.values battle.gates

        OverPhase _ _ battle ->
            Dict.values battle.gates


{-| Live bolts. None while planning. After the end, the bolts of the last
tick are kept (the HUD chooses not to draw them).
-}
shots : Game -> List Shot
shots =
    battleField .shots


battleField : (Battle -> List a) -> Game -> List a
battleField field (Game game) =
    case game.phase of
        PlanningPhase _ ->
            []

        RegroupPhase _ _ _ ->
            []

        AssaultPhase _ battle ->
            field battle

        OverPhase _ _ battle ->
            field battle



-- PLAYING


canAfford : UnitKind -> Game -> Bool
canAfford kind (Game game) =
    (Unit.stats kind).cost <= game.budget


{-| Whether `deploy` would do anything with this unit right now: the level
offers it, the player can afford it, it isn't at the level's limit for its
kind, and the game is not over.
-}
canDeploy : UnitKind -> Game -> Bool
canDeploy kind (Game game) =
    let
        allowed : Bool
        allowed =
            List.member kind (Level.units game.level) && canAfford kind (Game game) && remaining kind (Game game) /= Just 0
    in
    case game.phase of
        PlanningPhase _ ->
            allowed

        RegroupPhase _ _ _ ->
            allowed

        AssaultPhase _ _ ->
            allowed

        OverPhase _ _ _ ->
            False


{-| How many more units of this kind the level lets the player use this
game: its limit minus every one bought so far (alive or not). `Nothing` if
the level doesn't limit the kind.
-}
remaining : UnitKind -> Game -> Maybe Int
remaining kind (Game game) =
    Level.unitLimit kind game.level
        |> Maybe.map (\most -> max 0 (most - List.length (List.filter (\order -> order.kind == kind) game.bought)))


{-| Pay for a unit and send it to a lane. Does nothing if the level doesn't
offer that unit, the player can't afford it, or the lane is not part of the
level.
-}
deploy : UnitKind -> Lane -> Game -> Game
deploy kind lane (Game game) =
    if canDeploy kind (Game game) && List.member lane (Level.lanes game.level) then
        let
            order : Order
            order =
                { kind = kind, lane = lane }

            paid : Int
            paid =
                game.budget - (Unit.stats kind).cost
        in
        case game.phase of
            PlanningPhase orders ->
                Game { game | budget = paid, phase = PlanningPhase (orders ++ [ order ]), bought = game.bought ++ [ order ] }

            RegroupPhase next orders defences ->
                Game { game | budget = paid, phase = RegroupPhase next (orders ++ [ order ]) defences, bought = game.bought ++ [ order ] }

            AssaultPhase current battle ->
                Game { game | budget = paid, phase = AssaultPhase current { battle | waiting = battle.waiting ++ [ order ] }, bought = game.bought ++ [ order ] }

            OverPhase _ _ _ ->
                Game game

    else
        Game game


{-| Whether `command` would do anything with this command right now: an
assault is under way, the level offers it, the player can afford it, its
cooldown has run out, and there is at least one unit on the field for it
to act on (units still waiting to enter don't count).
-}
canCommand : Command -> Game -> Bool
canCommand given (Game game) =
    case game.phase of
        AssaultPhase _ battle ->
            List.member given (Level.commands game.level)
                && ((Command.stats given).cost <= game.budget)
                && not (List.any (\( used, _ ) -> used == given) battle.cooldowns)
                && not (List.isEmpty battle.units)

        PlanningPhase _ ->
            False

        RegroupPhase _ _ _ ->
            False

        OverPhase _ _ _ ->
            False


{-| The ticks until this command can be used again; zero when it is ready
(or no assault is under way).
-}
commandCooldown : Command -> Game -> Ticks
commandCooldown given (Game game) =
    case game.phase of
        AssaultPhase _ battle ->
            battle.cooldowns
                |> List.filter (\( used, _ ) -> used == given)
                |> List.head
                |> Maybe.map Tuple.second
                |> Maybe.withDefault Ticks.zero

        PlanningPhase _ ->
            Ticks.zero

        RegroupPhase _ _ _ ->
            Ticks.zero

        OverPhase _ _ _ ->
            Ticks.zero


{-| Use a command, aimed at a tile: pay its cost, start its cooldown, and
apply its effect around the tile's center. Does nothing unless
`canCommand`. The tile may be anywhere, even off the board; the effect
reaches whatever is near it.
-}
command : Command -> Tile -> Game -> Game
command given tile (Game game) =
    case game.phase of
        AssaultPhase current battle ->
            if canCommand given (Game game) then
                let
                    stats : Command.Stats
                    stats =
                        Command.stats given
                in
                Game
                    { game
                        | budget = game.budget - stats.cost
                        , phase =
                            AssaultPhase current
                                (applyEffect stats.effect (Board.tileCenter tile) { battle | cooldowns = ( given, stats.cooldownTicks ) :: battle.cooldowns })
                    }

            else
                Game game

        PlanningPhase _ ->
            Game game

        RegroupPhase _ _ _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


applyEffect : Command.Effect -> Point2d Meters WorldCoordinates -> Battle -> Battle
applyEffect effect center battle =
    case effect of
        Command.Hasten hasten ->
            let
                hurry : Unit -> Unit
                hurry unit =
                    if Point2d.distanceFrom center (unitPosition unit) |> Quantity.lessThanOrEqualTo hasten.radius then
                        { unit | hurry = Hurried { fasterPercent = hasten.fasterPercent, ticksLeft = hasten.durationTicks } }

                    else
                        unit
            in
            { battle | units = List.map hurry battle.units }


{-| Take back an order not yet on the field: the order at this place in
`waiting` leaves the queue, its cost comes back, and it no longer counts
against the level's limit. Does nothing unless the order at that place is
the one named (so a queue that moved on, as units entered the field,
can't lose the wrong order), or once the game is over.
-}
takeBack : Int -> Order -> Game -> Game
takeBack place named (Game game) =
    let
        without : List Order -> Maybe (List Order)
        without orders =
            if List.head (List.drop place orders) == Just named && place >= 0 then
                Just (List.take place orders ++ List.drop (place + 1) orders)

            else
                Nothing

        refunded : Phase -> Game
        refunded phase =
            Game
                { game
                    | budget = game.budget + (Unit.stats named.kind).cost
                    , phase = phase
                    , bought = removeLast named game.bought
                }
    in
    case game.phase of
        PlanningPhase orders ->
            without orders
                |> Maybe.map (\left -> refunded (PlanningPhase left))
                |> Maybe.withDefault (Game game)

        RegroupPhase next orders defences ->
            without orders
                |> Maybe.map (\left -> refunded (RegroupPhase next left defences))
                |> Maybe.withDefault (Game game)

        AssaultPhase current battle ->
            without battle.waiting
                |> Maybe.map (\left -> refunded (AssaultPhase current { battle | waiting = left }))
                |> Maybe.withDefault (Game game)

        OverPhase _ _ _ ->
            Game game


{-| The list without the last item equal to this one.
-}
removeLast : a -> List a -> List a
removeLast item list =
    List.reverse list |> removeFirst item |> List.reverse


removeFirst : a -> List a -> List a
removeFirst item list =
    case list of
        first :: rest ->
            if first == item then
                rest

            else
                first :: removeFirst item rest

        [] ->
            []


startAssault : Game -> Game
startAssault (Game game) =
    case game.phase of
        PlanningPhase orders ->
            Game
                { game
                    | phase =
                        AssaultPhase Level.firstWave
                            { units = []
                            , waiting = orders
                            , nextUnitId = 0
                            , towers = readyTowers game.level
                            , gates = levelGates game.level
                            , broken = []
                            , shots = []
                            , keepHp = Hp.full (Level.keepHp game.level)
                            , struckKeep = 0
                            , cooldowns = []
                            }
                }

        RegroupPhase next orders defences ->
            Game
                { game
                    | phase =
                        AssaultPhase next
                            { units = []
                            , waiting = orders
                            , nextUnitId = defences.nextUnitId
                            , towers = defences.towers
                            , gates = defences.gates
                            , broken = defences.broken
                            , shots = []
                            , keepHp = defences.keepHp
                            , struckKeep = defences.struckKeep
                            , cooldowns = []
                            }
                }

        AssaultPhase _ _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


levelGates : Level -> Dict Int Gate
levelGates givenLevel =
    Level.gates givenLevel
        |> List.indexedMap (\index site -> ( index + 1, { id = GateId (index + 1), tile = site.tile, hp = Hp.full site.hp } ))
        |> Dict.fromList


readyTowers : Level -> Dict Int Tower
readyTowers givenLevel =
    readyTowersFrom 1 (Level.towers givenLevel)


{-| The towers at these sites, standing at full HP and ready, numbered
from `firstId` in the sites' order.
-}
readyTowersFrom : Int -> List Level.TowerSite -> Dict Int Tower
readyTowersFrom firstId sites =
    sites
        |> List.indexedMap (\index site -> readyTower (TowerId (firstId + index)) site)
        |> towerMap


readyTower : TowerId -> Level.TowerSite -> Tower
readyTower id site =
    { id = id, tile = site.tile, kind = site.kind, condition = Standing { hp = Hp.full (Tower.stats site.kind).maxHp, cooldown = Ticks.zero } }


{-| Advance the simulation by one fixed tick (`Game.Clock.tickMs`).
-}
step : Game -> Game
step (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Game game

        AssaultPhase current battle ->
            case progress current battle game.level of
                Stalled ->
                    -- Time stands still until the player sends more:
                    -- cooldowns, reloads and the random state wait, so it
                    -- doesn't matter how many frames arrive meanwhile (the
                    -- frame-time readout asks for frames during a stall).
                    -- Only the outcome is decided.
                    Game { game | phase = decidePhase (List.any (\kind -> canDeploy kind (Game game)) (Level.units game.level)) current battle }

                Running ->
                    let
                        ( afterFiring, nextSeed ) =
                            battle
                                |> coolCommands
                                |> moveUnits (Level.tarPits game.level)
                                |> attackGates
                                |> sapTowers
                                |> unitsReachKeep
                                |> ageShots
                                |> fireCatapults
                                |> healUnits
                                |> rebuildGates game.level battle.gates
                                |> fireTowers game.seed

                        next : Battle
                        next =
                            afterFiring |> removeDead |> spawnWaiting

                        fieldIsClear : Bool
                        fieldIsClear =
                            List.isEmpty next.units && List.isEmpty next.waiting

                        -- Victory, defeat or the assault going on.
                        decided : Game
                        decided =
                            Game
                                { game
                                    | seed = nextSeed
                                    , phase = decidePhase (List.any (\kind -> canDeploy kind (Game game)) (Level.units game.level)) current next
                                }
                    in
                    if Hp.isEmpty next.keepHp then
                        Game { game | seed = nextSeed, phase = OverPhase Victory current next }

                    else
                        case Level.waveAfter current game.level of
                            Just ( number, nextWave ) ->
                                if fieldIsClear then
                                    Game
                                        { game
                                            | seed = nextSeed
                                            , budget = game.budget + nextWave.budget
                                            , phase = RegroupPhase number [] (regroup game.level (readPlayer game.level game.bought) nextWave next)
                                        }

                                else
                                    decided

                            Nothing ->
                                decided

        RegroupPhase _ _ _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


{-| What carries over into the break before the next wave: every standing
tower keeps its HP and is ready to fire, rubble stays rubble, and the
wave's new towers join, standing at full HP and ready, its reserve where
`target` says; the gates still standing, and the keep's HP. Nothing
on the field carries over.
-}
regroup : Level -> ReserveTarget -> Level.Wave -> Battle -> Defences
regroup givenLevel target nextWave battle =
    let
        answeredLanes : List Lane
        answeredLanes =
            case target of
                EveryLane ->
                    Level.lanes givenLevel

                Beside lane ->
                    [ lane ]

        ready : Tower -> Tower
        ready tower =
            case tower.condition of
                Standing standing ->
                    { tower | condition = Standing { standing | cooldown = Ticks.zero } }

                Destroyed ->
                    tower
    in
    { towers =
        Dict.union
            (Dict.map (\_ tower -> ready tower) battle.towers)
            -- The new wave's towers are numbered after every tower so far.
            (readyTowersFrom (1 + Maybe.withDefault 0 (List.maximum (Dict.keys battle.towers))) (Level.arriving answeredLanes nextWave))
    , gates = battle.gates
    , broken = battle.broken
    , keepHp = battle.keepHp
    , nextUnitId = battle.nextUnitId
    , struckKeep = battle.struckKeep
    , answered =
        if List.isEmpty nextWave.reserve then
            Nothing

        else
            Just target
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



-- STARTING FROM A GIVEN BATTLEFIELD


{-| An assault already under way, described field by field. Tests use it to
set up exact situations, such as one unit next to one tower.
-}
type alias Setup =
    { level : Level
    , seed : Random.Seed
    , budget : Int
    , keepHp : Int
    , units : List UnitSetup
    , waiting : List Order
    , shots : List Shot
    }


{-| A unit to put on the field. It gets its id from its place in the list.
-}
type alias UnitSetup =
    { kind : UnitKind
    , lane : Lane
    , progress : Length
    , hp : Int
    }


{-| Start an assault from a `Setup`. Every tower in the level is on the field
and ready. Values out of the ranges the real game keeps to are corrected
rather than trusted:

  - units are numbered 1, 2, 3, ... in the order given;
  - unit HP is kept between 1 and the unit's maximum, and progress on the
    lane and not past any gate (every gate of the level stands, at full HP);
    units start walking, and one placed exactly at a gate starts attacking
    it on the next tick;
  - keep HP is kept between 1 and the level's keep HP (0 would be a victory
    nobody has declared yet);
  - the budget is kept between 0 and the level's starting budget;
  - units and orders on lanes that aren't in the level, or of kinds the
    level doesn't offer, are dropped, and at most `maxUnitsOnField` units are kept (the first ones given);
  - units and orders past the level's limit for their kind are dropped
    (units count first, then orders), and the rest count as bought;
  - only the newest `maxShots` bolts are kept, each with 1 to
    `shotLifetimeTicks` ticks left.

Two things are allowed on purpose, because tests need them: a unit may start
exactly at the end of its lane (the next tick it hits the keep), and units
and bolts may be anywhere along their lanes, unlike a real battle where
spawn spacing keeps units apart. Whether the game is won or lost is decided
by the next tick, as always.

@test-helper: only tests use this so far.

-}
assaultUnderWay : Setup -> Game
assaultUnderWay given =
    let
        onLevel : { a | kind : UnitKind, lane : Lane } -> Bool
        onLevel { kind, lane } =
            List.member lane (Level.lanes given.level) && List.member kind (Level.units given.level)

        -- The end of the lane, or the first gate on it if that comes sooner:
        -- every gate stands at the start, and no unit may be past one.
        furthestAllowed : Lane -> Length
        furthestAllowed lane =
            Level.gates given.level
                |> List.filterMap (\gate -> Level.gateStop lane gate.tile)
                |> List.foldl Quantity.min (Level.laneLength lane)

        keptUnits : List UnitSetup
        keptUnits =
            given.units
                |> List.filter onLevel
                |> List.take maxUnitsOnField
                |> withinLimits []

        keptWaiting : List Order
        keptWaiting =
            List.filter onLevel given.waiting
                |> withinLimits (List.map .kind keptUnits)

        -- Keep items in order while their kind is under the level's limit,
        -- counting from the kinds already kept.
        withinLimits : List UnitKind -> List { a | kind : UnitKind } -> List { a | kind : UnitKind }
        withinLimits alreadyKept items =
            List.foldl
                (\item ( counted, kept ) ->
                    case Level.unitLimit item.kind given.level of
                        Just most ->
                            if List.length (List.filter ((==) item.kind) counted) < most then
                                ( item.kind :: counted, kept ++ [ item ] )

                            else
                                ( counted, kept )

                        Nothing ->
                            ( item.kind :: counted, kept ++ [ item ] )
                )
                ( alreadyKept, [] )
                items
                |> Tuple.second

        fieldUnits : List Unit
        fieldUnits =
            keptUnits
                |> List.indexedMap
                    (\index unit ->
                        { id = index + 1
                        , kind = unit.kind
                        , lane = unit.lane
                        , progress = unit.progress |> Quantity.clamp Quantity.zero (furthestAllowed unit.lane)
                        , hp = Hp.upTo (Unit.stats unit.kind).maxHp (max 1 unit.hp)
                        , action = Walking
                        , ability = abilityStateOf unit.kind
                        , hurry = NotHurried
                        }
                    )
    in
    Game
        { level = given.level
        , budget = clamp 0 (Level.budget given.level) given.budget
        , seed = given.seed
        , phase =
            AssaultPhase Level.firstWave
                { units = fieldUnits
                , waiting = keptWaiting
                , nextUnitId = List.length fieldUnits + 1
                , towers = readyTowers given.level
                , gates = levelGates given.level
                , broken = []
                , shots =
                    List.drop (List.length given.shots - maxShots) given.shots
                        |> List.map (\shot -> { shot | ticksLeft = Ticks.fromInt (clamp 1 (Ticks.toInt shotLifetimeTicks) (Ticks.toInt shot.ticksLeft)) })
                , keepHp = Hp.upTo (Level.keepHp given.level) (max 1 given.keepHp)
                , struckKeep = 0
                , cooldowns = []
                }
        , bought = List.map (\{ kind, lane } -> { kind = kind, lane = lane }) keptUnits ++ keptWaiting
        }


{-| Set the HP of the tower at a tile, during the assault. HP of 0 or less
destroys it; HP above its kind's maximum is kept at the maximum. A standing
tower keeps its cooldown (a destroyed one brought back starts ready). Does
nothing while planning or after the end, or if no tower stands at the tile.

Play never uses this: towers are damaged only by `damageTowers`, which
never brings one back. It lets tests set up a damaged or destroyed tower
directly.

@test-helper: only tests use this so far.

-}
setTowerHp : Tile -> Int -> Game -> Game
setTowerHp tile hp (Game game) =
    let
        setOn : Tower -> Tower
        setOn tower =
            if tower.tile /= tile then
                tower

            else if hp <= 0 then
                { tower | condition = Destroyed }

            else
                let
                    clamped : Hp
                    clamped =
                        Hp.upTo (Tower.stats tower.kind).maxHp hp
                in
                case tower.condition of
                    Standing standing ->
                        { tower | condition = Standing { standing | hp = clamped } }

                    Destroyed ->
                        { tower | condition = Standing { hp = clamped, cooldown = Ticks.zero } }
    in
    case game.phase of
        AssaultPhase current battle ->
            Game { game | phase = AssaultPhase current { battle | towers = Dict.map (\_ tower -> setOn tower) battle.towers } }

        PlanningPhase _ ->
            Game game

        RegroupPhase _ _ _ ->
            Game game

        OverPhase _ _ _ ->
            Game game



-- INTERNALS


tickDuration : Duration
tickDuration =
    Duration.milliseconds Clock.tickMs


moveUnits : List Tile -> Battle -> Battle
moveUnits tarPits battle =
    { battle | units = List.map (moveUnit tarPits battle >> easeHurry) battle.units }


{-| One tick of a unit's hurry passes, walking or stopped.
-}
easeHurry : Unit -> Unit
easeHurry unit =
    case unit.hurry of
        NotHurried ->
            unit

        Hurried hurried ->
            let
                left : Ticks
                left =
                    Ticks.countDown hurried.ticksLeft
            in
            if Ticks.isZero left then
                { unit | hurry = NotHurried }

            else
                { unit | hurry = Hurried { hurried | ticksLeft = left } }


{-| One tick of every command's cooldown passes; a command that is ready
again leaves the list.
-}
coolCommands : Battle -> Battle
coolCommands battle =
    { battle
        | cooldowns =
            battle.cooldowns
                |> List.map (Tuple.mapSecond Ticks.countDown)
                |> List.filter (Tuple.second >> Ticks.isZero >> not)
    }


{-| A walking unit moves on, but never past the next place it must stop: a
standing gate on its lane, or, for a sapper, a standing tower beside it.
On reaching one, the unit stops and starts attacking it. A unit whose gate
or tower has fallen walks on.
-}
moveUnit : List Tile -> Battle -> Unit -> Unit
moveUnit tarPits battle unit =
    case unit.action of
        Attacking attack ->
            if Dict.member (gateKey attack.gate) battle.gates then
                unit

            else
                walk tarPits battle { unit | action = Walking }

        Sapping sap ->
            if isStanding sap.tower battle.towers then
                unit

            else
                walk tarPits battle { unit | action = Walking }

        Walking ->
            walk tarPits battle unit


isStanding : TowerId -> Dict Int Tower -> Bool
isStanding id towerById =
    case Dict.get (towerKey id) towerById of
        Just tower ->
            tower.condition /= Destroyed

        Nothing ->
            False


{-| One tick's walk: the kind's speed for one tick, made faster by a
rally's hurry, and halved for a unit standing on a tar pit at the start of
the tick (`Level.tileAt`). Always more than nothing, so tar never stops a
unit or turns it back.
-}
walk : List Tile -> Battle -> Unit -> Unit
walk tarPits battle unit =
    let
        kindStep : Length
        kindStep =
            (Unit.stats unit.kind).speed |> Quantity.for tickDuration

        fullStep : Length
        fullStep =
            case unit.hurry of
                NotHurried ->
                    kindStep

                Hurried { fasterPercent } ->
                    kindStep |> Quantity.multiplyBy (1 + toFloat fasterPercent / 100)

        -- Levels without tar skip the tile lookup.
        walked : Length
        walked =
            if List.isEmpty tarPits then
                fullStep

            else
                case Level.tileAt unit.lane unit.progress of
                    Just tile ->
                        if List.member tile tarPits then
                            Quantity.half fullStep

                        else
                            fullStep

                    Nothing ->
                        fullStep

        moved : Length
        moved =
            unit.progress |> Quantity.plus walked |> Quantity.min (Level.laneLength unit.lane)
    in
    case nextStop battle unit of
        Just ( action, stop ) ->
            if moved |> Quantity.greaterThanOrEqualTo stop then
                { unit | progress = stop, action = action }

            else
                { unit | progress = moved }

        Nothing ->
            { unit | progress = moved }


{-| The nearest place ahead of (or exactly at) a unit where it must stop,
and what it does there: attack a standing gate on its lane, or, for a
sapper, sap a standing tower beside its lane.
-}
nextStop : Battle -> Unit -> Maybe ( UnitAction, Length )
nextStop battle unit =
    let
        gateStops : List ( UnitAction, Length )
        gateStops =
            Dict.values battle.gates
                |> List.filterMap (\gate -> Level.gateStop unit.lane gate.tile |> Maybe.map (\stop -> ( Attacking { gate = gate.id, cooldown = Ticks.zero }, stop )))

        towerStops : List ( UnitAction, Length )
        towerStops =
            if Unit.saps unit.kind then
                Dict.values battle.towers
                    |> List.filter (\tower -> tower.condition /= Destroyed)
                    |> List.filterMap (\tower -> Level.sapStop unit.lane tower.tile |> Maybe.map (\stop -> ( Sapping { tower = tower.id, cooldown = Ticks.zero }, stop )))

            else
                []
    in
    (gateStops ++ towerStops)
        |> List.filter (\( _, stop ) -> stop |> Quantity.greaterThanOrEqualTo unit.progress)
        |> List.sortBy (\( _, stop ) -> Length.inMeters stop)
        |> List.head


{-| Every unit at a standing gate counts down its cooldown and, when ready,
hits the gate for its kind's `gateDamage`. A gate whose HP reaches 0 is
removed; its attackers walk on next tick.
-}
attackGates : Battle -> Battle
attackGates battle =
    let
        ( attackers, hits ) =
            List.foldl
                (\unit ( done, dealt ) ->
                    case unit.action of
                        Attacking attack ->
                            if Dict.member (gateKey attack.gate) battle.gates then
                                let
                                    cooldown : Ticks
                                    cooldown =
                                        Ticks.countDown attack.cooldown
                                in
                                if Ticks.isZero cooldown then
                                    ( done ++ [ { unit | action = Attacking { attack | cooldown = (Unit.stats unit.kind).attackCooldownTicks } } ]
                                    , ( attack.gate, (Unit.stats unit.kind).gateDamage ) :: dealt
                                    )

                                else
                                    ( done ++ [ { unit | action = Attacking { attack | cooldown = cooldown } } ], dealt )

                            else
                                ( done ++ [ unit ], dealt )

                        Walking ->
                            ( done ++ [ unit ], dealt )

                        Sapping _ ->
                            ( done ++ [ unit ], dealt )
                )
                ( [], [] )
                battle.units
    in
    { battle | units = attackers, gates = damageGates hits battle.gates }


{-| Deal damage to gates: each `( gate, damage )` hits that gate. A gate
whose HP reaches 0 falls and is removed.
-}
damageGates : List ( GateId, Int ) -> Dict Int Gate -> Dict Int Gate
damageGates hits standing =
    let
        damageTo : GateId -> Int
        damageTo id =
            hits |> List.filter (\( hit, _ ) -> hit == id) |> List.map Tuple.second |> List.sum
    in
    standing
        |> Dict.map (\_ gate -> { gate | hp = Hp.damage (damageTo gate.id) gate.hp })
        |> Dict.filter (\_ gate -> not (Hp.isEmpty gate.hp))


{-| On a level whose gates are rebuilt, start the countdown of each gate
that fell this tick (one in `before` that no longer stands), move the others
on, and stand up again, at full HP, each gate whose time has come and whose
gateway is clear.
-}
rebuildGates : Level -> Dict Int Gate -> Battle -> Battle
rebuildGates givenLevel before battle =
    case Level.gateRepair givenLevel of
        Level.StaysBroken ->
            battle

        Level.RebuiltAfter ticks ->
            let
                fallen : List BrokenGate
                fallen =
                    Dict.diff before battle.gates
                        |> Dict.values
                        |> List.map (\gate -> { gate = { gate | hp = Hp.full (Hp.most gate.hp) }, left = ticks })

                ( rebuilt, stillBroken ) =
                    battle.broken
                        |> List.map (\broken -> { broken | left = Ticks.countDown broken.left })
                        |> List.partition (\broken -> Ticks.isZero broken.left && not (List.any (isInGateway broken.gate.tile) battle.units))
            in
            { battle
                | gates = List.foldl (\{ gate } -> Dict.insert (gateKey gate.id) gate) battle.gates rebuilt
                , broken = stillBroken ++ fallen
            }


{-| Whether a unit is past where it would stop for a gate at this tile, but
not yet off the tile.
-}
isInGateway : Tile -> Unit -> Bool
isInGateway tile unit =
    case Level.gateStop unit.lane tile of
        Just stop ->
            (unit.progress |> Quantity.greaterThan stop) && Level.tileAt unit.lane unit.progress == Just tile

        Nothing ->
            False


{-| Every sapper at a standing tower counts down its cooldown and, when
ready, hits the tower for its kind's tower damage (`Unit.towerDamage`). A tower whose HP runs
out is destroyed (see `damageTowers`); its sappers walk on next tick.
-}
sapTowers : Battle -> Battle
sapTowers battle =
    let
        ( sappers, hits ) =
            List.foldl
                (\unit ( done, dealt ) ->
                    case unit.action of
                        Sapping sap ->
                            if isStanding sap.tower battle.towers then
                                let
                                    cooldown : Ticks
                                    cooldown =
                                        Ticks.countDown sap.cooldown
                                in
                                if Ticks.isZero cooldown then
                                    ( done ++ [ { unit | action = Sapping { sap | cooldown = (Unit.stats unit.kind).attackCooldownTicks } } ]
                                    , ( sap.tower, Unit.towerDamage unit.kind ) :: dealt
                                    )

                                else
                                    ( done ++ [ { unit | action = Sapping { sap | cooldown = cooldown } } ], dealt )

                            else
                                ( done ++ [ unit ], dealt )

                        Walking ->
                            ( done ++ [ unit ], dealt )

                        Attacking _ ->
                            ( done ++ [ unit ], dealt )
                )
                ( [], [] )
                battle.units
    in
    { battle | units = sappers, towers = damageTowers hits battle.towers }


{-| What a catapult's shot can hit.
-}
type SiegeTarget
    = TowerAt TowerId
    | GateAt GateId


{-| One catapult shell landing: what it hits, for how much, and where the
bolt that shows it goes.
-}
type alias CatapultHit =
    { target : SiegeTarget
    , damage : Int
    , from : Point2d Meters WorldCoordinates
    , to : Point2d Meters WorldCoordinates
    }


{-| Every unit with a ranged attack (the catapult) counts down its reload
and, when ready, hits the nearest standing tower or gate within range,
whether it is walking or stopped. Each hit shows a bolt. Hits are dealt
after every catapult has chosen its target.
-}
fireCatapults : Battle -> Battle
fireCatapults battle =
    let
        ( fired, hits ) =
            List.foldl
                (\unit ( done, dealt ) ->
                    case unit.ability of
                        Shells ranged lastReload ->
                            let
                                reload : Ticks
                                reload =
                                    Ticks.countDown lastReload

                                waitOn : ( List Unit, List CatapultHit )
                                waitOn =
                                    ( done ++ [ { unit | ability = Shells ranged reload } ], dealt )
                            in
                            if Ticks.isZero reload then
                                case siegeTarget ranged.range battle unit of
                                    Just ( target, point ) ->
                                        ( done ++ [ { unit | ability = Shells ranged ranged.cooldownTicks } ]
                                        , { target = target, damage = ranged.damage, from = unitPosition unit, to = point } :: dealt
                                        )

                                    Nothing ->
                                        waitOn

                            else
                                waitOn

                        Heals _ _ ->
                            ( done ++ [ unit ], dealt )

                        NoTimedAbility ->
                            ( done ++ [ unit ], dealt )
                )
                ( [], [] )
                battle.units

        towerHits : List ( TowerId, Int )
        towerHits =
            List.filterMap
                (\hit ->
                    case hit.target of
                        TowerAt id ->
                            Just ( id, hit.damage )

                        GateAt _ ->
                            Nothing
                )
                hits

        gateHits : List ( GateId, Int )
        gateHits =
            List.filterMap
                (\hit ->
                    case hit.target of
                        GateAt id ->
                            Just ( id, hit.damage )

                        TowerAt _ ->
                            Nothing
                )
                hits
    in
    { battle
        | units = fired
        , towers = damageTowers towerHits battle.towers
        , gates = damageGates gateHits battle.gates
        , shots =
            -- `hits` is newest first; add the oldest first.
            List.foldr (\hit live -> addShot { from = hit.from, to = hit.to, ticksLeft = shotLifetimeTicks } live)
                battle.shots
                hits
    }


{-| The nearest standing tower or gate within `range` of a unit, and the
point it is aimed at (the tile's center). Ties go to towers, then to the
lower tile.
-}
siegeTarget : Length -> Battle -> Unit -> Maybe ( SiegeTarget, Point2d Meters WorldCoordinates )
siegeTarget range battle unit =
    let
        from : Point2d Meters WorldCoordinates
        from =
            unitPosition unit

        candidate : Int -> SiegeTarget -> Tile -> Maybe ( ( Float, Int, ( Int, Int ) ), ( SiegeTarget, Point2d Meters WorldCoordinates ) )
        candidate order target tile =
            let
                point : Point2d Meters WorldCoordinates
                point =
                    Board.tileCenter tile

                distance : Length
                distance =
                    Point2d.distanceFrom from point
            in
            if distance |> Quantity.lessThanOrEqualTo range then
                -- Ties go to the lower column, then the lower row.
                Just ( ( Length.inMeters distance, order, ( tile.column, tile.row ) ), ( target, point ) )

            else
                Nothing
    in
    (List.filterMap (\tower -> candidate 0 (TowerAt tower.id) tower.tile) (List.filter (\tower -> tower.condition /= Destroyed) (Dict.values battle.towers))
        ++ List.filterMap (\gate -> candidate 1 (GateAt gate.id) gate.tile) (Dict.values battle.gates)
    )
        |> List.sortBy Tuple.first
        |> List.head
        |> Maybe.map Tuple.second


{-| Deal damage to towers: each `( tower, damage )` hits that tower. A
standing tower whose HP reaches 0 is destroyed. A destroyed tower
stays destroyed: this is the only way the game's rules change a tower's
HP, and it can only lower it. (The test fixture `setTowerHp` is not used
in play.)
-}
damageTowers : List ( TowerId, Int ) -> Dict Int Tower -> Dict Int Tower
damageTowers hits towerById =
    let
        damageTo : TowerId -> Int
        damageTo id =
            hits |> List.filter (\( hit, _ ) -> hit == id) |> List.map Tuple.second |> List.sum
    in
    Dict.map
        (\_ tower ->
            case tower.condition of
                Standing standing ->
                    let
                        hp : Hp
                        hp =
                            Hp.damage (damageTo tower.id) standing.hp
                    in
                    if Hp.isEmpty hp then
                        { tower | condition = Destroyed }

                    else
                        { tower | condition = Standing { standing | hp = hp } }

                Destroyed ->
                    tower
        )
        towerById


{-| Let waiting orders onto the field, in order, at most one per lane per
tick, only onto a lane whose last unit has walked `spawnSpacing`, and only
while fewer than `maxUnitsOnField` units are on the field.
-}
spawnWaiting : Battle -> Battle
spawnWaiting battle =
    let
        ( spawned, stillWaiting, nextId ) =
            List.foldl
                (\order ( new, held, id ) ->
                    if isLaneClear order.lane (battle.units ++ new) && List.length battle.units + List.length new < maxUnitsOnField then
                        ( new ++ [ newUnit id order ], held, id + 1 )

                    else
                        ( new, held ++ [ order ], id )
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
isLaneClear lane onField =
    List.all (\unit -> unit.lane /= lane || (unit.progress |> Quantity.greaterThanOrEqualTo spawnSpacing)) onField


{-| Every unit that heals (the war priest) counts down its cooldown and,
when it is ready and some other living unit within its reach is hurt,
heals every other living unit within reach by its amount, walking or
stopped. A priest never heals itself, heals from several priests add up,
and nobody goes above their kind's max HP. Who is in reach is worked out
from where everyone stands before any heal lands. With nobody near hurt,
a ready priest stays ready.
-}
healUnits : Battle -> Battle
healUnits battle =
    let
        -- Each unit's position, worked out once: finding a point on a lane
        -- walks along it, too slow to repeat for every pair.
        located : List ( Unit, Point2d Meters WorldCoordinates )
        located =
            List.map (\unit -> ( unit, unitPosition unit )) battle.units

        reaches : ( Unit, Point2d Meters WorldCoordinates ) -> Unit.Healing -> ( Unit, Point2d Meters WorldCoordinates ) -> Bool
        reaches ( healer, healerAt ) heal ( other, otherAt ) =
            other.id /= healer.id && not (Hp.isEmpty other.hp) && (Point2d.distanceFrom healerAt otherAt |> Quantity.lessThanOrEqualTo heal.range)

        isHurt : Unit -> Bool
        isHurt unit =
            not (Hp.isFull unit.hp)

        ( countedBackwards, heals ) =
            List.foldl
                (\(( unit, _ ) as here) ( done, given ) ->
                    case unit.ability of
                        Heals heal lastCooldown ->
                            let
                                ready : Ticks
                                ready =
                                    Ticks.countDown lastCooldown
                            in
                            if Ticks.isZero ready && List.any (\(( other, _ ) as there) -> isHurt other && reaches here heal there) located then
                                ( ( { unit | ability = Heals heal heal.cooldownTicks }, Tuple.second here ) :: done, ( here, heal ) :: given )

                            else
                                ( ( { unit | ability = Heals heal ready }, Tuple.second here ) :: done, given )

                        Shells _ _ ->
                            ( here :: done, given )

                        NoTimedAbility ->
                            ( here :: done, given )
                )
                ( [], [] )
                located

        healed : ( Unit, Point2d Meters WorldCoordinates ) -> Unit
        healed (( unit, _ ) as here) =
            let
                gained : Int
                gained =
                    List.sum
                        (List.map
                            (\( healer, heal ) ->
                                if reaches healer heal here then
                                    heal.amount

                                else
                                    0
                            )
                            heals
                        )
            in
            if gained == 0 then
                unit

            else
                { unit | hp = Hp.heal gained unit.hp }
    in
    { battle | units = List.reverse (List.map healed countedBackwards) }


newUnit : Int -> Order -> Unit
newUnit id order =
    { id = id
    , kind = order.kind
    , lane = order.lane
    , progress = Quantity.zero
    , hp = Hp.full (Unit.stats order.kind).maxHp
    , action = Walking
    , ability = abilityStateOf order.kind
    , hurry = NotHurried
    }


{-| A kind's ability as a unit enters the field: ready, if it has a timer.
-}
abilityStateOf : UnitKind -> AbilityState
abilityStateOf kind =
    case (Unit.stats kind).ability of
        Unit.Shell ranged ->
            Shells ranged Ticks.zero

        Unit.Heal heal ->
            Heals heal Ticks.zero

        Unit.NoAbility ->
            NoTimedAbility

        Unit.Taunt ->
            NoTimedAbility

        Unit.Sap _ ->
            NoTimedAbility



-- THE KEEP AND THE OUTCOME


{-| Units at the end of their lane hit the keep for their `keepDamage` and
leave the field. Keep HP stops at zero.
-}
unitsReachKeep : Battle -> Battle
unitsReachKeep battle =
    let
        ( arrived, walking ) =
            List.partition (\unit -> unit.progress |> Quantity.greaterThanOrEqualTo (Level.laneLength unit.lane)) battle.units

        damage : Int
        damage =
            arrived |> List.map (\unit -> (Unit.stats unit.kind).keepDamage) |> List.sum
    in
    { battle | units = walking, keepHp = Hp.damage damage battle.keepHp, struckKeep = battle.struckKeep + List.length arrived }


{-| Victory when the keep has no HP left. Defeat when nothing is left to
fight with: no units on the field, none waiting, and no unit the player may
still buy (`canBuyMore`: every unit the level offers is too dear or at its
limit).
-}
decidePhase : Bool -> WaveNumber -> Battle -> Phase
decidePhase canBuyMore current battle =
    if Hp.isEmpty battle.keepHp then
        OverPhase Victory current battle

    else if List.isEmpty battle.units && List.isEmpty battle.waiting && not canBuyMore then
        OverPhase Defeat current battle

    else
        AssaultPhase current battle



-- TOWERS


ageShots : Battle -> Battle
ageShots battle =
    { battle
        | shots =
            battle.shots
                |> List.map (\shot -> { shot | ticksLeft = Ticks.countDown shot.ticksLeft })
                |> List.filter (\shot -> not (Ticks.isZero shot.ticksLeft))
    }


{-| Every standing tower that shoots counts down its cooldown; a ready
one hits its targets (see `chooseTargets`), each for its kind's damage,
and shows one bolt, to the first target, however many it hits. A ready
tower with no target stays ready. Towers act in level order, each seeing
the damage dealt by the ones before. Destroyed towers and spotters (the
lookout) do nothing here.
-}
fireTowers : Random.Seed -> Battle -> ( Battle, Random.Seed )
fireTowers startSeed battle =
    -- Dict.foldl goes in key order: the towers' ids, the level's order.
    Dict.foldl
        (\_ tower ( current, currentSeed, handled ) ->
            case tower.condition of
                Destroyed ->
                    ( current, currentSeed, handled ++ [ tower ] )

                Standing standing ->
                    case Tower.shooting tower.kind of
                        Nothing ->
                            ( current, currentSeed, handled ++ [ tower ] )

                        Just shooting ->
                            let
                                cooldown : Ticks
                                cooldown =
                                    Ticks.countDown standing.cooldown

                                waitOn : ( Battle, Random.Seed, List Tower )
                                waitOn =
                                    ( current, currentSeed, handled ++ [ { tower | condition = Standing { standing | cooldown = cooldown } } ] )
                            in
                            case
                                if Ticks.isZero cooldown then
                                    chooseTargets tower shooting.targeting current.units

                                else
                                    []
                            of
                                (first :: _) as targets ->
                                    let
                                        ( hitUnits, nextSeed ) =
                                            List.foldl
                                                (\target ( fieldUnits, seedSoFar ) ->
                                                    let
                                                        ( damage, seedAfter ) =
                                                            hitDamage shooting.damage target seedSoFar
                                                    in
                                                    ( List.map (damageIf target.id damage) fieldUnits, seedAfter )
                                                )
                                                ( current.units, currentSeed )
                                                targets
                                    in
                                    ( { current
                                        | units = hitUnits
                                        , shots = addShot { from = Board.tileCenter tower.tile, to = unitPosition first, ticksLeft = shotLifetimeTicks } current.shots
                                      }
                                    , nextSeed
                                    , handled ++ [ { tower | condition = Standing { standing | cooldown = cooldownAfterShot (Dict.values battle.towers) tower shooting.cooldownTicks } } ]
                                    )

                                [] ->
                                    waitOn
        )
        ( battle, startSeed, [] )
        battle.towers
        |> (\( fired, nextSeed, readied ) -> ( { fired | towers = towerMap readied }, nextSeed ))


{-| What one tower hit does to its target (see `Tower.Damage`). Only a
roll uses the seed.
-}
hitDamage : Tower.Damage -> Unit -> Random.Seed -> ( Int, Random.Seed )
hitDamage damage target currentSeed =
    case damage of
        Tower.Roll roll ->
            Random.step (Random.int roll.min roll.max) currentSeed

        Tower.Fixed amount ->
            ( amount, currentSeed )

        Tower.ShareOfMaxHp share ->
            ( ((Unit.stats target.kind).maxHp * share.percent + 99) // 100, currentSeed )


{-| A tower's targets, by its kind's `targeting` rule (see
`Tower.Targeting`): the nearest unit in range (`Nearest`, ties to the
lowest id), the one with the most HP left (`MostHp`, ties to the nearer,
then the lowest id), or every unit in range (`Everyone`, nearest first).
For the single-target rules, a unit in range whose kind taunts (the
shieldbearer) must be shot first: if there are any, the rule picks among
them only.
-}
chooseTargets : Tower -> Tower.Targeting -> List Unit -> List Unit
chooseTargets tower targeting candidates =
    let
        inRange : List Unit
        inRange =
            List.filter (isInRange tower) candidates

        choices : List Unit
        choices =
            case List.filter (\unit -> Unit.taunts unit.kind) inRange of
                [] ->
                    inRange

                (_ :: _) as taunting ->
                    taunting
    in
    case targeting of
        Tower.Nearest ->
            nearestTo tower choices |> Maybe.map List.singleton |> Maybe.withDefault []

        Tower.MostHp ->
            choices
                |> List.sortBy (\unit -> ( negate (Hp.left unit.hp), Length.inMeters (distanceFromTower tower unit), unit.id ))
                |> List.take 1

        Tower.Everyone ->
            inRange
                |> List.sortBy (\unit -> ( Length.inMeters (distanceFromTower tower unit), unit.id ))


{-| How long a tower waits after a shot: its `usual` cooldown, cut by the
biggest speed-up of any other standing spotter (the lookout tower) that
has it in range. 25% faster means 100/125 of the wait, rounded up, so
an archer tower's 40 ticks become 32. Speed-ups don't stack.
-}
cooldownAfterShot : List Tower -> Tower -> Ticks -> Ticks
cooldownAfterShot allTowers tower usual =
    case List.maximum (List.filterMap (\other -> speedUp other tower) allTowers) of
        Just percent ->
            Ticks.fromInt (max 1 ((Ticks.toInt usual * 100 + (100 + percent) - 1) // (100 + percent)))

        Nothing ->
            usual


{-| How much faster `spotter` makes `tower` fire, in percent: only if the
spotter is a standing spotter (the lookout), not the tower itself, and
has the tower within its range.
-}
speedUp : Tower -> Tower -> Maybe Int
speedUp spotter tower =
    case ( (Tower.stats spotter.kind).role, spotter.condition ) of
        ( Tower.Spots spotting, Standing _ ) ->
            if spotter.tile /= tower.tile && (Point2d.distanceFrom (Board.tileCenter spotter.tile) (Board.tileCenter tower.tile) |> Quantity.lessThanOrEqualTo (Tower.stats spotter.kind).range) then
                Just spotting.fasterPercent

            else
                Nothing

        ( Tower.Spots _, Destroyed ) ->
            Nothing

        ( Tower.Shoots _, Standing _ ) ->
            Nothing

        ( Tower.Shoots _, Destroyed ) ->
            Nothing


{-| The standing shooters that the lookout on this tile is speeding up
right now, by the same rule their cooldowns use. None if no standing
lookout is on the tile. Other lookouts in reach aren't listed, since they
never shoot. The HUD outlines these when the lookout is hovered.
-}
spedUpBy : Tile -> Game -> List Tower
spedUpBy tile game =
    let
        all : List Tower
        all =
            towers game

        shootsAndStands : Tower -> Bool
        shootsAndStands tower =
            Tower.shooting tower.kind /= Nothing && tower.condition /= Destroyed
    in
    case List.filter (\tower -> tower.tile == tile) all of
        spotter :: _ ->
            List.filter (\tower -> shootsAndStands tower && speedUp spotter tower /= Nothing) all

        [] ->
            []


isInRange : Tower -> Unit -> Bool
isInRange tower unit =
    not (Hp.isEmpty unit.hp) && (distanceFromTower tower unit |> Quantity.lessThanOrEqualTo (Tower.stats tower.kind).range)


distanceFromTower : Tower -> Unit -> Length
distanceFromTower tower unit =
    Point2d.distanceFrom (Board.tileCenter tower.tile) (unitPosition unit)


nearestTo : Tower -> List Unit -> Maybe Unit
nearestTo tower candidates =
    candidates
        |> List.sortBy (\unit -> ( Length.inMeters (distanceFromTower tower unit), unit.id ))
        |> List.head


damageIf : Int -> Int -> Unit -> Unit
damageIf id damage unit =
    if unit.id == id then
        { unit | hp = Hp.damage damage unit.hp }

    else
        unit


addShot : Shot -> List Shot -> List Shot
addShot shot live =
    List.drop (List.length live + 1 - maxShots) live ++ [ shot ]


removeDead : Battle -> Battle
removeDead battle =
    { battle | units = List.filter (\unit -> not (Hp.isEmpty unit.hp)) battle.units }

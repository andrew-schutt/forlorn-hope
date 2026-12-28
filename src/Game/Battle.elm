module Game.Battle exposing
    ( AbilityState(..)
    , Battle
    , BrokenGate
    , Defences
    , Gate
    , GateId
    , Hurry(..)
    , Order
    , Shell
    , Shot
    , ShotLook(..)
    , Tower
    , TowerCondition(..)
    , TowerId
    , Unit
    , UnitAction(..)
    , begin
    , commandCooldown
    , defences
    , defencesOf
    , isFieldClear
    , maxShots
    , maxUnitsOnField
    , newUnit
    , regroup
    , shotLifetime
    , spawnSpacing
    , spedUpBy
    , survivors
    , tick
    , unitPosition
    , useCommand
    )

{-| One wave's battle: the units on the field, the defences they walk past,
and what a tick does to them (`tick`). It knows nothing of money, waves to
come or who has won; that is `Game`, which runs it.

Read it from `tick`: each step there is a function from battle to battle,
defined below in the same order.

-}

import Dict exposing (Dict)
import Direction2d
import Duration exposing (Duration)
import Game.Armory as Armory exposing (Upgrades)
import Game.Board as Board exposing (Tile)
import Game.Clock as Clock
import Game.Command as Command exposing (Command)
import Game.Hp as Hp exposing (Hp)
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Ticks as Ticks exposing (Ticks)
import Game.Tower as Tower exposing (TowerKind)
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import LineSegment2d exposing (LineSegment2d)
import Point2d exposing (Point2d)
import Quantity
import Random


{-| The field during a wave. `cooldowns` are the commands used this wave
that can't be used again yet, each with the ticks left (never zero: a
command whose cooldown runs out leaves the list). `struckKeep` counts the
units that reached the keep, in this wave and those before it (they leave
the field, but no tower killed them; see `survivors`). `upgrades` are the
army's (`Game.Armory`): a unit entering the field gets its numbers by them.
`shells` are the mortars' shells in the air: unlike `shots`, which only show
hits already dealt, they have yet to land.
-}
type alias Battle =
    { upgrades : Upgrades
    , units : List Unit
    , waiting : List Order
    , nextUnitId : Int
    , towers : Dict Int Tower
    , gates : Dict Int Gate
    , broken : List BrokenGate
    , shots : List Shot
    , shells : List Shell
    , keepHp : Hp
    , struckKeep : Int
    , cooldowns : List ( Command, Ticks )
    }


{-| What carries over from one wave to the next: the part of a `Battle` that
outlives the wave. The field doesn't: during a break nothing is on it,
waiting or in the air.
-}
type alias Defences =
    { towers : Dict Int Tower
    , gates : Dict Int Gate
    , broken : List BrokenGate
    , keepHp : Hp
    , nextUnitId : Int
    , struckKeep : Int
    }


{-| A unit the player has paid for, assigned to a lane, not yet on the field.
-}
type alias Order =
    { kind : UnitKind
    , lane : Lane
    }


{-| A unit on the field. `stats` are its numbers, with the army's upgrades
counted when it entered the field: read them here, never from
`Unit.stats`, which knows no upgrades. `ability` is its kind's ability with its timer,
if the ability has one (see `AbilityState`). `hurry` is whether a rally
has it walking faster.
-}
type alias Unit =
    { id : Int
    , kind : UnitKind
    , stats : Unit.Stats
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
(`newUnit`), and keeps that case for life: only the timer changes.

-}
type AbilityState
    = NoTimedAbility
    | Shells Unit.Ranged Ticks
    | Heals Unit.Healing Ticks


{-| What a unit on the field is doing.

  - `Walking`: moving along its lane.
  - `Attacking { gate, cooldown }`: stopped in front of that gate, hitting it whenever `cooldown` (ticks) runs out.
  - `Sapping { tower, cooldown }`: a sapper stopped beside that tower (see `Lane.sapStop`), hitting it whenever `cooldown` runs
    out. Only sappers sap.

-}
type UnitAction
    = Walking
    | Attacking { gate : GateId, cooldown : Ticks }
    | Sapping { tower : TowerId, cooldown : Ticks }


{-| A defender's tower.
-}
type alias Tower =
    { id : TowerId
    , tile : Tile
    , kind : TowerKind
    , rank : Tower.Rank
    , condition : TowerCondition
    }


{-| Which tower: numbered in the level's order from 1, and a later wave's
towers after them. Only the game makes one, so a unit sapping a tower
holds the id of a tower the game made. The battle keeps towers in a map
by id, and a destroyed tower keeps its id.
-}
type TowerId
    = TowerId Int


{-| A standing tower has HP (up to its kind's `maxHp`) and a `cooldown`,
the ticks until it may fire again (0 = ready). A destroyed tower is rubble:
it has neither, so it can't fire and can't have HP below zero.
-}
type TowerCondition
    = Standing { hp : Hp, cooldown : Ticks }
    | Destroyed


{-| A gate still standing, with its HP (up to the HP the level gave it,
`Hp.most`). A gate whose HP reaches 0 is removed from the battle.
-}
type alias Gate =
    { id : GateId
    , tile : Tile
    , hp : Hp
    }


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


{-| A purely visual bolt from a tower to the unit it hit, or from a
catapult to the tower or gate it hit. The hit itself is instant; the bolt
just shows it for `ticksLeft` more ticks, drawn by its `look`.
-}
type alias Shot =
    { from : Point2d Meters WorldCoordinates
    , to : Point2d Meters WorldCoordinates
    , ticksLeft : Ticks
    , look : ShotLook
    }


{-| What a shot looks like: an arrow (or anything thrown), a cannon's ball,
a spark of lightning, or a shell bursting where it landed (`from` and `to`
are the same point).
-}
type ShotLook
    = Arrow
    | Ball
    | Spark
    | Burst


{-| A mortar's shell in the air: where it was fired from, where it will land
and when, and what it does there, to every unit within `radius`. `flight` is
how long it flies in all.
-}
type alias Shell =
    { from : Point2d Meters WorldCoordinates
    , at : Point2d Meters WorldCoordinates
    , left : Ticks
    , flight : Ticks
    , damage : Tower.Damage
    , radius : Length
    }


towerKey : TowerId -> Int
towerKey (TowerId key) =
    key


gateKey : GateId -> Int
gateKey (GateId key) =
    key


{-| How far the last unit on a lane must have walked before the next one
waiting for that lane may enter.
-}
spawnSpacing : Length
spawnSpacing =
    Length.meters 0.75


{-| How long a shot is shown. A cannon's ball goes through a whole column, so
it gets longer: at 8 ticks nobody saw it.
-}
shotLifetime : ShotLook -> Ticks
shotLifetime look =
    case look of
        Ball ->
            Ticks.fromInt 20

        Arrow ->
            Ticks.fromInt 8

        Spark ->
            Ticks.fromInt 8

        Burst ->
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



-- STARTING A WAVE


{-| A level's defences before the first wave: its towers, standing at full
HP and ready, its gates and its keep.
-}
defencesOf : Level -> Defences
defencesOf level =
    { towers = readyTowersFrom 1 (Level.towers level)
    , gates =
        Level.gates level
            |> List.indexedMap (\index site -> ( index + 1, { id = GateId (index + 1), tile = site.tile, hp = Hp.full site.hp } ))
            |> Dict.fromList
    , broken = []
    , keepHp = Hp.full (Level.keepHp level)
    , nextUnitId = 0
    , struckKeep = 0
    }


{-| The towers at these sites, standing at full HP and ready, numbered
from `firstId` in the sites' order.
-}
readyTowersFrom : Int -> List Level.TowerSite -> Dict Int Tower
readyTowersFrom firstId sites =
    let
        ready : Int -> Level.TowerSite -> ( Int, Tower )
        ready index site =
            ( firstId + index
            , { id = TowerId (firstId + index)
              , tile = site.tile
              , kind = site.kind
              , rank = site.rank
              , condition = Standing { hp = Hp.full (Tower.maxHp site.rank site.kind), cooldown = Ticks.zero }
              }
            )
    in
    Dict.fromList (List.indexedMap ready sites)


{-| A wave as it starts: these orders waiting to enter an empty field, and
every command ready.
-}
begin : Upgrades -> List Order -> Defences -> Battle
begin upgrades orders given =
    { upgrades = upgrades
    , units = []
    , waiting = orders
    , nextUnitId = given.nextUnitId
    , towers = given.towers
    , gates = given.gates
    , broken = given.broken
    , shots = []
    , shells = []
    , keepHp = given.keepHp
    , struckKeep = given.struckKeep
    , cooldowns = []
    }


{-| A battle's defences as they stand now.
-}
defences : Battle -> Defences
defences battle =
    { towers = battle.towers
    , gates = battle.gates
    , broken = battle.broken
    , keepHp = battle.keepHp
    , nextUnitId = battle.nextUnitId
    , struckKeep = battle.struckKeep
    }


{-| The defences for the next wave: every standing tower keeps its HP and is
ready to fire, rubble stays rubble, and towers at the `arriving` sites join,
standing at full HP and ready. The gates still standing and the keep's HP
stay as they are.
-}
regroup : List Level.TowerSite -> Battle -> Defences
regroup arriving battle =
    let
        ready : Tower -> Tower
        ready tower =
            case tower.condition of
                Standing standing ->
                    { tower | condition = Standing { standing | cooldown = Ticks.zero } }

                Destroyed ->
                    tower

        carried : Defences
        carried =
            defences battle

        -- New towers are numbered after every tower so far.
        nextTowerId : Int
        nextTowerId =
            1 + Maybe.withDefault 0 (List.maximum (Dict.keys battle.towers))
    in
    { carried
        | towers =
            Dict.union
                (Dict.map (\_ tower -> ready tower) battle.towers)
                (readyTowersFrom nextTowerId arriving)
    }


{-| A unit entering the field at the start of its lane, at full HP and with
its ability ready.
-}
newUnit : Upgrades -> Int -> Order -> Unit
newUnit upgrades id order =
    let
        stats : Unit.Stats
        stats =
            Armory.stats upgrades order.kind
    in
    { id = id
    , kind = order.kind
    , stats = stats
    , lane = order.lane
    , progress = Quantity.zero
    , hp = Hp.full stats.maxHp
    , action = Walking
    , ability = abilityStateOf stats.ability
    , hurry = NotHurried
    }


{-| An ability as a unit enters the field: ready, if it has a timer.
-}
abilityStateOf : Unit.Ability -> AbilityState
abilityStateOf ability =
    case ability of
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



-- READING A BATTLE


{-| Where a unit stands.
-}
unitPosition : Unit -> Point2d Meters WorldCoordinates
unitPosition unit =
    Lane.pointAt unit.lane unit.progress


{-| Whether no unit is on the field or waiting to enter it.
-}
isFieldClear : Battle -> Bool
isFieldClear battle =
    List.isEmpty battle.units && List.isEmpty battle.waiting


{-| How many units entered the field, in this wave and those before it, and
weren't killed: those that struck the keep and those on the field now.
-}
survivors : Battle -> Int
survivors battle =
    battle.struckKeep + List.length battle.units


{-| The ticks until a command can be used again; zero when it is ready.
-}
commandCooldown : Command -> Battle -> Ticks
commandCooldown command battle =
    battle.cooldowns
        |> List.filter (\( used, _ ) -> used == command)
        |> List.head
        |> Maybe.map Tuple.second
        |> Maybe.withDefault Ticks.zero


{-| The standing shooters that the lookout on this tile is speeding up
right now, by the same rule their cooldowns use. None if no standing
lookout is on the tile. Other lookouts in reach aren't listed, since they
never shoot.
-}
spedUpBy : Tile -> List Tower -> List Tower
spedUpBy tile allTowers =
    let
        shootsAndStands : Tower -> Bool
        shootsAndStands tower =
            Tower.shooting tower.kind /= Nothing && tower.condition /= Destroyed
    in
    case List.filter (\tower -> tower.tile == tile) allTowers of
        spotter :: _ ->
            List.filter (\tower -> shootsAndStands tower && speedUp spotter tower /= Nothing) allTowers

        [] ->
            []



-- COMMANDS


{-| Use a command on a tile: start its cooldown and apply its effect around
the tile's center. `Game.command` decides whether it may be used.
-}
useCommand : Command -> Tile -> Battle -> Battle
useCommand command tile battle =
    let
        stats : Command.Stats
        stats =
            Command.stats command
    in
    applyEffect stats.effect
        (Board.tileCenter tile)
        { battle | cooldowns = ( command, stats.cooldownTicks ) :: battle.cooldowns }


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



-- A TICK


{-| One fixed tick (`Game.Clock.tickMs`) of the battle, on a level with these
tar pits, with this tower marked for the sappers, if one is. Only the
towers' damage rolls use the seed.
-}
tick : Level -> Maybe TowerId -> Random.Seed -> Battle -> ( Battle, Random.Seed )
tick level marked seed battle =
    battle
        |> coolCommands
        |> moveUnits marked (Level.tarPits level)
        |> attackGates
        |> sapTowers
        |> unitsReachKeep
        |> ageShots
        |> fireCatapults
        |> healUnits
        |> rebuildGates (Level.gateRepair level) battle.gates
        |> landShells seed
        |> fireTowers
        |> Tuple.mapFirst (removeDead >> spawnWaiting)


{-| One tick of every command's cooldown passes; a command that is ready
again leaves the list.
-}
coolCommands : Battle -> Battle
coolCommands battle =
    if List.isEmpty battle.cooldowns then
        battle

    else
        { battle
            | cooldowns =
                battle.cooldowns
                    |> List.map (Tuple.mapSecond Ticks.countDown)
                    |> List.filter (Tuple.second >> Ticks.isZero >> not)
        }



-- MOVING


tickDuration : Duration
tickDuration =
    Duration.milliseconds Clock.tickMs


moveUnits : Maybe TowerId -> List Tile -> Battle -> Battle
moveUnits marked tarPits battle =
    { battle | units = List.map (moveUnit marked tarPits battle >> easeHurry) battle.units }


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


{-| A walking unit moves on, but never past the next place it must stop: a
standing gate on its lane, or, for a sapper, a standing tower beside it.
On reaching one, the unit stops and starts attacking it. A unit whose gate
or tower has fallen walks on, and so does a sapper at work on one tower
when another ahead of it is marked.
-}
moveUnit : Maybe TowerId -> List Tile -> Battle -> Unit -> Unit
moveUnit marked tarPits battle unit =
    case unit.action of
        Attacking attack ->
            if Dict.member (gateKey attack.gate) battle.gates then
                unit

            else
                walk marked tarPits battle { unit | action = Walking }

        Sapping sap ->
            if not (isStanding sap.tower battle.towers) then
                walk marked tarPits battle { unit | action = Walking }

            else if List.any (\ahead -> ahead.tower /= sap.tower) (markedAhead marked battle unit) then
                walk marked tarPits battle { unit | action = Walking } |> stillWaiting sap.cooldown unit

            else
                unit

        Walking ->
            walk marked tarPits battle unit


{-| A sapper sent to another tower that it reaches from where it stands (one
across the road) goes on waiting for its next blow. Otherwise switching the
mark to and fro would land a blow with every switch.
-}
stillWaiting : Ticks -> Unit -> Unit -> Unit
stillWaiting cooldown before after =
    case after.action of
        Sapping sap ->
            if after.progress == before.progress then
                { after | action = Sapping { sap | cooldown = cooldown } }

            else
                after

        Attacking _ ->
            after

        Walking ->
            after


{-| The marked tower and where a unit on this lane would stop for it, if it
stands beside the lane, there or further on. At most one.
-}
markedAhead : Maybe TowerId -> Battle -> Unit -> List { tower : TowerId, stop : Length }
markedAhead marked battle unit =
    case marked of
        Just tower ->
            standingBeside battle unit
                |> List.filter (\beside -> beside.tower == tower)

        Nothing ->
            []


{-| Every standing tower beside a unit's lane, there or further on, and
where a sapper stops for it.
-}
standingBeside : Battle -> Unit -> List { tower : TowerId, stop : Length }
standingBeside battle unit =
    Dict.values battle.towers
        |> List.filter (\tower -> tower.condition /= Destroyed)
        |> List.filterMap (\tower -> Lane.sapStop unit.lane tower.tile |> Maybe.map (\stop -> { tower = tower.id, stop = stop }))
        |> List.filter (\{ stop } -> stop |> Quantity.greaterThanOrEqualTo unit.progress)


isStanding : TowerId -> Dict Int Tower -> Bool
isStanding id towerById =
    case Dict.get (towerKey id) towerById of
        Just tower ->
            tower.condition /= Destroyed

        Nothing ->
            False


{-| One tick's walk: the kind's speed for one tick, made faster by a
rally's hurry, and halved for a unit standing on a tar pit at the start of
the tick (`Lane.tileAt`). Always more than nothing, so tar never stops a
unit or turns it back.
-}
walk : Maybe TowerId -> List Tile -> Battle -> Unit -> Unit
walk marked tarPits battle unit =
    let
        kindStep : Length
        kindStep =
            unit.stats.speed |> Quantity.for tickDuration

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
                case Lane.tileAt unit.lane unit.progress of
                    Just tile ->
                        if List.member tile tarPits then
                            Quantity.half fullStep

                        else
                            fullStep

                    Nothing ->
                        fullStep

        moved : Length
        moved =
            unit.progress |> Quantity.plus walked |> Quantity.min (Lane.length unit.lane)
    in
    case nextStop marked battle unit of
        Just ( action, stop ) ->
            if moved |> Quantity.greaterThanOrEqualTo stop then
                { unit | progress = stop, action = action }

            else
                { unit | progress = moved }

        Nothing ->
            { unit | progress = moved }


{-| The nearest place ahead of (or exactly at) a unit where it must stop,
and what it does there: attack a standing gate on its lane, or, for a
sapper, sap a standing tower beside its lane: the marked one if it is still
ahead, otherwise the first.
-}
nextStop : Maybe TowerId -> Battle -> Unit -> Maybe ( UnitAction, Length )
nextStop marked battle unit =
    let
        gateStops : List ( UnitAction, Length )
        gateStops =
            Dict.values battle.gates
                |> List.filterMap (\gate -> Lane.gateStop unit.lane gate.tile |> Maybe.map (\stop -> ( Attacking { gate = gate.id, cooldown = Ticks.zero }, stop )))

        towerStops : List ( UnitAction, Length )
        towerStops =
            if Unit.saps unit.stats then
                (case markedAhead marked battle unit of
                    [] ->
                        standingBeside battle unit

                    (_ :: _) as onlyMarked ->
                        onlyMarked
                )
                    |> List.map (\{ tower, stop } -> ( Sapping { tower = tower, cooldown = Ticks.zero }, stop ))

            else
                []
    in
    (gateStops ++ towerStops)
        |> List.filter (\( _, stop ) -> stop |> Quantity.greaterThanOrEqualTo unit.progress)
        |> List.sortBy (\( _, stop ) -> Length.inMeters stop)
        |> List.head



-- STRIKING


{-| One tick of waiting to strike: when the cooldown runs out the blow lands
and the wait starts again at `usual`; otherwise it only gets shorter.
-}
strike : { cooldown : Ticks, usual : Ticks } -> { lands : Bool, cooldown : Ticks }
strike { cooldown, usual } =
    let
        left : Ticks
        left =
            Ticks.countDown cooldown
    in
    if Ticks.isZero left then
        { lands = True, cooldown = usual }

    else
        { lands = False, cooldown = left }


{-| Give every unit its turn: `turn` says what becomes of the unit and
what it hit, if anything. The hits come back in the units' order, to be
dealt once everyone has had their turn.
-}
everyUnit : (Unit -> ( Unit, Maybe hit )) -> Battle -> ( List Unit, List hit )
everyUnit turn battle =
    List.foldr
        (\unit ( units, hits ) ->
            case turn unit of
                ( after, Just hit ) ->
                    ( after :: units, hit :: hits )

                ( after, Nothing ) ->
                    ( after :: units, hits )
        )
        ( [], [] )
        battle.units


{-| Every unit at a standing gate counts down its cooldown and, when ready,
hits the gate for its kind's `gateDamage`. A gate whose HP reaches 0 is
removed; its attackers walk on next tick.
-}
attackGates : Battle -> Battle
attackGates battle =
    let
        attack : Unit -> ( Unit, Maybe ( GateId, Int ) )
        attack unit =
            case unit.action of
                Attacking { gate, cooldown } ->
                    if Dict.member (gateKey gate) battle.gates then
                        let
                            blow : { lands : Bool, cooldown : Ticks }
                            blow =
                                strike { cooldown = cooldown, usual = unit.stats.attackCooldownTicks }
                        in
                        ( { unit | action = Attacking { gate = gate, cooldown = blow.cooldown } }
                        , if blow.lands then
                            Just ( gate, unit.stats.gateDamage )

                          else
                            Nothing
                        )

                    else
                        ( unit, Nothing )

                Walking ->
                    ( unit, Nothing )

                Sapping _ ->
                    ( unit, Nothing )

        ( units, hits ) =
            everyUnit attack battle
    in
    { battle | units = units, gates = damageGates hits battle.gates }


{-| Every sapper at a standing tower counts down its cooldown and, when
ready, hits the tower for its kind's tower damage (`Unit.towerDamage`). A
tower whose HP runs out is destroyed (see `damageTowers`); its sappers walk
on next tick.
-}
sapTowers : Battle -> Battle
sapTowers battle =
    let
        sap : Unit -> ( Unit, Maybe ( TowerId, Int ) )
        sap unit =
            case unit.action of
                Sapping { tower, cooldown } ->
                    if isStanding tower battle.towers then
                        let
                            blow : { lands : Bool, cooldown : Ticks }
                            blow =
                                strike { cooldown = cooldown, usual = unit.stats.attackCooldownTicks }
                        in
                        ( { unit | action = Sapping { tower = tower, cooldown = blow.cooldown } }
                        , if blow.lands then
                            Just ( tower, Unit.towerDamage unit.stats )

                          else
                            Nothing
                        )

                    else
                        ( unit, Nothing )

                Walking ->
                    ( unit, Nothing )

                Attacking _ ->
                    ( unit, Nothing )

        ( units, hits ) =
            everyUnit sap battle
    in
    { battle | units = units, towers = damageTowers hits battle.towers }


{-| All the damage these hits deal to one target.
-}
damageTo : id -> List ( id, Int ) -> Int
damageTo id hits =
    hits |> List.filter (\( hit, _ ) -> hit == id) |> List.map Tuple.second |> List.sum


{-| Deal damage to gates: each `( gate, damage )` hits that gate. A gate
whose HP reaches 0 falls and is removed.
-}
damageGates : List ( GateId, Int ) -> Dict Int Gate -> Dict Int Gate
damageGates hits standing =
    if List.isEmpty hits then
        standing

    else
        standing
            |> Dict.map (\_ gate -> { gate | hp = Hp.damage (damageTo gate.id hits) gate.hp })
            |> Dict.filter (\_ gate -> not (Hp.isEmpty gate.hp))


{-| On a level whose gates are rebuilt, start the countdown of each gate
that fell this tick (one in `before` that no longer stands), move the others
on, and stand up again, at full HP, each gate whose time has come and whose
gateway is clear.
-}
rebuildGates : Level.GateRepair -> Dict Int Gate -> Battle -> Battle
rebuildGates repair before battle =
    case repair of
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
    case Lane.gateStop unit.lane tile of
        Just stop ->
            (unit.progress |> Quantity.greaterThan stop) && Lane.tileAt unit.lane unit.progress == Just tile

        Nothing ->
            False


{-| Deal damage to towers: each `( tower, damage )` hits that tower. A
standing tower whose HP reaches 0 is destroyed. A destroyed tower
stays destroyed: this is the only way the game's rules change a tower's
HP, and it can only lower it. (The test fixture `Game.setTowerHp` is not used
in play.)
-}
damageTowers : List ( TowerId, Int ) -> Dict Int Tower -> Dict Int Tower
damageTowers hits towerById =
    if List.isEmpty hits then
        towerById

    else
        Dict.map
            (\_ tower ->
                case tower.condition of
                    Standing standing ->
                        let
                            hp : Hp
                            hp =
                                Hp.damage (damageTo tower.id hits) standing.hp
                        in
                        if Hp.isEmpty hp then
                            { tower | condition = Destroyed }

                        else
                            { tower | condition = Standing { standing | hp = hp } }

                    Destroyed ->
                        tower
            )
            towerById


{-| Units at the end of their lane hit the keep for their `keepDamage` and
leave the field. Keep HP stops at zero.
-}
unitsReachKeep : Battle -> Battle
unitsReachKeep battle =
    let
        ( arrived, walking ) =
            List.partition (\unit -> unit.progress |> Quantity.greaterThanOrEqualTo (Lane.length unit.lane)) battle.units

        damage : Int
        damage =
            arrived |> List.map (\unit -> unit.stats.keepDamage) |> List.sum
    in
    { battle | units = walking, keepHp = Hp.damage damage battle.keepHp, struckKeep = battle.struckKeep + List.length arrived }



-- CATAPULTS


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
whether it is walking or stopped. With nothing in range it stays ready.
Each hit shows a bolt. Hits are dealt after every catapult has chosen its
target.
-}
fireCatapults : Battle -> Battle
fireCatapults battle =
    let
        fire : Unit -> ( Unit, Maybe CatapultHit )
        fire unit =
            case unit.ability of
                Shells ranged lastReload ->
                    let
                        reload : Ticks
                        reload =
                            Ticks.countDown lastReload

                        inSight : Maybe ( SiegeTarget, Point2d Meters WorldCoordinates )
                        inSight =
                            if Ticks.isZero reload then
                                siegeTarget ranged.range battle unit

                            else
                                Nothing
                    in
                    case inSight of
                        Just ( target, point ) ->
                            ( { unit | ability = Shells ranged ranged.cooldownTicks }
                            , Just { target = target, damage = ranged.damage, from = unitPosition unit, to = point }
                            )

                        Nothing ->
                            ( { unit | ability = Shells ranged reload }, Nothing )

                Heals _ _ ->
                    ( unit, Nothing )

                NoTimedAbility ->
                    ( unit, Nothing )

        ( units, hits ) =
            everyUnit fire battle

        onTower : CatapultHit -> Maybe ( TowerId, Int )
        onTower hit =
            case hit.target of
                TowerAt id ->
                    Just ( id, hit.damage )

                GateAt _ ->
                    Nothing

        onGate : CatapultHit -> Maybe ( GateId, Int )
        onGate hit =
            case hit.target of
                GateAt id ->
                    Just ( id, hit.damage )

                TowerAt _ ->
                    Nothing
    in
    { battle
        | units = units
        , towers = damageTowers (List.filterMap onTower hits) battle.towers
        , gates = damageGates (List.filterMap onGate hits) battle.gates
        , shots = List.foldl (\{ from, to } -> addShot Arrow from to) battle.shots hits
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



-- HEALING


{-| Every unit that heals (the war priest) counts down its cooldown and,
when it is ready and some other living unit within its reach is hurt,
heals every other living unit within reach by its amount, walking or
stopped. A priest never heals itself, heals from several priests add up,
and nobody goes above their own max HP. Who is in reach is worked out
from where everyone stands before any heal lands. With nobody near hurt,
a ready priest stays ready.
-}
healUnits : Battle -> Battle
healUnits battle =
    if List.any (\unit -> canHeal unit.ability) battle.units then
        healFrom battle

    else
        battle


canHeal : AbilityState -> Bool
canHeal ability =
    case ability of
        Heals _ _ ->
            True

        Shells _ _ ->
            False

        NoTimedAbility ->
            False


healFrom : Battle -> Battle
healFrom battle =
    let
        -- Each unit's position, worked out once: finding a point on a lane
        -- walks along it, too slow to repeat for every pair.
        located : List Located
        located =
            List.map (\unit -> { unit = unit, at = unitPosition unit }) battle.units

        tend : Located -> ( Located, Maybe ( Located, Unit.Healing ) )
        tend here =
            case here.unit.ability of
                Heals heal lastCooldown ->
                    let
                        cooldown : Ticks
                        cooldown =
                            Ticks.countDown lastCooldown

                        ready : Ticks -> Located
                        ready left =
                            withAbility (Heals heal left) here
                    in
                    if Ticks.isZero cooldown && List.any (\there -> not (Hp.isFull there.unit.hp) && reaches here heal there) located then
                        ( ready heal.cooldownTicks, Just ( here, heal ) )

                    else
                        ( ready cooldown, Nothing )

                Shells _ _ ->
                    ( here, Nothing )

                NoTimedAbility ->
                    ( here, Nothing )

        ( tended, given ) =
            List.unzip (List.map tend located)

        heals : List ( Located, Unit.Healing )
        heals =
            List.filterMap identity given

        healed : Located -> Unit
        healed ({ unit } as here) =
            case List.filter (\( healer, heal ) -> reaches healer heal here) heals of
                [] ->
                    unit

                (_ :: _) as received ->
                    { unit | hp = Hp.heal (List.sum (List.map (\( _, heal ) -> heal.amount) received)) unit.hp }
    in
    { battle | units = List.map healed tended }


{-| A unit and where it stands.
-}
type alias Located =
    { unit : Unit
    , at : Point2d Meters WorldCoordinates
    }


withAbility : AbilityState -> Located -> Located
withAbility ability ({ unit } as here) =
    { here | unit = { unit | ability = ability } }


{-| Whether a heal from the first unit reaches the second: another unit,
alive, within the heal's range.
-}
reaches : Located -> Unit.Healing -> Located -> Bool
reaches healer heal other =
    (other.unit.id /= healer.unit.id)
        && not (Hp.isEmpty other.unit.hp)
        && (Point2d.distanceFrom healer.at other.at |> Quantity.lessThanOrEqualTo heal.range)



-- TOWERS


{-| Every tower acts in turn (`fireTower`), in level order, each seeing the
damage dealt by the ones before.
-}
fireTowers : ( Battle, Random.Seed ) -> ( Battle, Random.Seed )
fireTowers ( battle, startSeed ) =
    -- Dict.foldl goes in key order: the towers' ids, the level's order.
    Dict.foldl (\_ tower ( current, seed ) -> fireTower tower seed current) ( battle, startSeed ) battle.towers


{-| A standing tower that shoots counts down its cooldown; when ready it
hits its targets, each for its kind's damage, with the shots `aimAt` gives
to show it, or lobs a shell that hits when it lands. A ready tower
with no target stays ready. Destroyed towers and spotters (the lookout) do
nothing here.
-}
fireTower : Tower -> Random.Seed -> Battle -> ( Battle, Random.Seed )
fireTower tower seed battle =
    case ( Tower.shooting tower.kind, tower.condition ) of
        ( Just shooting, Standing standing ) ->
            let
                cooldown : Ticks
                cooldown =
                    Ticks.countDown standing.cooldown

                waiting : Ticks -> Dict Int Tower
                waiting left =
                    Dict.insert (towerKey tower.id) { tower | condition = Standing { standing | cooldown = left } } battle.towers
            in
            if Ticks.isZero cooldown then
                let
                    -- A function, so that a tower with nobody to shoot doesn't work
                    -- out its reload in every tick.
                    fired : () -> Dict Int Tower
                    fired () =
                        waiting (cooldownAfterShot (Dict.values battle.towers) tower shooting.cooldownTicks)
                in
                case aimAt tower shooting.targeting battle.units of
                    Hits first others show ->
                        let
                            ( units, nextSeed ) =
                                List.foldl (hitUnit shooting.damage) ( battle.units, seed ) (first :: others)
                        in
                        ( { battle | units = units, towers = fired (), shots = List.foldl (\shot -> addShot shot.look shot.from shot.to) battle.shots show }
                        , nextSeed
                        )

                    Lobs lob target ->
                        let
                            from : Point2d Meters WorldCoordinates
                            from =
                                Board.tileCenter tower.tile
                        in
                        ( { battle
                            | towers = fired ()
                            , shells = battle.shells ++ [ { from = from, at = unitPosition target, left = lob.flightTicks, flight = lob.flightTicks, damage = shooting.damage, radius = lob.radius } ]
                          }
                        , seed
                        )

                    HoldsFire ->
                        if Ticks.isZero standing.cooldown then
                            -- Ready before and still ready: nothing to change.
                            ( battle, seed )

                        else
                            ( { battle | towers = waiting cooldown }, seed )

            else
                ( { battle | towers = waiting cooldown }, seed )

        ( Just _, Destroyed ) ->
            ( battle, seed )

        ( Nothing, _ ) ->
            ( battle, seed )


{-| One hit on one unit, among all the units on the field.
-}
hitUnit : Tower.Damage -> Unit -> ( List Unit, Random.Seed ) -> ( List Unit, Random.Seed )
hitUnit damage target ( units, seed ) =
    let
        ( amount, nextSeed ) =
            hitDamage damage target seed

        hurt : Unit -> Unit
        hurt unit =
            if unit.id == target.id then
                { unit | hp = Hp.damage amount unit.hp }

            else
                unit
    in
    ( List.map hurt units, nextSeed )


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
            ( (target.stats.maxHp * share.percent + 99) // 100, currentSeed )


{-| What a ready tower does this tick, as its kind's targeting says
(`Tower.Targeting`): hit units now (one at least, the first being the one
aimed at), with the shots that show it; lob a shell at where a unit stands;
or, with nobody to aim at, wait.
-}
type Aimed
    = Hits Unit (List Unit) (List { look : ShotLook, from : Point2d Meters WorldCoordinates, to : Point2d Meters WorldCoordinates })
    | Lobs { radius : Length, flightTicks : Ticks, blindSpot : Length } Unit
    | HoldsFire


{-| Only living units in range can be aimed at, and while any of them taunts
only those that do.
-}
aimAt : Tower -> Tower.Targeting -> List Unit -> Aimed
aimAt tower targeting units =
    let
        inRange : List Unit
        inRange =
            List.filter (isInRange tower) units

        tauntersFirst : List Unit -> List Unit
        tauntersFirst candidates =
            case List.filter (\unit -> Unit.taunts unit.stats) candidates of
                [] ->
                    candidates

                (_ :: _) as taunting ->
                    taunting

        from : Point2d Meters WorldCoordinates
        from =
            Board.tileCenter tower.tile

        -- Aim at the first of these.
        at : List Unit -> (Unit -> Aimed) -> Aimed
        at candidates aimed =
            case candidates of
                target :: _ ->
                    aimed target

                [] ->
                    HoldsFire

        arrowTo : Unit -> Aimed
        arrowTo target =
            Hits target [] [ { look = Arrow, from = from, to = unitPosition target } ]
    in
    case targeting of
        Tower.Nearest ->
            at (nearestFirst tower (tauntersFirst inRange)) arrowTo

        Tower.MostHp ->
            at (List.sortBy (\unit -> ( negate (Hp.left unit.hp), Length.inMeters (distanceFromTower tower unit), unit.id )) (tauntersFirst inRange)) arrowTo

        Tower.SpecialistsFirst ->
            at
                (nearestFirst tower (tauntersFirst inRange)
                    |> List.partition (\unit -> Unit.isSpecialist unit.stats)
                    |> (\( specialists, others ) -> specialists ++ others)
                )
                arrowTo

        Tower.Everyone ->
            case nearestFirst tower inRange of
                first :: others ->
                    Hits first others [ { look = Arrow, from = from, to = unitPosition first } ]

                [] ->
                    HoldsFire

        Tower.ThroughNearest { halfWidth } ->
            at (nearestFirst tower (tauntersFirst inRange)) <|
                \target ->
                    let
                        ball : LineSegment2d Meters WorldCoordinates
                        ball =
                            LineSegment2d.from from (farEnd (Tower.stats tower.kind).range from (unitPosition target))

                        inItsWay : Unit -> Bool
                        inItsWay unit =
                            unit.id /= target.id && (distanceFromSegment ball (unitPosition unit) |> Quantity.lessThanOrEqualTo halfWidth)
                    in
                    Hits target (List.filter inItsWay inRange) [ { look = Ball, from = from, to = LineSegment2d.endPoint ball } ]

        Tower.Lob lob ->
            at (nearestFirst tower (tauntersFirst (List.filter (\unit -> distanceFromTower tower unit |> Quantity.greaterThanOrEqualTo lob.blindSpot) inRange)))
                (Lobs lob)

        Tower.JumpingFromNearest { jumps, reach } ->
            at (nearestFirst tower (tauntersFirst inRange)) <|
                \target ->
                    let
                        path : List Unit
                        path =
                            jumpsFrom reach jumps target (List.filter (\unit -> unit.id /= target.id && not (Hp.isEmpty unit.hp)) units)

                        points : List (Point2d Meters WorldCoordinates)
                        points =
                            from :: unitPosition target :: List.map unitPosition path
                    in
                    Hits target path (List.map2 (\start end -> { look = Spark, from = start, to = end }) points (List.drop 1 points))


{-| The units a spark jumps to from this one: the nearest of the others
within reach, then the nearest to that, while jumps are left.
-}
jumpsFrom : Length -> Int -> Unit -> List Unit -> List Unit
jumpsFrom reach left last others =
    if left <= 0 then
        []

    else
        let
            away : Unit -> Length
            away unit =
                Point2d.distanceFrom (unitPosition last) (unitPosition unit)
        in
        case List.sortBy (\unit -> ( Length.inMeters (away unit), unit.id )) (List.filter (\unit -> away unit |> Quantity.lessThanOrEqualTo reach) others) of
            next :: _ ->
                next :: jumpsFrom reach (left - 1) next (List.filter (\unit -> unit.id /= next.id) others)

            [] ->
                []


{-| The point this far from the first, towards the second (the first itself
if they are the same).
-}
farEnd : Length -> Point2d Meters WorldCoordinates -> Point2d Meters WorldCoordinates -> Point2d Meters WorldCoordinates
farEnd range from towards =
    case Direction2d.from from towards of
        Just direction ->
            Point2d.translateIn direction range from

        Nothing ->
            from


distanceFromSegment : LineSegment2d Meters WorldCoordinates -> Point2d Meters WorldCoordinates -> Length
distanceFromSegment segment point =
    let
        start : { x : Float, y : Float }
        start =
            Point2d.toMeters (LineSegment2d.startPoint segment)

        end : { x : Float, y : Float }
        end =
            Point2d.toMeters (LineSegment2d.endPoint segment)

        lengthSquared : Float
        lengthSquared =
            (end.x - start.x) ^ 2 + (end.y - start.y) ^ 2

        -- How far along the segment the nearest point is, from 0 to 1.
        along : Float
        along =
            if lengthSquared == 0 then
                0

            else
                let
                    { x, y } =
                        Point2d.toMeters point
                in
                clamp 0 1 (((x - start.x) * (end.x - start.x) + (y - start.y) * (end.y - start.y)) / lengthSquared)
    in
    Point2d.distanceFrom point (LineSegment2d.interpolate segment along)


{-| Every shell in the air flies on; one whose flight is over bursts and
hits every living unit within its radius, whoever fired it and whether or
not that tower still stands.
-}
landShells : Random.Seed -> Battle -> ( Battle, Random.Seed )
landShells seed battle =
    let
        ( landing, flying ) =
            battle.shells
                |> List.map (\shell -> { shell | left = Ticks.countDown shell.left })
                |> List.partition (\shell -> Ticks.isZero shell.left)

        land : Shell -> ( Battle, Random.Seed ) -> ( Battle, Random.Seed )
        land shell ( current, currentSeed ) =
            let
                ( units, nextSeed ) =
                    current.units
                        |> List.filter (\unit -> not (Hp.isEmpty unit.hp) && (Point2d.distanceFrom shell.at (unitPosition unit) |> Quantity.lessThanOrEqualTo shell.radius))
                        |> List.foldl (hitUnit shell.damage) ( current.units, currentSeed )
            in
            ( { current | units = units, shots = addShot Burst shell.at shell.at current.shots }, nextSeed )
    in
    List.foldl land ( { battle | shells = flying }, seed ) landing


{-| Units by their distance from a tower, ties to the lowest id.
-}
nearestFirst : Tower -> List Unit -> List Unit
nearestFirst tower =
    List.sortBy (\unit -> ( Length.inMeters (distanceFromTower tower unit), unit.id ))


isInRange : Tower -> Unit -> Bool
isInRange tower unit =
    not (Hp.isEmpty unit.hp) && (distanceFromTower tower unit |> Quantity.lessThanOrEqualTo (Tower.stats tower.kind).range)


distanceFromTower : Tower -> Unit -> Length
distanceFromTower tower unit =
    Point2d.distanceFrom (Board.tileCenter tower.tile) (unitPosition unit)


{-| How long a tower waits after a shot: its `usual` cooldown, cut by its
rank and by the biggest speed-up of any other standing spotter (the lookout
tower) that has it in range, the two percentages added. 25% faster means
100/125 of the wait, rounded up, so an archer tower's 40 ticks become 32.
Spotters don't stack.
-}
cooldownAfterShot : List Tower -> Tower -> Ticks -> Ticks
cooldownAfterShot allTowers tower usual =
    let
        faster : Int
        faster =
            List.filterMap (\other -> speedUp other tower) allTowers
                |> List.foldl max 0
                |> (+) (100 + Tower.fasterPercent tower.rank)
    in
    Ticks.fromInt (max 1 ((Ticks.toInt usual * 100 + faster - 1) // faster))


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



-- BOLTS


{-| Show a new bolt, dropping the oldest if there would be more than
`maxShots`.
-}
addShot : ShotLook -> Point2d Meters WorldCoordinates -> Point2d Meters WorldCoordinates -> List Shot -> List Shot
addShot look from to live =
    List.drop (List.length live + 1 - maxShots) live ++ [ { from = from, to = to, ticksLeft = shotLifetime look, look = look } ]


ageShots : Battle -> Battle
ageShots battle =
    { battle
        | shots =
            battle.shots
                |> List.map (\shot -> { shot | ticksLeft = Ticks.countDown shot.ticksLeft })
                |> List.filter (\shot -> not (Ticks.isZero shot.ticksLeft))
    }



-- LEAVING AND ENTERING THE FIELD


removeDead : Battle -> Battle
removeDead battle =
    { battle | units = List.filter (\unit -> not (Hp.isEmpty unit.hp)) battle.units }


{-| Let waiting orders onto the field, in order, at most one per lane per
tick, only onto a lane whose last unit has walked `spawnSpacing`, and only
while fewer than `maxUnitsOnField` units are on the field.
-}
spawnWaiting : Battle -> Battle
spawnWaiting battle =
    let
        enterOrWait : Order -> Battle -> Battle
        enterOrWait order current =
            if isLaneClear order.lane current.units && List.length current.units < maxUnitsOnField then
                { current
                    | units = current.units ++ [ newUnit current.upgrades current.nextUnitId order ]
                    , nextUnitId = current.nextUnitId + 1
                }

            else
                { current | waiting = order :: current.waiting }
    in
    if List.isEmpty battle.waiting then
        battle

    else
        let
            entered : Battle
            entered =
                List.foldl enterOrWait { battle | waiting = [] } battle.waiting
        in
        { entered | waiting = List.reverse entered.waiting }


isLaneClear : Lane -> List Unit -> Bool
isLaneClear lane onField =
    List.all (\unit -> unit.lane /= lane || (unit.progress |> Quantity.greaterThanOrEqualTo spawnSpacing)) onField

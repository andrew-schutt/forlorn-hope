module Game exposing
    ( Game
    , Outcome(..)
    , Progress(..)
    , ReserveTarget(..)
    , Setup
    , Status(..)
    , UnitSetup
    , assaultUnderWay
    , brokenGates
    , budget
    , canAfford
    , canCharge
    , canCommand
    , canDeploy
    , canHold
    , canMark
    , charge
    , comingWave
    , command
    , commandCooldown
    , deploy
    , gates
    , hold
    , holdLeft
    , init
    , initWith
    , isHolding
    , isInAssault
    , keepHp
    , level
    , marching
    , markTower
    , markable
    , markedTower
    , mustered
    , open
    , queue
    , remaining
    , reserveAnswered
    , reserveTarget
    , restart
    , savings
    , seed
    , setTowerHp
    , shells
    , shots
    , spedUpBy
    , startAssault
    , status
    , steps
    , survivors
    , takeBack
    , towers
    , unitStats
    , unitUpgrades
    , units
    , waiting
    , wave
    , waveCount
    )

{-| A game: planning, assaults and breaks, the player's money and orders, and
who wins. Pure and deterministic, advanced one fixed tick at a time by
`steps`. What happens on the field during a tick is `Game.Battle`. Nothing
here knows about rendering or the browser.
-}

import Dict
import Game.Armory as Armory exposing (Upgrades)
import Game.Battle as Battle exposing (Battle, Order)
import Game.Board exposing (Tile)
import Game.Command as Command exposing (Command)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level, WaveNumber)
import Game.Ticks as Ticks exposing (Ticks)
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Length exposing (Length)
import Quantity
import Random


{-| A game in progress. It is opaque: other modules read it through the
functions below (`status`, `budget`, `units`, ...) and change it only through
the game's own rules (`deploy`, `takeBack`, `hold`, `open`, `charge`,
`markTower`, `command`, `startAssault`, `steps`, `restart`), so no module can build a state the rules can't reach.
-}
type Game
    = Game State


{-| `level` and `upgrades` (what the army is trained in) are fixed for the
whole game. `seed` is the simulation's own random
state; it is stepped explicitly, so the same seed and the same inputs always
give the same game. `bought` is every unit bought this game with the lane
it was sent to, in order, including units since killed or gone into the
keep (an order taken back leaves it). It is what the level's unit limits
count (`remaining`), across every wave, and what the defender's reserve
goes by (`readPlayer`). `held` are the entries that hold, each with
the units gathered there instead of in the phase's queue (see `hold`), and
`holdLeft` is how much longer units can be held in this wave. `marked` is
the tower the sappers go for, if the player chose one; it may have fallen
since (read it with `markedTower`).
-}
type alias State =
    { level : Level
    , upgrades : Upgrades
    , budget : Int
    , seed : Random.Seed
    , phase : Phase
    , bought : List Order
    , held : List HeldEntry
    , holdLeft : Ticks
    , marked : Maybe Battle.TowerId
    }


{-| A lane whose entry holds, and the units mustered there in the order they
were sent. A lane not in the list is open, so nobody can be mustered at an
open one.
-}
type alias HeldEntry =
    { lane : Lane, mustered : List Order }


{-| Where the siege stands (internal; read it with `status`).

  - `PlanningPhase orders`: before the first assault (wave 1); `orders`
    are deployments paid for but not yet on the field. Nothing moves.
  - `AssaultPhase wave battle`: wave `wave` (from 1) is under way and the
    simulation runs.
  - `RegroupPhase break`: the break before a later wave (see `Break`). The last wave's field cleared. Nothing moves.
  - `OverPhase outcome wave battle`: the game ended in wave `wave`;
    `battle` is frozen as it was on the last tick so it can still be
    shown.

The wave number lives in the phases that have one, so "planning, but
wave 2" can't be written: planning is always wave 1.

-}
type Phase
    = PlanningPhase (List Order)
    | AssaultPhase WaveNumber Battle
    | RegroupPhase Break
    | OverPhase Outcome WaveNumber Battle


{-| The break before wave `wave` (2 or later). `orders` are its units, paid
for; `defences` is what they will meet, its new towers included. `answered`
is where its reserve went up, if it had one; it is kept because orders for
the new wave can change which lane is busiest.
-}
type alias Break =
    { wave : WaveNumber
    , orders : List Order
    , defences : Battle.Defences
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
    the field or walking in, bolts in flight, a broken gate being
    rebuilt (so waiting with an empty field costs the open gate), or units
    held outside, who walk in when the time for holding is up.
  - `Stalled`: nothing can happen until the player acts: no units on the
    field, none walking in, and no bolts still in flight, in the last wave
    (before it, an empty field begins the break on the next tick). The game
    isn't lost, because there is money left to send more (otherwise the last
    tick would have declared defeat). Nothing moves until the player
    deploys again, restarts or leaves.

-}
type Progress
    = Running
    | Stalled


type Outcome
    = Victory
    | Defeat


{-| A new game on a level with an army that has no upgrades.

@test-helper: the player's games start through `initWith`.

-}
init : Level -> Random.Seed -> Game
init =
    initWith Armory.untrained


{-| A new game on a level, planning its first assault, with an army that
has these upgrades.
-}
initWith : Upgrades -> Level -> Random.Seed -> Game
initWith upgrades givenLevel givenSeed =
    Game
        { level = givenLevel
        , upgrades = upgrades
        , budget = Level.budget givenLevel
        , seed = givenSeed
        , phase = PlanningPhase []
        , bought = []
        , held = []
        , holdLeft = Level.holdLimit givenLevel
        , marked = Nothing
        }


{-| A fresh game on the same level with the same upgrades. Its seed is the old game's current seed,
so a replay gets different rolls but is still deterministic.
-}
restart : Game -> Game
restart (Game game) =
    initWith game.upgrades game.level game.seed



-- READING THE GAME


status : Game -> Status
status (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Planning

        RegroupPhase _ ->
            BetweenWaves

        AssaultPhase current battle ->
            Assault (progressOf game current battle)

        OverPhase outcome _ _ ->
            Over outcome


progressOf : State -> WaveNumber -> Battle -> Progress
progressOf game current battle =
    -- Before the last wave, an empty field with nobody mustered isn't
    -- stuck: the next tick begins the break. Nor is one with units mustered:
    -- they walk in when the time for holding is up.
    if Battle.isFieldClear battle && List.isEmpty battle.shots && List.isEmpty battle.shells && List.isEmpty battle.broken && Level.isLastWave current game.level && List.isEmpty (allMustered (Game game)) then
        Stalled

    else
        Running


{-| Whether an assault is under way: the only time anything moves, so the
only time pausing or changing speed means anything. Every status is named,
so a new one is a compile error here until it says whether it counts.
-}
isInAssault : Game -> Bool
isInAssault game =
    case status game of
        Assault _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Over _ ->
            False


{-| The level this game is played on.
-}
level : Game -> Level
level (Game game) =
    game.level


{-| A kind's numbers in this game, with the army's upgrades counted.
-}
unitStats : UnitKind -> Game -> Unit.Stats
unitStats kind (Game game) =
    Armory.stats game.upgrades kind


{-| The names of the upgrades a kind has in this game.
-}
unitUpgrades : UnitKind -> Game -> List String
unitUpgrades kind (Game game) =
    Armory.names game.upgrades kind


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

        RegroupPhase break ->
            break.wave

        OverPhase _ current _ ->
            current


{-| Between waves, the wave about to start: its budget is already added
and its towers already stand. Nothing at any other time.
-}
comingWave : Game -> Maybe Level.Wave
comingWave (Game game) =
    case game.phase of
        RegroupPhase break ->
            Level.laterWave break.wave game.level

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
        RegroupPhase break ->
            break.answered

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

        RegroupPhase break ->
            targetFrom break.wave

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
            List.length (List.filter (\order -> Lane.name order.lane == Lane.name lane) orders)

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


{-| What a victory now would leave unspent, which is what a level's goal and
best result count: the budget, and the cost of the orders still waiting
(they risked nothing), so a player who wins with orders queued isn't credited
with less than one who didn't. Money a wave never played would have brought
doesn't count: it was never the player's to save.
-}
savings : Game -> Int
savings (Game game) =
    game.budget
        + List.sum (List.map (\order -> (Armory.stats game.upgrades order.kind).cost) (waiting (Game game)))


{-| The simulation's current random state. The next level chosen starts
from it, so playing again rolls differently.
-}
seed : Game -> Random.Seed
seed (Game game) =
    game.seed


{-| The defences as they stand: the level's own while planning, then what
the battles have left of them.
-}
defences : Game -> Battle.Defences
defences (Game game) =
    case game.phase of
        PlanningPhase _ ->
            Battle.defencesOf game.level

        AssaultPhase _ battle ->
            Battle.defences battle

        RegroupPhase break ->
            break.defences

        OverPhase _ _ battle ->
            Battle.defences battle


{-| The keep's current HP: the level's starting value until the assault
begins, then the battle's.
-}
keepHp : Game -> Int
keepHp game =
    Hp.left (defences game).keepHp


{-| The defenders' towers, standing (with HP and cooldown) or destroyed:
the level's towers, standing at full HP and ready, while planning, then
the battle's.
-}
towers : Game -> List Battle.Tower
towers game =
    Dict.values (defences game).towers


{-| The gates that fell and are being rebuilt. Always none on a level whose
gates stay broken.
-}
brokenGates : Game -> List Battle.BrokenGate
brokenGates game =
    (defences game).broken


{-| The gates still standing: the level's gates at full HP while planning,
then the battle's.
-}
gates : Game -> List Battle.Gate
gates game =
    Dict.values (defences game).gates


{-| The standing shooters that the lookout on this tile is speeding up right
now (`Battle.spedUpBy`). The HUD outlines them when the lookout is hovered.
-}
spedUpBy : Tile -> Game -> List Battle.Tower
spedUpBy tile game =
    Battle.spedUpBy tile (towers game)


{-| Units on the field. None while planning.
-}
units : Game -> List Battle.Unit
units =
    fromBattle [] .units


{-| Live bolts. None while planning. After the end, the bolts of the last
tick are kept (the HUD chooses not to draw them).
-}
shots : Game -> List Battle.Shot
shots =
    fromBattle [] .shots


{-| Mortar shells in the air. None while planning.
-}
shells : Game -> List Battle.Shell
shells =
    fromBattle [] .shells


{-| How many units, over every wave so far, entered the field and weren't
killed: those that struck the keep (they leave the field, but no tower
killed them) and those on the field now. Units still waiting to enter
don't count: they risked nothing.
-}
survivors : Game -> Int
survivors game =
    fromBattle (defences game).struckKeep Battle.survivors game


{-| Something read from the battle, or `none` when there isn't one: while
planning and between waves.
-}
fromBattle : a -> (Battle -> a) -> Game -> a
fromBattle none read (Game game) =
    case game.phase of
        PlanningPhase _ ->
            none

        RegroupPhase _ ->
            none

        AssaultPhase _ battle ->
            read battle

        OverPhase _ _ battle ->
            read battle


{-| Orders paid for but not yet on the field: those walking in
(`marching`), then those mustered at the entries that hold.
-}
waiting : Game -> List Order
waiting (Game game) =
    queue (Game game) |> List.map .order


{-| The waiting orders with their places, which `takeBack` goes by, and
whether each is mustered at an entry that holds.
-}
queue : Game -> List { place : Int, order : Order, held : Bool }
queue game =
    List.map (Tuple.pair False) (marching game)
        ++ List.map (Tuple.pair True) (allMustered game)
        |> List.indexedMap (\place ( isHeld, order ) -> { place = place, order = order, held = isHeld })


{-| Orders that go in by themselves: while planning and between waves,
those the assault will start with, then whatever is still waiting for its
lane to clear.
-}
marching : Game -> List Order
marching (Game game) =
    case game.phase of
        PlanningPhase orders ->
            orders

        RegroupPhase break ->
            break.orders

        AssaultPhase _ battle ->
            battle.waiting

        OverPhase _ _ battle ->
            battle.waiting


{-| The orders gathered at a lane's entry, in the order they were sent,
until it charges.
-}
mustered : Lane -> Game -> List Order
mustered lane (Game game) =
    List.filter (\entry -> entry.lane == lane) game.held |> List.concatMap .mustered


{-| Everyone gathered at every entry that holds, road by road.
-}
allMustered : Game -> List Order
allMustered (Game game) =
    List.concatMap .mustered game.held


{-| Whether units sent to this lane gather at its entry (`hold`).
-}
isHolding : Lane -> Game -> Bool
isHolding lane (Game game) =
    List.any (\entry -> entry.lane == lane) game.held



-- PLAYING


{-| Whether the budget covers a unit of this kind.
-}
canAfford : UnitKind -> Game -> Bool
canAfford kind (Game game) =
    (Armory.stats game.upgrades kind).cost <= game.budget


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

        RegroupPhase _ ->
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
offer that unit, the player can't afford it, it is at the level's limit, the
lane is not part of the level, or the game is over.
-}
deploy : UnitKind -> Lane -> Game -> Game
deploy kind lane (Game game) =
    if canDeploy kind (Game game) && List.member lane (Level.lanes game.level) then
        let
            order : Order
            order =
                { kind = kind, lane = lane }

            paid : State
            paid =
                { game | budget = game.budget - (Armory.stats game.upgrades kind).cost, bought = game.bought ++ [ order ] }
        in
        if isHolding lane (Game game) then
            Game
                { paid
                    | held =
                        List.map
                            (\entry ->
                                if entry.lane == lane then
                                    { entry | mustered = entry.mustered ++ [ order ] }

                                else
                                    entry
                            )
                            game.held
                }

        else
            Game { paid | phase = changeQueue (\orders -> orders ++ [ order ]) game.phase }

    else
        Game game


{-| Change the orders not yet on the field, wherever the phase keeps them.
Once the game is over they stay as they are.
-}
changeQueue : (List Order -> List Order) -> Phase -> Phase
changeQueue change phase =
    case phase of
        PlanningPhase orders ->
            PlanningPhase (change orders)

        AssaultPhase current battle ->
            AssaultPhase current { battle | waiting = change battle.waiting }

        RegroupPhase break ->
            RegroupPhase { break | orders = change break.orders }

        OverPhase _ _ _ ->
            phase


{-| The standing tower the sappers have been told to attack.
-}
markedTower : Game -> Maybe Battle.Tower
markedTower (Game game) =
    towers (Game game)
        |> List.filter (\tower -> Just tower.id == game.marked && tower.condition /= Battle.Destroyed)
        |> List.head


{-| Whether the tower at this tile can be marked: it stands beside a road, where a sapper on
it could reach it, the level offers sappers, and the game isn't over.
-}
canMark : Tile -> Game -> Bool
canMark tile (Game game) =
    List.member Unit.Sapper (Level.units game.level)
        && not (isOver game.phase)
        && List.any (\tower -> tower.tile == tile && tower.condition /= Battle.Destroyed) (towers (Game game))
        && List.any (\lane -> Lane.sapStop lane tile /= Nothing) (Level.lanes game.level)


{-| The towers that can be marked (`canMark`), in the order an army meets
them: road by road, and along each. `number` tells several of a kind apart,
in that same order. A fallen tower keeps its number, so the others keep
theirs; the only one of its kind has none.
-}
markable : Game -> List { tower : Battle.Tower, number : Maybe Int }
markable game =
    let
        lanes : List Lane
        lanes =
            Level.lanes (level game)

        firstStop : Battle.Tower -> Maybe ( ( Int, Float ), Battle.Tower )
        firstStop tower =
            List.indexedMap (\index lane -> Lane.sapStop lane tower.tile |> Maybe.map (\stop -> ( ( index, Length.inMeters stop ), tower ))) lanes
                |> List.filterMap identity
                |> List.head

        met : List Battle.Tower
        met =
            List.filterMap firstStop (towers game)
                |> List.sortBy Tuple.first
                |> List.map Tuple.second

        numbered : Battle.Tower -> { tower : Battle.Tower, number : Maybe Int }
        numbered tower =
            let
                ofItsKind : List Battle.Tower
                ofItsKind =
                    List.filter (\other -> other.kind == tower.kind) met
            in
            { tower = tower
            , number =
                if List.length ofItsKind > 1 then
                    List.indexedMap Tuple.pair ofItsKind
                        |> List.filter (\( _, other ) -> other.id == tower.id)
                        |> List.head
                        |> Maybe.map (\( index, _ ) -> index + 1)

                else
                    Nothing
            }
    in
    List.map numbered met
        |> List.filter (\{ tower } -> canMark tower.tile game)


{-| Mark the tower at this tile for the sappers: each on a road beside it
walks past the other towers to attack it. Marking it again takes the mark
off. Does nothing unless `canMark`.
-}
markTower : Tile -> Game -> Game
markTower tile (Game game) =
    if canMark tile (Game game) then
        let
            chosen : Maybe Battle.TowerId
            chosen =
                towers (Game game) |> List.filter (\tower -> tower.tile == tile) |> List.head |> Maybe.map .id
        in
        Game
            { game
                | marked =
                    if game.marked == chosen then
                        Nothing

                    else
                        chosen
            }

    else
        Game game


{-| Whether entries can be told to hold: until the game is over, except in an
assault whose time for holding is up.
-}
canHold : Game -> Bool
canHold (Game game) =
    case game.phase of
        PlanningPhase _ ->
            True

        RegroupPhase _ ->
            True

        AssaultPhase _ _ ->
            not (Ticks.isZero game.holdLeft)

        OverPhase _ _ _ ->
            False


{-| How much longer units can be held outside in this wave. It runs down only
during the assault, while someone is held.
-}
holdLeft : Game -> Ticks
holdLeft (Game game) =
    game.holdLeft


{-| One tick of the time for holding, if anyone is mustered. When it is up,
every entry opens and everyone mustered joins the units walking in.
-}
passHoldingTime : State -> Battle -> ( State, Battle )
passHoldingTime game battle =
    let
        gathered : List Order
        gathered =
            allMustered (Game game)
    in
    if List.isEmpty gathered then
        ( game, battle )

    else
        let
            left : Ticks
            left =
                Ticks.countDown game.holdLeft
        in
        if Ticks.isZero left then
            ( { game | holdLeft = left, held = [] }, { battle | waiting = battle.waiting ++ gathered } )

        else
            ( { game | holdLeft = left }, battle )


{-| Tell a lane's entry to hold: units sent there gather instead of walking
in, those still outside now included (they were sent first, so they go
ahead of any already mustered). Does nothing for a lane the level doesn't
have, or unless `canHold`.
-}
hold : Lane -> Game -> Game
hold lane (Game game) =
    if not (List.member lane (Level.lanes game.level) && canHold (Game game)) then
        Game game

    else
        let
            ( staying, marchingOn ) =
                List.partition (\order -> order.lane == lane) (marching (Game game))
        in
        Game
            { game
                | held = List.filter (\entry -> entry.lane /= lane) game.held ++ [ { lane = lane, mustered = staying ++ mustered lane (Game game) } ]
                , phase = changeQueue (\_ -> marchingOn) game.phase
            }


{-| Tell a lane's entry to stop holding: whoever is mustered there walks in,
and so does whoever is sent next.
-}
open : Lane -> Game -> Game
open lane (Game game) =
    if isOver game.phase then
        Game game

    else
        release lane (List.filter (\entry -> entry.lane /= lane) game.held) game


{-| Whether `charge` would do anything: an assault is under way and units
are mustered at the lane's entry.
-}
canCharge : Lane -> Game -> Bool
canCharge lane game =
    isInAssault game && not (List.isEmpty (mustered lane game))


{-| Send in the units mustered at a lane's entry, in the order they were
sent there. The entry goes on holding, so the next group can gather while
this one walks in. Does nothing unless `canCharge`.
-}
charge : Lane -> Game -> Game
charge lane (Game game) =
    if canCharge lane (Game game) then
        release lane
            (List.map
                (\entry ->
                    if entry.lane == lane then
                        { entry | mustered = [] }

                    else
                        entry
                )
                game.held
            )
            game

    else
        Game game


{-| Send whoever is mustered at a lane's entry into the queue, after those
already walking in, and leave these as the entries that hold.
-}
release : Lane -> List HeldEntry -> State -> Game
release lane left game =
    Game { game | held = left, phase = changeQueue (\orders -> orders ++ mustered lane (Game game)) game.phase }


isOver : Phase -> Bool
isOver phase =
    case phase of
        OverPhase _ _ _ ->
            True

        PlanningPhase _ ->
            False

        AssaultPhase _ _ ->
            False

        RegroupPhase _ ->
            False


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
                && Ticks.isZero (Battle.commandCooldown given battle)
                && not (List.isEmpty battle.units)

        PlanningPhase _ ->
            False

        RegroupPhase _ ->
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
            Battle.commandCooldown given battle

        PlanningPhase _ ->
            Ticks.zero

        RegroupPhase _ ->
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
                Game
                    { game
                        | budget = game.budget - (Command.stats given).cost
                        , phase = AssaultPhase current (Battle.useCommand given tile battle)
                    }

            else
                Game game

        PlanningPhase _ ->
            Game game

        RegroupPhase _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


{-| Take back an order not yet on the field: the order at this place in
`waiting` leaves the queue, its cost comes back, and it no longer counts
against the level's limit. Does nothing unless the order at that place is
the one named (so a queue that moved on, as units entered the field,
can't lose the wrong order), or once the game is over.
-}
takeBack : Int -> Order -> Game -> Game
takeBack place named (Game game) =
    let
        isThere : Bool
        isThere =
            place >= 0 && List.head (List.drop place (waiting (Game game))) == Just named
    in
    case ( isThere, status (Game game) ) of
        ( True, Over _ ) ->
            Game game

        ( True, _ ) ->
            let
                -- `waiting` lists those walking in, then those mustered.
                walkingIn : Int
                walkingIn =
                    List.length (marching (Game game))

                without : Int -> List Order -> List Order
                without index orders =
                    List.take index orders ++ List.drop (index + 1) orders

                refunded : State
                refunded =
                    { game
                        | budget = game.budget + (Armory.stats game.upgrades named.kind).cost
                        , bought = removeLast named game.bought
                    }
            in
            if place < walkingIn then
                Game { refunded | phase = changeQueue (without place) game.phase }

            else
                Game { refunded | held = withoutMustered (place - walkingIn) game.held }

        ( False, _ ) ->
            Game game


{-| The entries that hold without the order at this place, counting through
them all.
-}
withoutMustered : Int -> List HeldEntry -> List HeldEntry
withoutMustered place entries =
    case entries of
        entry :: rest ->
            let
                here : Int
                here =
                    List.length entry.mustered
            in
            if place < here then
                { entry | mustered = List.take place entry.mustered ++ List.drop (place + 1) entry.mustered } :: rest

            else
                entry :: withoutMustered (place - here) rest

        [] ->
            []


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


{-| Start the assault being planned: the first, or, between waves, the next.
Does nothing while one is under way or once the game is over.
-}
startAssault : Game -> Game
startAssault (Game game) =
    case game.phase of
        PlanningPhase orders ->
            Game { game | phase = AssaultPhase Level.firstWave (Battle.begin game.upgrades orders (Battle.defencesOf game.level)) }

        RegroupPhase break ->
            Game { game | phase = AssaultPhase break.wave (Battle.begin game.upgrades break.orders break.defences) }

        AssaultPhase _ _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


{-| Run n fixed ticks (`Game.Clock.tickMs` each).
-}
steps : Int -> Game -> Game
steps n game =
    if n <= 0 then
        game

    else
        steps (n - 1) (step game)


step : Game -> Game
step (Game game) =
    case game.phase of
        AssaultPhase current battle ->
            case progressOf game current battle of
                Stalled ->
                    -- Time stands still until the player sends more:
                    -- cooldowns, reloads and the random state wait, so it
                    -- doesn't matter how many frames arrive meanwhile (the
                    -- frame-time readout asks for frames during a stall).
                    -- Only the outcome is decided.
                    Game { game | phase = decide game current battle }

                Running ->
                    let
                        ( timed, joined ) =
                            passHoldingTime game battle

                        ( next, nextSeed ) =
                            Battle.tick timed.level timed.marked timed.seed joined
                    in
                    case ( Battle.isFieldClear next && List.isEmpty (allMustered (Game timed)) && not (Hp.isEmpty next.keepHp), Level.waveAfter current timed.level ) of
                        ( True, Just ( number, nextWave ) ) ->
                            Game
                                { timed
                                    | seed = nextSeed
                                    , holdLeft = Level.holdLimit timed.level
                                    , budget = timed.budget + nextWave.budget
                                    , phase = RegroupPhase (breakBefore number nextWave timed next)
                                }

                        ( True, Nothing ) ->
                            Game { timed | seed = nextSeed, phase = decide timed current next }

                        ( False, _ ) ->
                            Game { timed | seed = nextSeed, phase = decide timed current next }

        PlanningPhase _ ->
            Game game

        RegroupPhase _ ->
            Game game

        OverPhase _ _ _ ->
            Game game


{-| Victory when the keep has no HP left. Defeat when nothing is left to
fight with: no units on the field, none waiting or mustered, and no unit the player may
still buy (every unit the level offers is too dear or at its limit).
Otherwise the assault goes on.
-}
decide : State -> WaveNumber -> Battle -> Phase
decide game current battle =
    if Hp.isEmpty battle.keepHp then
        OverPhase Victory current battle

    else if Battle.isFieldClear battle && List.isEmpty (allMustered (Game game)) && not (List.any (\kind -> canDeploy kind (Game game)) (Level.units game.level)) then
        OverPhase Defeat current battle

    else
        AssaultPhase current battle


{-| The break before a wave, after this battle: the wave's towers join the
defences, its reserve where `readPlayer` says.
-}
breakBefore : WaveNumber -> Level.Wave -> State -> Battle -> Break
breakBefore number nextWave game battle =
    let
        target : ReserveTarget
        target =
            readPlayer game.level game.bought

        answeredLanes : List Lane
        answeredLanes =
            case target of
                EveryLane ->
                    Level.lanes game.level

                Beside lane ->
                    [ lane ]
    in
    { wave = number
    , orders = []
    , defences = Battle.regroup (Level.arriving answeredLanes nextWave) battle
    , answered =
        if List.isEmpty nextWave.reserve then
            Nothing

        else
            Just target
    }



-- STARTING FROM A GIVEN BATTLEFIELD


{-| An assault already under way with an untrained army, described field by
field. Tests use it to
set up exact situations, such as one unit next to one tower.
-}
type alias Setup =
    { level : Level
    , seed : Random.Seed
    , budget : Int
    , keepHp : Int
    , units : List UnitSetup
    , waiting : List Order
    , shots : List Battle.Shot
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
    level doesn't offer, are dropped, and at most `Battle.maxUnitsOnField` units are kept (the first ones given);
  - units and orders past the level's limit for their kind are dropped
    (units count first, then orders), and the rest count as bought;
  - only the newest `Battle.maxShots` bolts are kept, each with 1 to
    `Battle.shotLifetime` ticks left; no shell is in the air.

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
                |> List.filterMap (\gate -> Lane.gateStop lane gate.tile)
                |> List.foldl Quantity.min (Lane.length lane)

        keptUnits : List UnitSetup
        keptUnits =
            given.units
                |> List.filter onLevel
                |> List.take Battle.maxUnitsOnField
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

        fieldUnits : List Battle.Unit
        fieldUnits =
            keptUnits
                |> List.indexedMap
                    (\index { kind, lane, progress, hp } ->
                        let
                            fresh : Battle.Unit
                            fresh =
                                Battle.newUnit Armory.untrained (index + 1) { kind = kind, lane = lane }
                        in
                        { fresh
                            | progress = Quantity.clamp Quantity.zero (furthestAllowed lane) progress
                            , hp = Hp.upTo fresh.stats.maxHp (max 1 hp)
                        }
                    )

        starting : Battle
        starting =
            Battle.begin Armory.untrained keptWaiting (Battle.defencesOf given.level)
    in
    Game
        { level = given.level
        , upgrades = Armory.untrained
        , budget = clamp 0 (Level.budget given.level) given.budget
        , seed = given.seed
        , phase =
            AssaultPhase Level.firstWave
                { starting
                    | units = fieldUnits
                    , nextUnitId = List.length fieldUnits + 1
                    , shots =
                        List.drop (List.length given.shots - Battle.maxShots) given.shots
                            |> List.map (\shot -> { shot | ticksLeft = Ticks.fromInt (clamp 1 (Ticks.toInt (Battle.shotLifetime shot.look)) (Ticks.toInt shot.ticksLeft)) })
                    , keepHp = Hp.upTo (Level.keepHp given.level) (max 1 given.keepHp)
                }
        , bought = List.map (\{ kind, lane } -> { kind = kind, lane = lane }) keptUnits ++ keptWaiting
        , held = []
        , holdLeft = Level.holdLimit given.level
        , marked = Nothing
        }


{-| Set the HP of the tower at a tile, during the assault. HP of 0 or less
destroys it; HP above its kind's maximum is kept at the maximum. A standing
tower keeps its cooldown (a destroyed one brought back starts ready). Does
nothing while planning or after the end, or if no tower stands at the tile.

Play never uses this: towers are damaged only by `Game.Battle`, which
never brings one back. It lets tests set up a damaged or destroyed tower
directly.

@test-helper: only tests use this so far.

-}
setTowerHp : Tile -> Int -> Game -> Game
setTowerHp tile hp (Game game) =
    let
        setOn : Battle.Tower -> Battle.Tower
        setOn tower =
            if tower.tile /= tile then
                tower

            else if hp <= 0 then
                { tower | condition = Battle.Destroyed }

            else
                let
                    clamped : Hp.Hp
                    clamped =
                        Hp.upTo (Tower.maxHp tower.rank tower.kind) hp
                in
                case tower.condition of
                    Battle.Standing standing ->
                        { tower | condition = Battle.Standing { standing | hp = clamped } }

                    Battle.Destroyed ->
                        { tower | condition = Battle.Standing { hp = clamped, cooldown = Ticks.zero } }
    in
    case game.phase of
        AssaultPhase current battle ->
            Game { game | phase = AssaultPhase current { battle | towers = Dict.map (\_ tower -> setOn tower) battle.towers } }

        PlanningPhase _ ->
            Game game

        RegroupPhase _ ->
            Game game

        OverPhase _ _ _ ->
            Game game

module Support.Invariants exposing
    ( Campaign, campaignFuzzer
    , firstProblem
    , reachesCombat
    , Action
    )

{-| The game's invariants, checked in every state of random games on any
level, for `Game.AllLevelsFuzzTest` and the weekly long run
(`tools/fuzz/`).

Each game trains the army at random (half the games not at all), buys a random army for every wave from the level's own units
and lanes, starts the wave and runs it for a set number of ticks, then
plays a few random actions (which may try units the level doesn't
offer). In some waves some entries hold their units and charge later. During each wave it uses a few commands at random tiles, offered
by the level or not. Every state the game passes through, one per tick or action, is
checked against the rules below, and so is every pair of states in a
row.

@docs Campaign, campaignFuzzer
@docs firstProblem
@docs reachesCombat

-}

import Dict exposing (Dict)
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Progress(..), Status(..))
import Game.Armory as Armory exposing (Upgrades)
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Command as Command exposing (Command)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Ticks as Ticks
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Length exposing (Length)
import Quantity
import Random
import Support.Armory exposing (upgradesFuzzer)
import Test
import Test.Distribution



-- GAMES


type Action
    = Deploy UnitKind Lane
    | Start
    | Tick Int
    | Use Command Tile
    | TakeBack Int
      -- Any order named at any place, so mismatches are tried too.
    | TakeBackNamed Int UnitKind Lane
    | Hold Lane
    | Open Lane
    | Charge Lane
    | Mark Tile


{-| One army per wave (bought, then the wave started and run long enough
to finish), with commands used during each wave, then a few random
actions. `commands` has one list per wave: each command is used after
waiting the ticks given since the last (the wave still runs
`ticksPerWave` in all, or longer if the waits add up to more).
`upgrades` is how the army is trained. `flanks` has one list per wave: the
entries that hold from before the wave starts, each with the ticks waited
(after the last) before it charges and opens. `marks` has the tower marked for
the sappers as each wave begins, if any.
-}
type alias Campaign =
    { upgrades : Upgrades
    , armies : List (List ( UnitKind, Lane ))
    , commands : List (List ( Int, Command, Tile ))
    , flanks : List (List ( Int, Lane ))
    , marks : List (Maybe Tile)
    , ticksPerWave : Int
    , afterwards : List Action
    }


{-| Random campaigns on a level, each wave run for `ticksPerWave` ticks.
-}
campaignFuzzer : Int -> Level -> Fuzzer Campaign
campaignFuzzer ticksPerWave level =
    let
        order : Fuzzer ( UnitKind, Lane )
        order =
            Fuzz.pair (Fuzz.oneOfValues (Level.units level)) (Fuzz.oneOfValues (Level.lanes level))

        -- From half to a few more than the units the level's whole
        -- budget buys, so most armies spend it all, some orders are
        -- refused, and some games stall with money left. (From none at
        -- all, the keep, a gate or a tower was damaged in only 8% of
        -- games on Two Roads; from half, 21%.)
        mostOrders : Int
        mostOrders =
            moneyOf level // cheapest level + 3

        -- Any tile on the board or one beyond its edge.
        tile : Fuzzer Tile
        tile =
            Fuzz.map2 Tile (Fuzz.intRange -1 (Level.size level).columns) (Fuzz.intRange -1 (Level.size level).rows)

        -- Every command, offered here or not, so refusals are tried too.
        use : Fuzzer ( Int, Command, Tile )
        use =
            Fuzz.map3 (\wait given at -> ( wait, given, at )) (Fuzz.intRange 0 400) (Fuzz.oneOfValues Command.all) tile

        action : Fuzzer Action
        action =
            Fuzz.oneOf
                [ Fuzz.map2 Deploy (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.constant Start
                , Fuzz.map Tick (Fuzz.intRange 0 300)
                , Fuzz.map2 Use (Fuzz.oneOfValues Command.all) tile
                , Fuzz.map TakeBack (Fuzz.intRange -1 30)
                , Fuzz.map3 TakeBackNamed (Fuzz.intRange -1 30) (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.map Hold (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.map Open (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.map Charge (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.map Mark aTower
                ]

        -- The tile of any tower the level ever has; (0, 0) if it has none.
        aTower : Fuzzer Tile
        aTower =
            Fuzz.oneOfValues ({ column = 0, row = 0 } :: List.map .tile (Level.towers level ++ List.concatMap Level.waveSites (Level.waves level)))

        flank : Fuzzer ( Int, Lane )
        flank =
            Fuzz.pair (Fuzz.intRange 0 600) (Fuzz.oneOfValues (Level.lanes level))

        waves : Int
        waves =
            1 + List.length (Level.waves level)
    in
    Fuzz.map6 (\upgrades armies commands flanks marks afterwards -> Campaign upgrades armies commands flanks marks ticksPerWave afterwards)
        (Fuzz.oneOf [ Fuzz.constant Armory.untrained, upgradesFuzzer ])
        (Fuzz.listOfLength waves (Fuzz.listOfLengthBetween (mostOrders // 2) mostOrders order))
        (Fuzz.listOfLength waves (Fuzz.listOfLengthBetween 0 4 use))
        (Fuzz.listOfLength waves (Fuzz.listOfLengthBetween 0 2 flank))
        (Fuzz.listOfLength waves (Fuzz.maybe aTower))
        (Fuzz.listOfLengthBetween 0 6 action)


actions : Campaign -> List Action
actions campaign =
    List.map4
        (\army uses flanks marked ->
            List.map Mark (List.filterMap identity [ marked ])
                ++ List.map (\( _, lane ) -> Hold lane) flanks
                ++ List.map (\( kind, lane ) -> Deploy kind lane) army
                ++ [ Start ]
                ++ List.concatMap (\( wait, given, at ) -> [ Tick wait, Use given at ]) uses
                ++ List.concatMap (\( wait, lane ) -> [ Tick wait, Charge lane, Tick 1, Open lane ]) flanks
                ++ [ Tick (max 0 (campaign.ticksPerWave - List.sum (List.map (\( wait, _, _ ) -> wait) uses ++ List.map (\( wait, _ ) -> wait + 1) flanks))) ]
        )
        campaign.armies
        (campaign.commands ++ List.repeat (List.length campaign.armies) [])
        (campaign.flanks ++ List.repeat (List.length campaign.armies) [])
        (campaign.marks ++ List.repeat (List.length campaign.armies) Nothing)
        |> List.concat
        |> (\played -> played ++ campaign.afterwards)


apply : Action -> Game -> Game
apply action game =
    case action of
        Deploy kind lane ->
            Game.deploy kind lane game

        Start ->
            Game.startAssault game

        Tick n ->
            Game.steps n game

        Use given at ->
            Game.command given at game

        TakeBack place ->
            takeBackAt place game

        TakeBackNamed place kind lane ->
            Game.takeBack place { kind = kind, lane = lane } game

        Hold lane ->
            Game.hold lane game

        Open lane ->
            Game.open lane game

        Charge lane ->
            Game.charge lane game

        Mark tile ->
            Game.markTower tile game


describe : Action -> String
describe action =
    case action of
        Deploy kind lane ->
            "deploy " ++ (Unit.stats kind).name ++ " on " ++ Lane.name lane

        Start ->
            "start"

        Tick n ->
            "tick " ++ String.fromInt n

        TakeBack place ->
            "take back order " ++ String.fromInt place

        TakeBackNamed place kind lane ->
            "take back " ++ (Unit.stats kind).name ++ " on " ++ Lane.name lane ++ " at " ++ String.fromInt place

        Hold lane ->
            "hold " ++ Lane.name lane

        Open lane ->
            "open " ++ Lane.name lane

        Charge lane ->
            "charge " ++ Lane.name lane

        Mark { column, row } ->
            "mark (" ++ String.fromInt column ++ ", " ++ String.fromInt row ++ ")"

        Use given { column, row } ->
            (Command.stats given).name ++ " at (" ++ String.fromInt column ++ ", " ++ String.fromInt row ++ ")"


{-| Take back whatever order is at that place in the queue, if any.
-}
takeBackAt : Int -> Game -> Game
takeBackAt place game =
    case List.head (List.drop place (Game.waiting game)) of
        Just order ->
            Game.takeBack place order game

        Nothing ->
            game


start : Level -> Campaign -> Game
start level campaign =
    Game.initWith campaign.upgrades level (Random.initialSeed 2026)


{-| Play the campaign, showing `look` every state the game passes through
next to the one before it (one per action or tick), and stop at the first
thing it finds. When nothing can happen until the player acts, the rest
of a `Tick n` runs as one jump: ticking it one at a time would only cost
time, and the jump is still checked.
-}
search : (Game -> Game -> Maybe String) -> Level -> Campaign -> Maybe String
search look level campaign =
    let
        visit : Game -> Game -> Result String Game
        visit before after =
            case look before after of
                Just found ->
                    Err found

                Nothing ->
                    Ok after

        ticks : Int -> Game -> Result String Game
        ticks n game =
            if n <= 0 then
                Ok game

            else if waitsForPlayer game then
                visit game (Game.steps n game)

            else
                -- A `case`, not `Result.andThen`, so Elm compiles this
                -- into a loop: 3000 nested calls overflow the stack.
                case visit game (Game.steps 1 game) of
                    Ok after ->
                        ticks (n - 1) after

                    Err found ->
                        Err found

        step : Action -> Game -> Result String Game
        step action game =
            case action of
                Tick n ->
                    ticks n game

                _ ->
                    visit game (apply action game)
    in
    case
        List.foldl
            (\( index, action ) played ->
                Result.andThen (step action >> Result.mapError (\found -> "action " ++ String.fromInt (index + 1) ++ " (" ++ describe action ++ "): " ++ found)) played
            )
            (Ok (start level campaign))
            (List.indexedMap Tuple.pair (actions campaign))
    of
        Err found ->
            Just found

        Ok _ ->
            Nothing



-- INVARIANTS


{-| The first rule broken, if any. Checking as the game is played (rather
than keeping every state) keeps memory flat.
-}
firstProblem : Level -> Campaign -> Maybe String
firstProblem level campaign =
    stateProblem level campaign.upgrades (start level campaign)
        |> orElse (\_ -> search (\before after -> stateProblem level campaign.upgrades after |> orElse (\_ -> pairProblem before after)) level campaign)


orElse : (() -> Maybe a) -> Maybe a -> Maybe a
orElse next first =
    case first of
        Just _ ->
            first

        Nothing ->
            next ()


{-| Rules about one state. Each is a description and whether it holds.
-}
stateProblem : Level -> Upgrades -> Game -> Maybe String
stateProblem level upgrades game =
    let
        units : List Battle.Unit
        units =
            Game.units game

        ordered : List UnitKind
        ordered =
            List.map .kind units ++ List.map .kind (Game.waiting game)

        costOf : UnitKind -> Int
        costOf kind =
            (Unit.stats kind).cost

        gateMaxHp : Battle.Gate -> Maybe Int
        gateMaxHp gate =
            Level.gates level |> List.filter (\site -> site.tile == gate.tile) |> List.head |> Maybe.map .hp
    in
    [ ( "the budget went negative", Game.budget game >= 0 )
    , ( "money was made: budget plus the cost of every unit on the field or waiting is more than the money of the waves begun"
      , Game.budget game + List.sum (List.map costOf ordered) <= moneyBegun game
      )
    , ( "a unit's numbers aren't its kind's as the army is trained"
      , List.all (\unit -> unit.stats == Armory.stats upgrades unit.kind) units
      )
    , ( "a unit's HP left 0 to its maximum, or its maximum isn't its trained kind's"
      , List.all (\unit -> Hp.left unit.hp >= 0 && Hp.left unit.hp <= Hp.most unit.hp && Hp.most unit.hp == (Armory.stats upgrades unit.kind).maxHp) units
      )
    , ( "a unit the level doesn't offer is on the field or waiting"
      , List.all (\kind -> List.member kind (Level.units level)) ordered
      )
    , ( "a unit is on a lane that isn't the level's"
      , List.all (\unit -> List.member unit.lane (Level.lanes level)) units
      )
    , ( "a unit is hurried by more than a command gives, for longer than one lasts, or for no time at all"
      , List.all (\unit -> hurryAllowed unit.hurry) units
      )
    , ( "a command's cooldown left is more than its own"
      , List.all (\given -> Ticks.toInt (Game.commandCooldown given game) <= Ticks.toInt (Command.stats given).cooldownTicks) Command.all
      )
    , ( "units are mustered at an entry that doesn't hold, or a mustered unit is missing from the waiting orders"
      , List.all (\lane -> Game.isHolding lane game || List.isEmpty (Game.mustered lane game)) (Level.lanes level)
            && (List.length (Game.waiting game) == List.length (Game.marching game) + List.sum (List.map (\lane -> List.length (Game.mustered lane game)) (Level.lanes level)))
      )
    , ( "units are held in an assault whose time for holding is up, or that time is more than the level's"
      , (not (Game.isInAssault game) || not (Ticks.isZero (Game.holdLeft game)) || List.all (\lane -> List.isEmpty (Game.mustered lane game)) (Level.lanes level))
            && Ticks.toInt (Game.holdLeft game)
            <= Ticks.toInt (Level.holdLimit level)
      )
    , ( "the game was lost with orders still waiting or mustered"
      , Game.status game /= Over Game.Defeat || List.isEmpty (Game.waiting game)
      )
    , ( "more units on the field than the cap", List.length units <= Battle.maxUnitsOnField )
    , ( "more units on the field than the money of the waves begun buys"
      , List.length units <= moneyBegun game // cheapest level
      )
    , ( "more of a kind on the field or waiting than the level's limit"
      , Level.units level
            |> List.all
                (\kind ->
                    case Level.unitLimit kind level of
                        Just most ->
                            List.length (List.filter ((==) kind) ordered) <= most

                        Nothing ->
                            True
                )
      )
    , ( "a standing tower's HP left 1 to its kind's maximum, or its cooldown went negative"
      , Game.towers game
            |> List.all
                (\tower ->
                    case tower.condition of
                        Battle.Standing { hp, cooldown } ->
                            Hp.left hp >= 1 && Hp.most hp == Tower.maxHp tower.rank tower.kind && Ticks.toInt cooldown >= 0

                        Battle.Destroyed ->
                            True
                )
      )
    , ( "a gate's HP left 1 to the HP the level gave it, or a gate stands where the level has none"
      , Game.gates game |> List.all (\gate -> Hp.left gate.hp >= 1 && Hp.left gate.hp <= Hp.most gate.hp && gateMaxHp gate == Just (Hp.most gate.hp))
      )
    , ( "the keep's HP left 0 to the level's", Game.keepHp game >= 0 && Game.keepHp game <= Level.keepHp level )
    , ( "more live bolts than the cap", List.length (Game.shots game) <= Battle.maxShots )
    , ( "a shell is in the air for longer than its flight, or there are more of them than mortars"
      , List.all (\shell -> Ticks.toInt shell.left >= 1 && Ticks.toInt shell.left <= Ticks.toInt shell.flight) (Game.shells game)
            && (List.length (Game.shells game) <= List.length (List.filter (\tower -> tower.kind == Tower.Mortar) (Game.towers game)))
      )
    , ( "the wave left 1 to the level's count", Game.wave game >= 1 && Game.wave game <= Game.waveCount game )
    , ( "a gate is both standing and broken, or a level whose gates stay broken is rebuilding one"
      , List.all (\broken -> List.all (\gate -> gate.id /= broken.gate.id) (Game.gates game)) (Game.brokenGates game)
            && (Level.gateRepair level /= Level.StaysBroken || List.isEmpty (Game.brokenGates game))
      )
    , ( "a unit is inside a standing gate or past the point where it stops at one, without having gone through"
      , Game.units game
            |> List.all
                (\unit ->
                    Game.gates game
                        |> List.all
                            (\gate ->
                                case Lane.gateStop unit.lane gate.tile of
                                    Just stop ->
                                        (unit.progress |> Quantity.lessThanOrEqualTo stop) || Lane.tileAt unit.lane unit.progress /= Just gate.tile

                                    Nothing ->
                                        True
                            )
                )
      )
    , ( "two towers share an id, or two gates do"
      , allDistinct (List.map .id (Game.towers game)) && allDistinct (List.map .id (Game.gates game))
      )
    , ( "a unit is sapping a tower the game doesn't have"
      , units
            |> List.all
                (\unit ->
                    case unit.action of
                        Battle.Sapping sap ->
                            List.any (\tower -> tower.id == sap.tower) (Game.towers game)

                        Battle.Walking ->
                            True

                        Battle.Attacking _ ->
                            True
                )
      )
    ]
        |> List.filter (\( _, holds ) -> not holds)
        |> List.head
        |> Maybe.map Tuple.first


{-| Rules about a state and the one after it.
-}
pairProblem : Game -> Game -> Maybe String
pairProblem before after =
    let
        progressBefore : Dict Int Length
        progressBefore =
            Game.units before |> List.map (\unit -> ( unit.id, unit.progress )) |> Dict.fromList
    in
    [ ( "a unit's progress along its lane went down"
      , Game.units after
            |> List.all
                (\later ->
                    case Dict.get later.id progressBefore of
                        Just earlier ->
                            later.progress |> Quantity.greaterThanOrEqualTo earlier

                        Nothing ->
                            True
                )
      )
    , ( "a destroyed tower stood again, or a standing tower gained HP", List.all (towerHeld (Game.towers before)) (Game.towers after) )
    , ( "a tower's id changed"
      , Game.towers after
            |> List.all (\later -> List.all (\earlier -> earlier.tile /= later.tile || earlier.id == later.id) (Game.towers before))
      )
    , ( "a gate gained HP, or a broken gate stood again before its time, below full HP, or on a level whose gates stay broken"
      , Game.gates after
            |> List.all
                (\later ->
                    List.any (\earlier -> earlier.tile == later.tile && Hp.left earlier.hp >= Hp.left later.hp) (Game.gates before)
                        || (Hp.left later.hp == Hp.most later.hp && List.any (\broken -> broken.gate.id == later.id && Ticks.toInt broken.left <= 1) (Game.brokenGates before))
                )
      )
    , ( "a wave ended with units still mustered", Game.wave after == Game.wave before || List.isEmpty (Game.waiting before) || List.length (Game.waiting before) == List.length (Game.marching before) )
    , ( "a mustered unit entered the field without a charge: the field gained a unit nobody had queued", List.length (Game.units after) <= List.length (Game.units before) + List.length (Game.marching before) )
    , ( "a mustered unit entered the field without a charge: a road gained a unit of a kind that nobody there had queued"
      , Game.units after
            |> List.all
                (\unit ->
                    let
                        same : { a | kind : UnitKind, lane : Lane } -> Bool
                        same other =
                            other.kind == unit.kind && other.lane == unit.lane
                    in
                    List.any (\earlier -> earlier.id == unit.id) (Game.units before) || List.any same (Game.marching before)
                )
      )
    , ( "the keep healed", Game.keepHp after <= Game.keepHp before )
    , ( "the wave went back", Game.wave after >= Game.wave before )
    , ( "a new wave's towers aren't the level's for that wave, with the reserve where the HUD said it was heading", Game.wave after == Game.wave before || newTowersFit before after )
    , ( "a finished game changed", not (isOver before) || after == before )
    ]
        |> List.filter (\( _, holds ) -> not holds)
        |> List.head
        |> Maybe.map Tuple.first


{-| When a break begins, the towers that joined are the wave's own and its
reserve on its tiles for the target the HUD showed on the tick before: one
lane, or every lane. With no reserve, nothing was answered.
-}
newTowersFit : Game -> Game -> Bool
newTowersFit before after =
    let
        joined : List Level.TowerSite
        joined =
            Game.towers after
                |> List.drop (List.length (Game.towers before))
                |> List.map (\tower -> { tile = tower.tile, kind = tower.kind, rank = tower.rank })

        sites : List String -> Level.ReserveTower -> List Level.TowerSite
        sites roads tower =
            List.filter (\( road, _ ) -> List.member road roads) tower.tiles
                |> List.map (\( _, tile ) -> { tile = tile, kind = tower.kind, rank = tower.rank })
    in
    case ( Game.comingWave after, Game.reserveAnswered after ) of
        ( Just coming, Just target ) ->
            let
                roads : List String
                roads =
                    case target of
                        Game.EveryLane ->
                            List.map Lane.name (Level.lanes (Game.level after))

                        Game.Beside lane ->
                            [ Lane.name lane ]
            in
            not (List.isEmpty coming.reserve)
                && (Game.reserveTarget before == Just target)
                && (joined == coming.towers ++ List.concatMap (sites roads) coming.reserve)

        ( Just coming, Nothing ) ->
            List.isEmpty coming.reserve && joined == coming.towers

        ( Nothing, _ ) ->
            False


{-| No two items are equal. (Ids can't be sorted or put in a set, so
this compares each pair.)
-}
allDistinct : List a -> Bool
allDistinct items =
    case items of
        first :: rest ->
            not (List.member first rest) && allDistinct rest

        [] ->
            True


towerHeld : List Battle.Tower -> Battle.Tower -> Bool
towerHeld earlierTowers later =
    case ( List.filter (\earlier -> earlier.tile == later.tile) earlierTowers, later.condition ) of
        ( { condition } :: _, Battle.Standing now ) ->
            case condition of
                Battle.Standing earlier ->
                    Hp.left now.hp <= Hp.left earlier.hp

                Battle.Destroyed ->
                    False

        _ ->
            True


{-| Nothing can happen until the player acts: planning, a break between
waves, an assault stalled with budget left but nothing on the field, or a
finished game.
-}
waitsForPlayer : Game -> Bool
waitsForPlayer game =
    case Game.status game of
        Assault Stalled ->
            True

        Assault Running ->
            False

        Planning ->
            True

        BetweenWaves ->
            True

        Over _ ->
            True


{-| A hurry some command could give: as fast as one makes a unit, with
1 tick left up to as long as one lasts.
-}
hurryAllowed : Battle.Hurry -> Bool
hurryAllowed hurry =
    case hurry of
        Battle.NotHurried ->
            True

        Battle.Hurried { fasterPercent, ticksLeft } ->
            Command.all
                |> List.any
                    (\given ->
                        case (Command.stats given).effect of
                            Command.Hasten hasten ->
                                fasterPercent == hasten.fasterPercent && Ticks.toInt ticksLeft >= 1 && Ticks.toInt ticksLeft <= Ticks.toInt hasten.durationTicks
                    )


isOver : Game -> Bool
isOver game =
    case Game.status game of
        Over _ ->
            True

        _ ->
            False


{-| The level's budget plus the budgets of every wave begun so far.
-}
moneyBegun : Game -> Int
moneyBegun game =
    Level.budget (Game.level game)
        + List.sum (List.map .budget (List.take (Game.wave game - 1) (Level.waves (Game.level game))))


{-| The level's budget plus every wave's.
-}
moneyOf : Level -> Int
moneyOf level =
    Level.budget level + List.sum (List.map .budget (Level.waves level))


cheapest : Level -> Int
cheapest level =
    Level.units level |> List.map (\kind -> (Unit.stats kind).cost) |> List.minimum |> Maybe.withDefault 1



-- COMBAT


{-| So the invariants are really exercised on every level: a tower hurts
a unit, the attackers damage the defence, and the game ends.

The floors sit far under the measured rates (2026-12-12, 100 games a
level: a unit hurt in 100% on every level; the defence damaged in 21% on
Two Roads, 38% on The Long Way, 41% on Kill Zone, 50% on Drawing Fire
and 91-100% elsewhere; the game ending in 70-100%). elm-test only
accepts a floor once it is all but certain (one false pass in a billion),
so a floor near the real rate makes it play thousands of games.

-}
reachesCombat : Level -> Test.Distribution Campaign
reachesCombat level =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 50, "a tower hurts a unit", unitHurt level )
        , ( Test.Distribution.atLeast 2, "the keep, a gate or a tower is damaged", defenceDamaged level )
        , ( Test.Distribution.atLeast 20, "the game ends", seen isOver level )
        ]


{-| At some tick a unit on the field has less than its maximum HP.
Only the defence takes units' HP (a priest may heal it back later, so
the final state isn't enough).
-}
unitHurt : Level -> Campaign -> Bool
unitHurt =
    seen (Game.units >> List.any (\unit -> not (Hp.isFull unit.hp)))


{-| At some tick the keep, a gate or a tower has less HP than it started
with, or a gate or tower is gone.
-}
defenceDamaged : Level -> Campaign -> Bool
defenceDamaged level campaign =
    let
        towerHurt : Battle.Tower -> Bool
        towerHurt tower =
            case tower.condition of
                Battle.Standing { hp } ->
                    not (Hp.isFull hp)

                Battle.Destroyed ->
                    True
    in
    seen
        (\game ->
            (Game.keepHp game < Level.keepHp level)
                || List.any towerHurt (Game.towers game)
                || (List.length (Game.gates game) < List.length (Level.gates level))
                || List.any (\gate -> Hp.left gate.hp < Hp.most gate.hp) (Game.gates game)
        )
        level
        campaign


{-| Whether some state of the game passes the test. Stops looking at the
first that does.
-}
seen : (Game -> Bool) -> Level -> Campaign -> Bool
seen isIt level campaign =
    search
        (\_ after ->
            if isIt after then
                Just "seen"

            else
                Nothing
        )
        level
        campaign
        /= Nothing

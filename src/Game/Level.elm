module Game.Level exposing
    ( Checked
    , Definition
    , GateRepair(..)
    , GateSite
    , Goals
    , Keep
    , Level
    , Problem(..)
    , ReserveTower
    , TowerSite
    , UnitLimits
    , Wave
    , WaveNumber
    , arriving
    , briefing
    , budget
    , builtIn
    , commands
    , definition
    , describeProblem
    , fewestToRead
    , firstLane
    , firstUnit
    , firstWave
    , firstWaveOf
    , fromDefinition
    , gateDescription
    , gateRepair
    , gates
    , goals
    , holdLimit
    , isLastWave
    , keep
    , keepHp
    , keepTiles
    , keepTowers
    , laneAt
    , lanes
    , laterWave
    , name
    , noLimits
    , ranks
    , reserveDescription
    , size
    , tarPitDescription
    , tarPits
    , towers
    , unitLimit
    , units
    , waveAfter
    , waveNumber
    , waveSites
    , waves
    , withBudget
    )

{-| What a level is: where the lanes run, where the keep stands, where the
defenders' towers are, and the rules a layout must keep. The built-in levels
themselves are in `Game.Levels`.

A `Level` is made by `fromDefinition`, which checks the layout, so the rest
of the game can trust any `Level` it is given. A `Definition` is the plain
data a level is written as. (`builtIn` is for `Game.Levels` alone, whose
levels a test checks.)

-}

import Game.Board as Board exposing (Tile)
import Game.Clock as Clock
import Game.Command exposing (Command)
import Game.Lane as Lane exposing (Lane)
import Game.Ticks exposing (Ticks)
import Game.Tower as Tower exposing (Rank, TowerKind)
import Game.Unit exposing (UnitKind(..))


{-| A level whose layout keeps the rules `fromDefinition` checks.
-}
type Level
    = Level Checked


{-| A `Definition` that passed the checks. The same fields, except that the
units and lanes are a first one and the rest, so a level with none can't
be written.
-}
type alias Checked =
    { name : String
    , briefing : String
    , units : ( UnitKind, List UnitKind )
    , size : Board.Size
    , lanes : ( Lane, List Lane )
    , keep : Keep
    , keepHp : Int
    , budget : Int
    , towers : List TowerSite
    , gates : List GateSite
    , holdLimit : Ticks
    , gateRepair : GateRepair
    , tarPits : List Tile
    , unitLimits : UnitLimits
    , waves : List Wave
    , commands : List Command
    , goals : Goals
    }


{-| A level written out as plain data. `name` and `briefing` (one line on
the level's threat, not its answer) are shown to the player. `units` are the kinds the
player may deploy on this level, in the order the HUD shows them.
`waves` are the assaults after the first, in order; most levels have none
(a single assault).
-}
type alias Definition =
    { name : String
    , briefing : String
    , units : List UnitKind
    , size : Board.Size
    , lanes : List Lane.Definition
    , keep : Keep
    , keepHp : Int
    , budget : Int
    , towers : List TowerSite
    , gates : List GateSite
    , holdLimit : Ticks
    , gateRepair : GateRepair
    , tarPits : List Tile
    , unitLimits : UnitLimits
    , waves : List Wave
    , commands : List Command
    , goals : Goals
    }


{-| What a player aims for beyond winning. Each reached in a victory pays
renown (`Game.Campaign`): at least this much budget left, or at least this
many units that survived. They may be reached in different victories.
-}
type alias Goals =
    { budgetLeft : Int
    , survivors : Int
    }


{-| The most units of each kind the player may use in one game on a
level, or `Nothing` where only the budget limits it. A field per kind, so
a kind can't be limited twice, and a new kind is a compile error in
`unitLimit` until it has a field. Most levels write
`{ noLimits | ram = Just 4 }`.
-}
type alias UnitLimits =
    { footman : Maybe Int
    , ram : Maybe Int
    , scout : Maybe Int
    , shieldbearer : Maybe Int
    , sapper : Maybe Int
    , catapult : Maybe Int
    , priest : Maybe Int
    }


{-| No unit kind limited: only the budget limits the army.
-}
noLimits : UnitLimits
noLimits =
    { footman = Nothing
    , ram = Nothing
    , scout = Nothing
    , shieldbearer = Nothing
    , sapper = Nothing
    , catapult = Nothing
    , priest = Nothing
    }


{-| An assault after the first. Before it starts, `towers` join the
defenders (on tiles no earlier tower used) and `budget` is added to what
the player has left. `reserve` are towers that join too, but where they
stand answers the player: beside the lane used most so far, or every
lane if too little was sent to tell (`Game.reserveTarget`). Most waves
have none.
-}
type alias Wave =
    { budget : Int
    , towers : List TowerSite
    , reserve : List ReserveTower
    }


{-| A tower the defender holds back until it sees which lane the player
uses most. `tiles` says where it goes for each lane, by the lane's name;
a valid level gives every lane exactly one. The kind is the same whichever
lane it answers, so the player can be told what is coming, only not where.
-}
type alias ReserveTower =
    { kind : TowerKind
    , rank : Rank
    , tiles : List ( String, Tile )
    }


{-| The keep is a rectangle of tiles, from its south-west to its north-east
corner tile (both included).
-}
type alias Keep =
    { southWest : Tile
    , northEast : Tile
    }


{-| A gate across a lane tile, and the HP it starts with. Units stop at a
gate and attack it; nobody passes until it falls.
-}
type alias GateSite =
    { tile : Tile
    , hp : Int
    }


{-| What becomes of this level's gates once they fall: they stay broken, or
the defenders rebuild each one, at full HP, this long after it fell. A gate
can't close on a unit in its gateway; it waits until the way is clear.
-}
type GateRepair
    = StaysBroken
    | RebuiltAfter Ticks


{-| One line for the HUD saying what this level's gates do.
-}
gateDescription : Level -> String
gateDescription (Level given) =
    "Stops units until it falls. Rams break it fastest."
        ++ (case given.gateRepair of
                StaysBroken ->
                    ""

                RebuiltAfter ticks ->
                    " Rebuilt " ++ String.fromInt (Clock.toSeconds ticks) ++ " s after it falls."
           )


{-| One line for the HUD saying where a wave's reserve goes.
-}
reserveDescription : String
reserveDescription =
    "Joins the next wave beside the road you used most, or every road after fewer than " ++ String.fromInt fewestToRead ++ " units."


{-| How many units the defender must have seen, on all lanes together, to
tell which lane the player means. With fewer, the reserve answers every
lane, so a lone decoy can't draw it away from the real assault.
-}
fewestToRead : Int
fewestToRead =
    10


{-| One line for the HUD saying what tar does.
-}
tarPitDescription : String
tarPitDescription =
    "Halves units' speed. Nothing can destroy it."


{-| Where a tower stands, what kind it is, and its rank.
-}
type alias TowerSite =
    { tile : Tile
    , kind : TowerKind
    , rank : Rank
    }


{-| Something wrong with a `Definition`. Lanes are named by their `name`,
towers by their tile.
-}
type Problem
    = BlankLevelName
    | NoUnits
    | UnitListedTwice UnitKind
    | CommandListedTwice Command
    | NoLanes
    | DuplicateLaneName String
    | BlankLaneName
    | LaneHasNoLegs String
    | LegShorterThanOneTile String
    | LaneDoesNotStartOnEdge String
    | LaneLeavesBoard String
    | LaneCrossesItself String
    | LaneEntersKeep String
    | LaneDoesNotReachKeep String
    | LanesShareTiles String String
    | KeepIsEmpty
    | KeepLeavesBoard
    | KeepHpBelowOne
    | NegativeBudget
    | TowerOffBoard Tile
    | TowerOnLane Tile
    | TowerOnKeep Tile
    | TowersShareTile Tile
    | GateOffLane Tile
    | GateTooCloseToSpawn Tile
    | GateOnCrossing Tile
    | GatesShareTile Tile
    | GateHpBelowOne Tile
    | TarPitOffLane Tile
    | TarPitsShareTile Tile
    | TarPitOnGate Tile
    | LimitForUnitNotOffered UnitKind
    | UnitLimitBelowOne UnitKind
    | NegativeWaveBudget Int
    | ReserveMissesLane String
    | ReserveListsLaneTwice String
    | ReserveForUnknownLane String
    | GoalBelowOne



-- CHECKING A DEFINITION


{-| Make a level from a definition, or list everything wrong with it. A
valid level has:

  - a name that isn't blank, and at least one unit to deploy, none listed
    twice;
  - at least one lane, and no two lanes with the same name or a blank name;
  - everything on its own board (`size`);
  - lanes that start on an edge of the board, stay on it, never cross
    themselves, never enter the keep, and end next to it, with at least one leg and every leg at least one tile long (a lane
    with no legs would be zero meters long, and its units would reach the
    keep before any tower could fire);
  - lanes that share a tile only where they cross at right angles, each
    walking straight through (not where either starts, ends or turns);
  - a keep that covers at least one tile, all on the board;
  - keep HP of at least 1 and a budget of at least 0;
  - towers on the board, off every lane, off the keep, one per tile,
    counting every wave's and every tile a reserve tower may take;
  - reserve towers with exactly one tile for each lane of the level;
  - gates on lane tiles, at least two tiles from their lane's spawn (a unit
    stopped at a gate on the next tile would stand within the spawn
    spacing and block the lane's spawn for good), never where two lanes
    cross, one per tile, each with at least 1 HP;
  - tar pits on lane tiles (a spawn tile is fine: it slows units but never
    stops them), one per tile, never under a gate;
  - unit limits only for units the level offers, each at least 1 (the
    record allows one limit per kind);
  - goals of at least 1, so winning alone never reaches one.

@test-helper: only tests use this so far.

-}
fromDefinition : Definition -> Result (List Problem) Level
fromDefinition given =
    case ( given.units, given.lanes, problems given ) of
        ( oneUnit :: otherUnits, oneLane :: otherLanes, [] ) ->
            Ok
                (Level
                    { name = given.name
                    , briefing = given.briefing
                    , units = ( oneUnit, otherUnits )
                    , size = given.size
                    , lanes = ( Lane.fromDefinition oneLane, List.map Lane.fromDefinition otherLanes )
                    , keep = given.keep
                    , keepHp = given.keepHp
                    , budget = given.budget
                    , towers = given.towers
                    , gates = given.gates
                    , holdLimit = given.holdLimit
                    , gateRepair = given.gateRepair
                    , tarPits = given.tarPits
                    , unitLimits = given.unitLimits
                    , waves = given.waves
                    , commands = given.commands
                    , goals = given.goals
                    }
                )

        ( _, _, (_ :: _) as found ) ->
            Err found

        -- With no problems found the level has units and lanes, since
        -- `problems` reports their absence; these name it anyway, so
        -- every case is spelled out (`NoCatchAllInGame`).
        ( [], _, [] ) ->
            Err [ NoUnits ]

        ( _, [], [] ) ->
            Err [ NoLanes ]


{-| A problem as a sentence, for a person fixing the level.

@test-helper: only tests use this so far.

-}
describeProblem : Problem -> String
describeProblem problem =
    let
        tileText : Tile -> String
        tileText { column, row } =
            "(" ++ String.fromInt column ++ ", " ++ String.fromInt row ++ ")"
    in
    case problem of
        BlankLevelName ->
            "The level has a blank name."

        NoUnits ->
            "The level offers no units to deploy."

        UnitListedTwice kind ->
            "The level lists " ++ (Game.Unit.stats kind).name ++ " more than once."

        CommandListedTwice given ->
            "The level offers " ++ (Game.Command.stats given).name ++ " more than once."

        NoLanes ->
            "The level has no lanes."

        DuplicateLaneName named ->
            "More than one lane is called " ++ named ++ "."

        BlankLaneName ->
            "A lane has a blank name."

        LaneHasNoLegs named ->
            "Lane " ++ named ++ " has no legs, so it would be zero meters long."

        LegShorterThanOneTile named ->
            "Lane " ++ named ++ " has a leg shorter than one tile."

        LaneDoesNotStartOnEdge named ->
            "Lane " ++ named ++ " doesn't start on an edge of the board."

        LaneLeavesBoard named ->
            "Lane " ++ named ++ " leaves the board."

        LaneCrossesItself named ->
            "Lane " ++ named ++ " crosses itself."

        LaneEntersKeep named ->
            "Lane " ++ named ++ " runs into the keep."

        LaneDoesNotReachKeep named ->
            "Lane " ++ named ++ " doesn't end next to the keep."

        LanesShareTiles first second ->
            "Lanes " ++ first ++ " and " ++ second ++ " share a tile other than by crossing straight over each other."

        KeepIsEmpty ->
            "The keep covers no tiles (are its corners the wrong way round?)."

        KeepLeavesBoard ->
            "The keep leaves the board."

        KeepHpBelowOne ->
            "The keep needs at least 1 HP."

        NegativeBudget ->
            "The budget can't be negative."

        TowerOffBoard tile ->
            "A tower at " ++ tileText tile ++ " is off the board."

        TowerOnLane tile ->
            "A tower at " ++ tileText tile ++ " stands on a lane."

        TowerOnKeep tile ->
            "A tower at " ++ tileText tile ++ " stands on the keep."

        TowersShareTile tile ->
            "More than one tower stands at " ++ tileText tile ++ "."

        GateOffLane tile ->
            "A gate at " ++ tileText tile ++ " isn't on a lane."

        GateTooCloseToSpawn tile ->
            "A gate at " ++ tileText tile ++ " is less than two tiles from its lane's spawn."

        GateOnCrossing tile ->
            "A gate at " ++ tileText tile ++ " stands where two lanes cross."

        GatesShareTile tile ->
            "More than one gate stands at " ++ tileText tile ++ "."

        GateHpBelowOne tile ->
            "A gate at " ++ tileText tile ++ " needs at least 1 HP."

        TarPitOffLane tile ->
            "A tar pit at " ++ tileText tile ++ " isn't on a lane."

        TarPitsShareTile tile ->
            "More than one tar pit lies at " ++ tileText tile ++ "."

        TarPitOnGate tile ->
            "A tar pit at " ++ tileText tile ++ " lies under a gate."

        LimitForUnitNotOffered kind ->
            "The level limits " ++ (Game.Unit.stats kind).name ++ ", which it doesn't offer."

        UnitLimitBelowOne kind ->
            "The level limits " ++ (Game.Unit.stats kind).name ++ " to fewer than 1; leave " ++ (Game.Unit.stats kind).name ++ " out of the units instead."

        NegativeWaveBudget wave ->
            "Wave " ++ String.fromInt wave ++ "'s budget can't be negative."

        ReserveMissesLane named ->
            "A reserve tower has no tile for lane " ++ named ++ "."

        ReserveListsLaneTwice named ->
            "A reserve tower has more than one tile for lane " ++ named ++ "."

        ReserveForUnknownLane named ->
            "A reserve tower has a tile for " ++ named ++ ", which isn't a lane of the level."

        GoalBelowOne ->
            "The level's goals must each ask for at least 1."


problems : Definition -> List Problem
problems given =
    let
        keepArea : List Tile
        keepArea =
            rectangle given.keep

        builtLanes : List Lane
        builtLanes =
            List.map Lane.fromDefinition given.lanes

        laneArea : List Tile
        laneArea =
            List.concatMap Lane.tiles builtLanes

        -- The first wave's towers and every later wave's, with every
        -- tile a reserve tower may take: one set of sites, so no tower
        -- can ever arrive on another's tile.
        allTowerSites : List TowerSite
        allTowerSites =
            given.towers ++ List.concatMap waveSites given.waves

        isOnBoard : Tile -> Bool
        isOnBoard =
            Board.contains given.size

        when : Bool -> Problem -> List Problem
        when condition problem =
            if condition then
                [ problem ]

            else
                []
    in
    List.concat
        [ when (String.isEmpty (String.trim given.name)) BlankLevelName
        , when (List.isEmpty given.units) NoUnits
        , List.map UnitListedTwice (duplicates given.units)
        , List.map CommandListedTwice (duplicates given.commands)
        , when (List.isEmpty given.lanes) NoLanes
        , List.map DuplicateLaneName (duplicates (List.map .name given.lanes))
        , List.concatMap (laneProblems given.size keepArea) builtLanes
        , sharedTiles builtLanes
        , when (List.isEmpty keepArea) KeepIsEmpty
        , when (not (List.all isOnBoard keepArea)) KeepLeavesBoard
        , when (given.keepHp < 1) KeepHpBelowOne
        , when (given.budget < 0) NegativeBudget
        , when (given.goals.budgetLeft < 1 || given.goals.survivors < 1) GoalBelowOne
        , List.indexedMap (\index wave -> when (wave.budget < 0) (NegativeWaveBudget (index + 2))) given.waves
            |> List.concat
        , List.concatMap (.reserve >> List.concatMap (reserveProblems (List.map .name given.lanes))) given.waves
        , allTowerSites
            |> List.concatMap
                (\site ->
                    List.concat
                        [ when (not (isOnBoard site.tile)) (TowerOffBoard site.tile)
                        , when (List.member site.tile laneArea) (TowerOnLane site.tile)
                        , when (List.member site.tile keepArea) (TowerOnKeep site.tile)
                        ]
                )
        , List.map TowersShareTile (duplicates (List.map .tile allTowerSites))
        , given.gates
            |> List.concatMap
                (\gate ->
                    let
                        onLane : Bool
                        onLane =
                            List.member gate.tile laneArea

                        farEnough : Bool
                        farEnough =
                            List.any (\lane -> List.member gate.tile (List.drop 2 (Lane.tiles lane))) builtLanes
                    in
                    List.concat
                        [ when (not onLane) (GateOffLane gate.tile)
                        , when (onLane && not farEnough) (GateTooCloseToSpawn gate.tile)
                        , when (List.length (List.filter (Lane.tiles >> List.member gate.tile) builtLanes) > 1) (GateOnCrossing gate.tile)
                        , when (gate.hp < 1) (GateHpBelowOne gate.tile)
                        ]
                )
        , List.map GatesShareTile (duplicates (List.map .tile given.gates))
        , given.tarPits
            |> List.concatMap
                (\tile ->
                    List.concat
                        [ when (not (List.member tile laneArea)) (TarPitOffLane tile)
                        , when (List.member tile (List.map .tile given.gates)) (TarPitOnGate tile)
                        ]
                )
        , List.map TarPitsShareTile (duplicates given.tarPits)
        , Game.Unit.all
            |> List.concatMap
                (\kind ->
                    case limitIn given.unitLimits kind of
                        Just most ->
                            List.concat
                                [ when (not (List.member kind given.units)) (LimitForUnitNotOffered kind)
                                , when (most < 1) (UnitLimitBelowOne kind)
                                ]

                        Nothing ->
                            []
                )
        ]


{-| What is wrong with a reserve tower's list of lanes, given the names of
the level's lanes.
-}
reserveProblems : List String -> ReserveTower -> List Problem
reserveProblems laneNames tower =
    let
        answered : List String
        answered =
            List.map Tuple.first tower.tiles
    in
    List.concat
        [ laneNames |> List.filter (\named -> not (List.member named answered)) |> List.map ReserveMissesLane
        , List.map ReserveListsLaneTwice (duplicates answered)
        , answered |> List.filter (\named -> not (List.member named laneNames)) |> List.map ReserveForUnknownLane
        ]


laneProblems : Board.Size -> List Tile -> Lane -> List Problem
laneProblems boardSize keepArea given =
    let
        lane : Lane.Definition
        lane =
            Lane.definition given

        tiles : List Tile
        tiles =
            Lane.tiles given

        endsNextToKeep : Bool
        endsNextToKeep =
            case List.reverse tiles of
                last :: _ ->
                    List.any (Board.isNeighbor last) keepArea

                [] ->
                    False

        when : Bool -> Problem -> List Problem
        when condition problem =
            if condition then
                [ problem ]

            else
                []
    in
    List.concat
        [ when (String.isEmpty (String.trim lane.name)) BlankLaneName
        , when (List.isEmpty lane.legs) (LaneHasNoLegs lane.name)
        , when (List.any (\( _, count ) -> count < 1) lane.legs) (LegShorterThanOneTile lane.name)
        , when (not (isOnEdge boardSize lane.start)) (LaneDoesNotStartOnEdge lane.name)
        , when (not (List.all (Board.contains boardSize) tiles)) (LaneLeavesBoard lane.name)
        , when (not (List.isEmpty (duplicates tiles))) (LaneCrossesItself lane.name)
        , when (List.any (\tile -> List.member tile keepArea) tiles) (LaneEntersKeep lane.name)
        , when (not endsNextToKeep) (LaneDoesNotReachKeep lane.name)
        ]


{-| Whether a tile lies along one of the board's four edges.
-}
isOnEdge : Board.Size -> Tile -> Bool
isOnEdge boardSize { column, row } =
    column == 0 || row == 0 || column == boardSize.columns - 1 || row == boardSize.rows - 1


{-| One problem for each pair of lanes that share a tile other than by
crossing straight over each other there.
-}
sharedTiles : List Lane -> List Problem
sharedTiles given =
    case given of
        first :: rest ->
            List.filterMap
                (\other ->
                    if List.any (\tile -> not (crossAt (Lane.tiles first) (Lane.tiles other) tile)) (tilesInBoth (Lane.tiles first) (Lane.tiles other)) then
                        Just (LanesShareTiles (Lane.name first) (Lane.name other))

                    else
                        Nothing
                )
                rest
                ++ sharedTiles rest

        [] ->
            []


tilesInBoth : List Tile -> List Tile -> List Tile
tilesInBoth one other =
    List.filter (\tile -> List.member tile other) one


{-| Whether two lanes, given as their tiles in walking order, cross at a
tile: both walk straight through it, one along its row and the other along
its column. Lanes that meet where either one starts, ends or turns don't
cross.
-}
crossAt : List Tile -> List Tile -> Tile -> Bool
crossAt one other tile =
    case ( axisThrough tile one, axisThrough tile other ) of
        ( Just AlongRow, Just AlongColumn ) ->
            True

        ( Just AlongColumn, Just AlongRow ) ->
            True

        ( Just AlongRow, Just AlongRow ) ->
            False

        ( Just AlongColumn, Just AlongColumn ) ->
            False

        ( Nothing, _ ) ->
            False

        ( _, Nothing ) ->
            False


type Axis
    = AlongRow
    | AlongColumn


{-| Which way a lane walks straight through a tile; Nothing if it starts,
ends or turns there, or never comes there.
-}
axisThrough : Tile -> List Tile -> Maybe Axis
axisThrough tile tiles =
    case tiles of
        before :: here :: after :: rest ->
            if here /= tile then
                axisThrough tile (here :: after :: rest)

            else if before.row == after.row then
                Just AlongRow

            else if before.column == after.column then
                Just AlongColumn

            else
                Nothing

        [ _, _ ] ->
            Nothing

        [ _ ] ->
            Nothing

        [] ->
            Nothing


{-| Each value that appears more than once, listed once, in order.
-}
duplicates : List a -> List a
duplicates items =
    List.foldl
        (\item ( seen, repeated ) ->
            if List.member item seen && not (List.member item repeated) then
                ( seen, repeated ++ [ item ] )

            else
                ( item :: seen, repeated )
        )
        ( [], [] )
        items
        |> Tuple.second


rectangle : Keep -> List Tile
rectangle corners =
    List.range corners.southWest.row corners.northEast.row
        |> List.concatMap
            (\row ->
                List.range corners.southWest.column corners.northEast.column
                    |> List.map (\column -> { column = column, row = row })
            )


{-| A built-in level, taken at its word instead of checked: a level written
in the code can't be rejected at run time, so a test checks each one in
`Game.Levels.all` against `fromDefinition`. Only `Game.Levels` may call this
(the `NoUncheckedLevel` review rule).
-}
builtIn : Checked -> Level
builtIn =
    Level



-- READING A LEVEL


{-| How long units can be held outside in each wave's assault, counted only
while someone is (`Game.holdLeft`).
-}
holdLimit : Level -> Ticks
holdLimit (Level given) =
    given.holdLimit


{-| @test-helper: only tests use this so far.
-}
definition : Level -> Definition
definition (Level given) =
    { name = given.name
    , briefing = given.briefing
    , units = toList given.units
    , size = given.size
    , lanes = List.map Lane.definition (toList given.lanes)
    , keep = given.keep
    , keepHp = given.keepHp
    , budget = given.budget
    , towers = given.towers
    , gates = given.gates
    , holdLimit = given.holdLimit
    , gateRepair = given.gateRepair
    , tarPits = given.tarPits
    , unitLimits = given.unitLimits
    , waves = given.waves
    , commands = given.commands
    , goals = given.goals
    }


toList : ( a, List a ) -> List a
toList ( first, rest ) =
    first :: rest


gateRepair : Level -> GateRepair
gateRepair (Level given) =
    given.gateRepair


name : Level -> String
name (Level given) =
    given.name


{-| One line on what the level's defences do: the threat, never the
answer (no unit is named; tests/Game/BriefingTest.elm).
-}
briefing : Level -> String
briefing (Level given) =
    given.briefing


{-| The commander's abilities the player may use here, in display order;
most levels offer none.
-}
commands : Level -> List Command
commands (Level given) =
    given.commands


{-| The kinds of unit the player may deploy here, in display order. Never
empty: see `firstUnit`.
-}
units : Level -> List UnitKind
units (Level given) =
    toList given.units


{-| The first kind of unit `units` lists. Every level offers at least one.
-}
firstUnit : Level -> UnitKind
firstUnit (Level given) =
    Tuple.first given.units


size : Level -> Board.Size
size (Level given) =
    given.size


{-| Never empty.
-}
lanes : Level -> List Lane
lanes (Level given) =
    toList given.lanes


{-| The first lane `lanes` lists. Every level has at least one.
-}
firstLane : Level -> Lane
firstLane (Level given) =
    Tuple.first given.lanes


keep : Level -> Keep
keep (Level given) =
    given.keep


keepHp : Level -> Int
keepHp (Level given) =
    given.keepHp


{-| How much the player starts with.
-}
budget : Level -> Int
budget (Level given) =
    given.budget


{-| What to aim for beyond winning.
-}
goals : Level -> Goals
goals (Level given) =
    given.goals


towers : Level -> List TowerSite
towers (Level given) =
    given.towers


{-| The assaults after the first; empty for a single assault.
-}
waves : Level -> List Wave
waves (Level given) =
    given.waves


{-| Every tile a wave's towers may stand on, with the kind that would: its
`towers`, and each reserve tower once for each lane it may answer.
-}
waveSites : Wave -> List TowerSite
waveSites given =
    given.towers ++ List.concatMap (\tower -> List.map (\( _, tile ) -> { tile = tile, kind = tower.kind, rank = tower.rank }) tower.tiles) given.reserve


{-| The towers that join before a wave if the reserve answers these lanes:
the wave's `towers`, then its reserve, each on its tile for each lane.
-}
arriving : List Lane -> Wave -> List TowerSite
arriving answered given =
    let
        placed : ReserveTower -> List TowerSite
        placed tower =
            tower.tiles
                |> List.filter (\( named, _ ) -> List.member named (List.map Lane.name answered))
                |> List.map (\( _, tile ) -> { tile = tile, kind = tower.kind, rank = tower.rank })
    in
    given.towers ++ List.concatMap placed given.reserve


{-| Which wave of a level: the first assault is wave 1. A wave number
only comes from `firstWave` and `waveAfter`, so it always names a wave the
level has.
-}
type WaveNumber
    = WaveNumber Int


{-| The first assault, which every level has.
-}
firstWave : WaveNumber
firstWave =
    WaveNumber 1


{-| The wave after this one, and what it brings (`waves`: wave 2 is the
first of them). Nothing after the last.
-}
waveAfter : WaveNumber -> Level -> Maybe ( WaveNumber, Wave )
waveAfter (WaveNumber number) given =
    -- Wave n + 1 is the n-th of `waves`, at index n - 1.
    List.drop (number - 1) (waves given)
        |> List.head
        |> Maybe.map (\next -> ( WaveNumber (number + 1), next ))


{-| What a wave after the first brings; Nothing for the first assault.
-}
laterWave : WaveNumber -> Level -> Maybe Wave
laterWave (WaveNumber number) given =
    if number < 2 then
        Nothing

    else
        List.head (List.drop (number - 2) (waves given))


{-| Whether no wave comes after this one.
-}
isLastWave : WaveNumber -> Level -> Bool
isLastWave current given =
    case waveAfter current given of
        Just _ ->
            False

        Nothing ->
            True


{-| The wave's number, from 1, for showing the player.
-}
waveNumber : WaveNumber -> Int
waveNumber (WaveNumber number) =
    number


{-| The first wave a kind of tower stands in (1 for the first assault),
or nothing if the level never has one.
-}
firstWaveOf : TowerKind -> Level -> Maybe Int
firstWaveOf kind given =
    (towers given :: List.map waveSites (waves given))
        |> List.indexedMap (\index sites -> ( index + 1, List.any (\site -> site.kind == kind) sites ))
        |> List.filter Tuple.second
        |> List.head
        |> Maybe.map Tuple.first


{-| The ranks its towers have, lowest first, in any wave.
-}
ranks : Level -> List Rank
ranks given =
    let
        sites : List TowerSite
        sites =
            towers given ++ List.concatMap waveSites (waves given)
    in
    List.filter (\rank -> List.any (\site -> site.rank == rank) sites) Tower.ranks


gates : Level -> List GateSite
gates (Level given) =
    given.gates


{-| The most units of a kind the player may use in one game on this level,
or `Nothing` if only the budget limits it.
-}
unitLimit : UnitKind -> Level -> Maybe Int
unitLimit kind (Level given) =
    limitIn given.unitLimits kind


limitIn : UnitLimits -> UnitKind -> Maybe Int
limitIn limits kind =
    case kind of
        Footman ->
            limits.footman

        Ram ->
            limits.ram

        Scout ->
            limits.scout

        Shieldbearer ->
            limits.shieldbearer

        Sapper ->
            limits.sapper

        Catapult ->
            limits.catapult

        Priest ->
            limits.priest


{-| The lane tiles covered in tar: units on them walk at half speed.
-}
tarPits : Level -> List Tile
tarPits (Level given) =
    given.tarPits


{-| Every tile the keep covers.

@test-helper: only tests use this so far.

-}
keepTiles : Level -> List Tile
keepTiles (Level given) =
    rectangle given.keep


{-| The lane of the given level covering a tile, if exactly one does. On
a tile where two lanes cross there is no telling which is meant, so there
is none.
-}
laneAt : Level -> Tile -> Maybe Lane
laneAt (Level given) tile =
    case List.filter (\lane -> List.member tile (Lane.tiles lane)) (toList given.lanes) of
        [ only ] ->
            Just only

        [] ->
            Nothing

        _ :: _ :: _ ->
            Nothing



-- CHANGES THAT KEEP A LEVEL VALID


{-| The same level with a different starting budget (negative becomes 0).

@test-helper: only tests use this so far.

-}
withBudget : Int -> Level -> Level
withBudget amount (Level given) =
    Level { given | budget = max 0 amount }


{-| The same level with only the towers that pass the test, in every
wave. A reserve tower stays only if every tile it may take passes, so it
never lacks a tile for a lane. Removing towers can't make a level invalid.

@test-helper: only tests use this so far.

-}
keepTowers : (TowerSite -> Bool) -> Level -> Level
keepTowers keepIt (Level given) =
    Level
        { given
            | towers = List.filter keepIt given.towers
            , waves = List.map (\later -> { later | towers = List.filter keepIt later.towers, reserve = List.filter (\tower -> List.all (\( _, tile ) -> keepIt { tile = tile, kind = tower.kind, rank = tower.rank }) tower.tiles) later.reserve }) given.waves
        }

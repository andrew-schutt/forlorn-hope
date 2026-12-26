module Game.Level exposing
    ( Definition
    , GateRepair(..)
    , GateSite
    , Heading(..)
    , Keep
    , Lane
    , LaneDefinition
    , Level
    , Problem(..)
    , ReserveTower
    , TowerSite
    , UnitLimits
    , Wave
    , WaveNumber
    , all
    , approach
    , arriving
    , boilingOil
    , briefing
    , budget
    , chapter
    , chapters
    , commands
    , crossroads
    , definition
    , describeProblem
    , drawingFire
    , fewestToRead
    , firstLane
    , firstUnit
    , firstWave
    , firstWaveOf
    , fromDefinition
    , gateDescription
    , gateRepair
    , gateStop
    , gatehouse
    , gates
    , gauntlet
    , heavyBolts
    , isLastWave
    , keep
    , keepHp
    , keepTiles
    , keepTowers
    , killZone
    , laneAt
    , laneDefinition
    , laneFrom
    , laneLength
    , laneName
    , laneTiles
    , lanes
    , lastKeep
    , laterWave
    , level
    , longWay
    , lookout
    , name
    , noLimits
    , outOfReach
    , pointOnLane
    , reinforcements
    , reserveDescription
    , sapStop
    , sappersRoad
    , shieldWall
    , size
    , tarPitDescription
    , tarPits
    , tarRoad
    , theReserve
    , tileAt
    , towers
    , unitLimit
    , units
    , watch
    , waveAfter
    , waveNumber
    , waveSites
    , waves
    , withBudget
    )

{-| Levels: where the lanes run, where the keep stands, and where the
defenders' towers are. This is data, not rules.

A `Level` can only be made by `fromDefinition`, which checks the layout, so
the rest of the game can trust any `Level` it is given. A `Definition` is the
plain data a level is written as.

-}

import Game.Board as Board exposing (Tile)
import Game.Clock as Clock
import Game.Command exposing (Command(..))
import Game.Ticks as Ticks exposing (Ticks)
import Game.Tower exposing (TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import LineSegment2d exposing (LineSegment2d)
import Point2d exposing (Point2d)
import Polyline2d exposing (Polyline2d)
import Quantity


{-| A level that passed `fromDefinition`'s checks.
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
    , gateRepair : GateRepair
    , tarPits : List Tile
    , unitLimits : UnitLimits
    , waves : List Wave
    , commands : List Command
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
    , lanes : List LaneDefinition
    , keep : Keep
    , keepHp : Int
    , budget : Int
    , towers : List TowerSite
    , gates : List GateSite
    , gateRepair : GateRepair
    , tarPits : List Tile
    , unitLimits : UnitLimits
    , waves : List Wave
    , commands : List Command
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
    , tiles : List ( String, Tile )
    }


{-| A lane as a level writes it: a path from its spawn tile, `start`, to
the keep, as straight legs, each a compass heading and a number of tiles,
so a lane cannot contain a diagonal step.
-}
type alias LaneDefinition =
    { name : String
    , start : Tile
    , legs : List ( Heading, Int )
    }


{-| A lane of a valid level, with its tiles, path and length worked out
once when the level is made (`fromDefinition`), not every time a unit
walks or a tower measures. Units and orders carry it. It can only come
from a level (or `laneFrom` in tests), so its tiles and path always match
its definition.
-}
type Lane
    = Lane
        { definition : LaneDefinition
        , tiles : List Tile
        , path : Polyline2d Meters WorldCoordinates
        , length : Length
        }


type Heading
    = North
    | East
    | South
    | West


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


{-| Where a tower stands, and what kind it is.
-}
type alias TowerSite =
    { tile : Tile
    , kind : TowerKind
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



-- THE LEVEL


{-| Every level built into the game, in campaign order. Built-in levels are
written with the `Level` constructor directly, not through `fromDefinition`,
so a test checks that each one in this list would pass it. Add new built-in
levels here.
-}
all : List Level
all =
    [ approach, level, longWay, killZone, gatehouse, drawingFire, shieldWall, sappersRoad, outOfReach, heavyBolts, boilingOil, tarRoad, lookout, gauntlet, reinforcements, crossroads, theReserve, watch, lastKeep ]


{-| The built-in levels grouped by what they teach, in campaign order, for
the list of levels. A test checks they hold `all`, each level once.
-}
chapters : List { title : String, levels : List Level }
chapters =
    [ { title = "Learning the siege", levels = [ approach, level, longWay, killZone, gatehouse ] }
    , { title = "Your new troops", levels = [ drawingFire, shieldWall, sappersRoad, outOfReach ] }
    , { title = "Their new defences", levels = [ heavyBolts, boilingOil, tarRoad, lookout ] }
    , { title = "The hard road", levels = [ gauntlet, reinforcements, crossroads, theReserve, watch, lastKeep ] }
    ]


{-| The title of the chapter holding this level, if a built-in one does.
-}
chapter : Level -> Maybe String
chapter given =
    chapters
        |> List.filter (\candidate -> List.member given candidate.levels)
        |> List.head
        |> Maybe.map .title


{-| Level 1. One straight road and two towers, footmen only: the player
learns to order units and start the assault. Ten footmen win; five don't.
-}
approach : Level
approach =
    Level
        { name = "The Approach"
        , briefing = "One road, two archer towers, and the keep at the end of it."
        , units = ( Footman, [] )
        , size = { columns = 11, rows = 7 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 3 }, legs = [ ( East, 9 ) ] }, [] )
        , keep = { southWest = { column = 10, row = 2 }, northEast = { column = 10, row = 4 } }
        , keepHp = 50
        , budget = 100
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer }
            , { tile = { column = 7, row = 1 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        }


{-| Level 2, the first level ever built: two lanes, North and South, six
towers. Teaches reading the defence and committing to one lane: two
towers watch only the North road and four the South (two of them shared
with the North road in the middle), so 24 footmen down the North road
win, and the same army down the South road, or split across both, loses.
Phase 11 moved the tower at (11, 6) to (12, 2): with the roads even and
rams hitting the keep for 10, footmen split across both roads beat any
army committed to one (DECISIONS, Phase 11).
-}
level : Level
level =
    Level
        { name = "Two Roads"
        , briefing = "Two lanes, six towers. Choose where to strike."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "North", start = { column = 0, row = 7 }, legs = [ ( East, 8 ), ( South, 2 ), ( East, 5 ) ] }
            , [ laneFrom { name = "South", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 2 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 120
        , budget = 240
        , towers =
            [ { tile = { column = 3, row = 6 }, kind = Archer }
            , { tile = { column = 3, row = 2 }, kind = Archer }
            , { tile = { column = 7, row = 4 }, kind = Archer }
            , { tile = { column = 10, row = 4 }, kind = Archer }
            , { tile = { column = 11, row = 2 }, kind = Archer }
            , { tile = { column = 12, row = 2 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        }


{-| Level 3. The Short lane runs straight past five towers; the Long lane
zig-zags past only two. 20 footmen down the Long lane win; anything sent
down the Short lane, or split between them, dies. Rams alone
can't take the keep, so they need no limit (`SpamTest`).
-}
longWay : Level
longWay =
    Level
        { name = "The Long Way"
        , briefing = "The short road runs past five towers. The long road winds past two."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "Short", start = { column = 0, row = 5 }, legs = [ ( East, 13 ) ] }
            , [ laneFrom
                    { name = "Long"
                    , start = { column = 0, row = 2 }
                    , legs = [ ( East, 3 ), ( South, 2 ), ( East, 4 ), ( North, 2 ), ( East, 3 ), ( South, 2 ), ( East, 3 ), ( North, 4 ) ]
                    }
              ]
            )
        , keep = { southWest = { column = 14, row = 4 }, northEast = { column = 14, row = 6 } }
        , keepHp = 120
        , budget = 200
        , towers =
            [ { tile = { column = 2, row = 6 }, kind = Archer }
            , { tile = { column = 5, row = 4 }, kind = Archer }
            , { tile = { column = 7, row = 6 }, kind = Archer }
            , { tile = { column = 9, row = 6 }, kind = Archer }
            , { tile = { column = 11, row = 6 }, kind = Archer }
            , { tile = { column = 5, row = 1 }, kind = Archer }
            , { tile = { column = 12, row = 2 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        }


{-| Level 4. Both lanes run side by side between two rows of three towers,
level with each other, so either road plays the same. Footmen are shot to
pieces there; rams can take it. Rams are limited to 5 and footmen to 18,
and the budget buys exactly that: 5 rams then 18 footmen down either road
win; footmen first, rams alone, footmen alone, and armies split across
both roads lose. (Phase 7 retune: the north row stood one tile further
from the keep, and the par army won only 8 of 20 on the North road; with
the rows level, 24 footmen split across both roads won 12 of 50, hence
the footman limit. Phase 11: once the ram hit the keep for 10, not 40,
the footmen behind the rams do the keep's damage, so the keep went from
120 to 90 HP and the budget from 240 to 330, and the footman limit from
20 to 18 so footmen split across both roads still lose.)
-}
killZone : Level
killZone =
    Level
        { name = "Kill Zone"
        , briefing = "Both roads run between two rows of three towers, and whatever walks in front takes the arrows."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "North", start = { column = 0, row = 7 }, legs = [ ( East, 5 ), ( South, 2 ), ( East, 8 ) ] }
            , [ laneFrom { name = "South", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 3 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 90
        , budget = 330
        , towers =
            [ { tile = { column = 8, row = 6 }, kind = Archer }
            , { tile = { column = 10, row = 6 }, kind = Archer }
            , { tile = { column = 12, row = 6 }, kind = Archer }
            , { tile = { column = 8, row = 3 }, kind = Archer }
            , { tile = { column = 10, row = 3 }, kind = Archer }
            , { tile = { column = 12, row = 3 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | ram = Just 5, footman = Just 18 }
        , waves = []
        , commands = []
        }


{-| Level 5. A 500 HP gate bars the Gated lane, with two towers covering it,
(6, 4) and (8, 2); (10, 4) covers the stretch after the gate and the Open
lane. The Open lane runs past five towers. Footmen (2 damage a second
each) die at the gate before it falls; rams (30 a second) break it. 4 rams
with 8 footmen win; rams alone break the gate and die at the keep. (Phase 11: the keep went from 120 to 60 HP when the ram's keep
damage went from 40 to 10; the same army wins.)
-}
gatehouse : Level
gatehouse =
    Level
        { name = "The Gatehouse"
        , briefing = "A 500 HP gate bars the Gated lane. The Open lane has no gate, but more towers watch it."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "Open", start = { column = 0, row = 7 }, legs = [ ( East, 8 ), ( South, 2 ), ( East, 5 ) ] }
            , [ laneFrom { name = "Gated", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 2 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 200
        , towers =
            [ { tile = { column = 3, row = 6 }, kind = Archer }
            , { tile = { column = 6, row = 6 }, kind = Archer }
            , { tile = { column = 9, row = 6 }, kind = Archer }
            , { tile = { column = 10, row = 4 }, kind = Archer }
            , { tile = { column = 12, row = 6 }, kind = Archer }
            , { tile = { column = 8, row = 2 }, kind = Archer }
            , { tile = { column = 6, row = 4 }, kind = Archer }
            ]
        , gates = [ { tile = { column = 7, row = 3 }, hp = 500 } ]
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        }


{-| Level 6, the scout's level. One road, four towers bunched near the
keep. Towers shoot the nearest unit, and scouts are fast: sent after the
footmen, they catch up just as the column reaches the towers, and take
arrows meant for the footmen. 10 footmen then 10 scouts win; the same
units with the scouts first lose (the scouts run ahead and die alone), and
so do footmen alone or scouts alone.
-}
drawingFire : Level
drawingFire =
    Level
        { name = "Drawing Fire"
        , briefing = "Four archer towers wait together near the keep. Each shoots the nearest unit, and whatever reaches them first takes every arrow."
        , units = ( Footman, [ Scout ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 40
        , budget = 150
        , towers =
            [ { tile = { column = 10, row = 3 }, kind = Archer }
            , { tile = { column = 11, row = 5 }, kind = Archer }
            , { tile = { column = 12, row = 3 }, kind = Archer }
            , { tile = { column = 12, row = 5 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 7, the shieldbearer's level. One road, barred by a 500 HP gate
with four towers around it, all of which cover the spot where units stop.
A tower must shoot a shieldbearer in range, so shieldbearers at the gate
take every arrow while the rams break it. Shieldbearers are faster than
rams, so sent after them they arrive together. 4 rams, then 4
shieldbearers, then 4 footmen win; the same units with the shieldbearers
first lose (they reach the gate alone), and so do footmen alone. (Phase 11:
the keep went from 60 to 40 HP when the ram's keep damage went from 40 to
10; the same army wins. Rams alone no longer do, so their limit went.)
-}
shieldWall : Level
shieldWall =
    Level
        { name = "Shield Wall"
        , briefing = "A 500 HP gate bars the road, and all four towers cover the spot where the attackers stop to break it."
        , units = ( Footman, [ Ram, Shieldbearer ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Gated", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 40
        , budget = 240
        , towers =
            [ { tile = { column = 6, row = 3 }, kind = Archer }
            , { tile = { column = 6, row = 5 }, kind = Archer }
            , { tile = { column = 8, row = 3 }, kind = Archer }
            , { tile = { column = 8, row = 5 }, kind = Archer }
            ]
        , gates = [ { tile = { column = 7, row = 4 }, hp = 500 } ]
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 8, the sapper's level. One road with six towers along it, every
one beside the road, alternating sides. A sapper stops at the first
standing tower beside its road and tears it down. Sent first, sappers
clear towers one after another and the footmen behind them walk through
the gaps: 4 sappers then 10 footmen win. The same units with the footmen
first lose, and so do footmen alone, sappers alone, and shieldbearers
leading footmen.
-}
sappersRoad : Level
sappersRoad =
    Level
        { name = "Sappers' Road"
        , briefing = "Six towers stand right beside the road, close enough to touch, and shoot whatever walks past."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 200
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer }
            , { tile = { column = 5, row = 3 }, kind = Archer }
            , { tile = { column = 7, row = 5 }, kind = Archer }
            , { tile = { column = 9, row = 3 }, kind = Archer }
            , { tile = { column = 11, row = 5 }, kind = Archer }
            , { tile = { column = 12, row = 3 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 9, the catapult's level. One road with three pairs of towers,
each two tiles back from the road on either side: close enough for an
archer (2.5 m) to cover the road, too far for a sapper to reach. A
catapult (3.5 m) hits them from further out than they hit back, and fires
as it walks. 3 catapults, then a shieldbearer and 9 footmen win; the same
units with the footmen first lose, and so do footmen alone and sappers
leading footmen. The keep's 110 HP is more than the 5 catapults the budget
buys can take (20 each), so catapults need company. (It was 60 until
2026-12-26, when catapults alone won with money to spare.)
-}
outOfReach : Level
outOfReach =
    Level
        { name = "Out of Reach"
        , briefing = "Six towers stand two tiles back from the road: out of reach of anything that stops beside it, yet their arrows cover all of it."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 110
        , budget = 250
        , towers =
            [ { tile = { column = 4, row = 6 }, kind = Archer }
            , { tile = { column = 4, row = 2 }, kind = Archer }
            , { tile = { column = 8, row = 6 }, kind = Archer }
            , { tile = { column = 8, row = 2 }, kind = Archer }
            , { tile = { column = 11, row = 6 }, kind = Archer }
            , { tile = { column = 11, row = 2 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 10, the ballista's level. One road with two pairs of ballistas,
each two tiles back from the road. A ballista bolt takes half of any
unit's maximum HP, so a ram falls to two bolts as fast as a footman does:
costly units are wasted here, and numbers win. 20 footmen win; Two Roads'
winning army (6 rams and 2 footmen) and 4 rams with 8 footmen lose. With
archer towers in the same places, the lesson flips: the rams win and the
footmen lose. Every unit is offered, so the choice is the player's.
(Phase 11: the keep went from 80 to 70 HP when the ram's keep damage
went from 40 to 10, so the rams still win against archers.)
-}
heavyBolts : Level
heavyBolts =
    Level
        { name = "Heavy Bolts"
        , briefing = "Ballistas take half of a unit's full strength with every bolt, however tough it is."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 70
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 2 }, kind = Ballista }
            , { tile = { column = 5, row = 6 }, kind = Ballista }
            , { tile = { column = 10, row = 2 }, kind = Ballista }
            , { tile = { column = 10, row = 6 }, kind = Ballista }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 11, the cauldron's level. One road barred by a 300 HP gate, with
four oil cauldrons around it, every one covering the spot where units stop
at the gate. A pour hits everyone within reach, so a crowd waiting at the
gate is boiled together. Rams break it with few footmen in the way; rams
are limited to 4 (8 alone would win), so they need tough company: 4 rams, 4 shieldbearers and
4 footmen win, and so do 4 rams with 6 shieldbearers. Ram-light crowds (4 rams then 12 footmen; 3 rams, 5
shieldbearers and 5 footmen, since the taunt doesn't stop oil) lose; with
archer towers in the same places, both win. Sappers and catapults aren't offered: cauldrons
are short-ranged and beside the road, so either beats them easily, which
would teach nothing about the cauldron. (Phase 11: the keep went from 60
to 30 HP when the ram's keep damage went from 40 to 10; the same armies
win and lose.)
-}
boilingOil : Level
boilingOil =
    Level
        { name = "Boiling Oil"
        , briefing = "A gate bars the road under four cauldrons, which pour on everyone near them at once. Whoever crowds at the gate is boiled together."
        , units = ( Footman, [ Ram, Scout, Shieldbearer ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Gated", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 30
        , budget = 240
        , towers =
            [ { tile = { column = 6, row = 3 }, kind = Cauldron }
            , { tile = { column = 6, row = 5 }, kind = Cauldron }
            , { tile = { column = 7, row = 3 }, kind = Cauldron }
            , { tile = { column = 7, row = 5 }, kind = Cauldron }
            ]
        , gates = [ { tile = { column = 7, row = 4 }, hp = 300 } ]
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | ram = Just 4 }
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 12, the tar pit's level. One road with five tiles of tar in the
middle, between four archer towers that stand beside it. Units on tar walk
at half speed, so anything that walks through spends twice as long under
the arrows. Sappers stand still to work anyway, and catapults shell from
beyond reach, so the answer is to bring the towers down first: 4 sappers
then 10 footmen win. 10 shieldbearers, and 2 shieldbearers leading 16
footmen, lose here and win once the tar is taken away. Rams aren't
offered: they won by toughness alone. Columns led by 4 or 5
shieldbearers still win (the taunt soaks the arrows), so the level shows a
strong answer, not the only one.
-}
tarRoad : Level
tarRoad =
    Level
        { name = "Tar Road"
        , briefing = "Tar slows everyone to half speed, right under the archers: walking through takes twice the arrows."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 45
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 3 }, kind = Archer }
            , { tile = { column = 6, row = 5 }, kind = Archer }
            , { tile = { column = 8, row = 3 }, kind = Archer }
            , { tile = { column = 9, row = 5 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = [ { column = 5, row = 4 }, { column = 6, row = 4 }, { column = 7, row = 4 }, { column = 8, row = 4 }, { column = 9, row = 4 } ]
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 13, the lookout tower's level. One road. A lookout tower stands
beside it, the first tower a sapper meets, with three archer towers within
its 2 m, and one more archer near the keep. While the lookout stands, the
three near it fire 25% faster. Sappers sent first tear the lookout down
before anything else, and the archers slow to their usual pace: 3 sappers
then 12 footmen win. Columns led by shieldbearers, which win without the
lookout, lose with it. Rams aren't offered: they won by toughness alone on
every layout tried.
-}
lookout : Level
lookout =
    Level
        { name = "The Lookout"
        , briefing = "A lookout spots for the archers around it: they shoot 25% faster while it stands."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 5 }, kind = Lookout }
            , { tile = { column = 4, row = 6 }, kind = Archer }
            , { tile = { column = 6, row = 6 }, kind = Archer }
            , { tile = { column = 7, row = 5 }, kind = Archer }
            , { tile = { column = 11, row = 3 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 14, the war priest's level. One road, with seven archer towers
beside it, alternating sides, each covering its own stretch, so anyone
walking the road is shot all the way along it. Shieldbearers draw every
arrow, but alone they wear down before the keep. A priest walking right
behind each shieldbearer heals it (6 HP a second, within 1 m) and the
column holds: 1 shieldbearer, then 3 shieldbearer-priest pairs, then 7
footmen win. The same column with each priest swapped for another
shieldbearer loses, and so do the priests in a block behind the
shieldbearers (out of reach of most of them), footmen alone and
shieldbearers alone. With the heal switched off in a trial build, every
army tried lost. Rams aren't offered.
-}
gauntlet : Level
gauntlet =
    Level
        { name = "The Gauntlet"
        , briefing = "Seven archers line the road and wear down anyone who walks it, one arrow at a time."
        , units = ( Footman, [ Shieldbearer, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 240
        , towers =
            [ { tile = { column = 2, row = 6 }, kind = Archer }
            , { tile = { column = 4, row = 2 }, kind = Archer }
            , { tile = { column = 6, row = 6 }, kind = Archer }
            , { tile = { column = 8, row = 2 }, kind = Archer }
            , { tile = { column = 10, row = 6 }, kind = Archer }
            , { tile = { column = 12, row = 2 }, kind = Archer }
            , { tile = { column = 13, row = 6 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 15, the first with waves. One road. In wave 1, four archer
towers stand beside it, where sappers can reach them; the keep has 120
HP, more than wave 1's budget (160) can take down. Before wave 2 the
defender raises three more archers set back from the road, out of a
sapper's reach, and the player gets 120 more. Sappers sent first in wave
1 leave the road's towers rubble (rubble stays), and shieldbearers lead
wave 2 past the new towers: 4 sappers and 6 footmen, then 3 shieldbearers
and 6 footmen win. Sending everything in one wave loses either way, so
does footmen in wave 1, and wave-2 armies that win without the new
towers (12 footmen, or catapults) lose with them.
-}
reinforcements : Level
reinforcements =
    Level
        { name = "Reinforcements"
        , briefing = "Two waves. Wave 1's budget can't take the keep alone. Before wave 2 the defender raises three more archers back from the road, and you get 120 more to spend."
        , units = ( Footman, [ Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( laneFrom { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 120
        , budget = 160
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer }
            , { tile = { column = 5, row = 3 }, kind = Archer }
            , { tile = { column = 7, row = 5 }, kind = Archer }
            , { tile = { column = 9, row = 3 }, kind = Archer }
            ]
        , gates = []
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves =
            [ { budget = 120
              , towers =
                    [ { tile = { column = 11, row = 6 }, kind = Archer }
                    , { tile = { column = 11, row = 2 }, kind = Archer }
                    , { tile = { column = 7, row = 2 }, kind = Archer }
                    ]
              , reserve = []
              }
            ]
        , commands = [ Rally ]
        }


{-| Level 16, the first exam level, and the first with a way in from the
north and with roads that cross. It teaches nothing new: every unit is
offered, most defenders stand here, and each road asks for something else.
The West road is short, barred by a 300 HP gate beside a cauldron: rams
behind the taunt break it (4 rams, 4 shieldbearers, 8 footmen). The North
road has no gate, but goes the long way round over tar, under two archers
sped up by a lookout: 4 sappers then 16 footmen take the towers down. A
ballista watches the crossing. Each road's answer has rivals (`ParArmyTest`
plays seven winners), but no single kind wins, nor does the rams' army on
the North road, nor any army split evenly. Catapults are limited to 2: six
of them won down either road.

The gate is rebuilt 15 s after it falls, so waiting costs something here:
rams and shieldbearers, then the footmen within 6 s of the gate falling, win;
the same footmen 10 s after it fall short (`ParArmyTest`).

-}
crossroads : Level
crossroads =
    Level
        { name = "Crossroads"
        , briefing = "Two roads cross under a ballista. West: a cauldron, and a gate they rebuild 15 s after it falls. North: tar, archers and a lookout."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "West", start = { column = 0, row = 4 }, legs = [ ( East, 11 ) ] }
            , [ laneFrom { name = "North", start = { column = 5, row = 8 }, legs = [ ( South, 6 ), ( East, 7 ) ] } ]
            )
        , keep = { southWest = { column = 12, row = 3 }, northEast = { column = 12, row = 5 } }
        , keepHp = 100
        , budget = 280
        , towers =
            [ { tile = { column = 6, row = 6 }, kind = Ballista }
            , { tile = { column = 4, row = 2 }, kind = Archer }
            , { tile = { column = 7, row = 5 }, kind = Cauldron }
            , { tile = { column = 8, row = 1 }, kind = Archer }
            , { tile = { column = 10, row = 1 }, kind = Archer }
            , { tile = { column = 9, row = 1 }, kind = Lookout }
            ]
        , gates = [ { tile = { column = 8, row = 4 }, hp = 300 } ]
        , gateRepair = RebuiltAfter (Ticks.fromInt (15 * 60))
        , tarPits = [ { column = 8, row = 2 }, { column = 9, row = 2 }, { column = 10, row = 2 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 17, the first where the defender responds. The keep stands in the
middle with a road from each side, so towers beside one road do little for
the other. Wave 1 meets two archers a road, and a gate on the West one.
Before wave 2 both roads get ballistas, and the reserve (a ballista, two
cauldrons and an archer) goes up beside the road that saw the most units.

So the road that worked is the wrong one to use again: a shieldbearer and
13 footmen down East, then 2 rams, 3 priests and 5 footmen, win if wave 2
takes the West road and lose if it takes the East again. The other way
round works too, and so does a feint: scouts down one road while the real
attack takes the other. `ParArmyTest` plays them all.

Saving everything for wave 2 behind a scout or two loses, because the
reserve then covers both roads (`fewestToRead`). Each limit stops one army
that won whatever the defender did: 11 footmen then 22, 6 priests healing a
crowd, or 18 scouts soaking up the shots. Rams and catapults need none here.

-}
theReserve : Level
theReserve =
    Level
        { name = "The Reserve"
        , briefing = "Two roads, lightly held at first. Before wave 2 come oil, ballistas and a reserve beside the road you used most, and 200 more to spend."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "West", start = { column = 0, row = 6 }, legs = [ ( East, 3 ), ( South, 4 ), ( East, 3 ), ( North, 2 ) ] }
            , [ laneFrom { name = "East", start = { column = 14, row = 2 }, legs = [ ( West, 3 ), ( North, 4 ), ( West, 3 ), ( South, 2 ) ] } ]
            )
        , keep = { southWest = { column = 7, row = 3 }, northEast = { column = 7, row = 5 } }
        , keepHp = 140
        , budget = 170
        , towers = [ { tile = { column = 2, row = 4 }, kind = Archer }, { tile = { column = 2, row = 2 }, kind = Archer }, { tile = { column = 12, row = 4 }, kind = Archer }, { tile = { column = 10, row = 7 }, kind = Archer } ]
        , gates = [ { tile = { column = 3, row = 4 }, hp = 300 } ]
        , gateRepair = StaysBroken
        , tarPits = [ { column = 10, row = 6 }, { column = 9, row = 6 } ]
        , unitLimits = { noLimits | footman = Just 18, scout = Just 10, priest = Just 3 }
        , waves =
            [ { budget = 200
              , towers = [ { tile = { column = 1, row = 4 }, kind = Ballista }, { tile = { column = 2, row = 1 }, kind = Ballista }, { tile = { column = 13, row = 4 }, kind = Ballista }, { tile = { column = 12, row = 7 }, kind = Ballista }, { tile = { column = 10, row = 4 }, kind = Cauldron } ]
              , reserve =
                    [ { kind = Ballista, tiles = [ ( "West", { column = 5, row = 4 } ), ( "East", { column = 9, row = 4 } ) ] }
                    , { kind = Cauldron, tiles = [ ( "West", { column = 5, row = 3 } ), ( "East", { column = 9, row = 5 } ) ] }
                    , { kind = Cauldron, tiles = [ ( "West", { column = 5, row = 1 } ), ( "East", { column = 9, row = 7 } ) ] }
                    , { kind = Archer, tiles = [ ( "West", { column = 6, row = 1 } ), ( "East", { column = 8, row = 7 } ) ] }
                    ]
              }
            ]
        , commands = [ Rally ]
        }


{-| Level 18. Two roads, each driven by a lookout that stands beside it, so
the watch is what a player must deal with. The South road runs over tar
under two archers, a ballista and oil: sappers fell the lookout, then a
crowd of footmen gets through. The East road has a gate, two archers and
oil by the keep: shieldbearers and catapults carry it, with a sapper or two.
`ParArmyTest` plays several armies for each road, and shows that footmen
and catapults alone would do on the South road without the lookouts.
Catapults are limited to 2, since 4 with footmen walked down the East road.
-}
watch : Level
watch =
    Level
        { name = "The Watch"
        , briefing = "A lookout drives the towers on each road. South: tar, then oil. East: a gate, and oil by the keep."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "South", start = { column = 3, row = 0 }, legs = [ ( North, 3 ), ( East, 4 ), ( North, 3 ) ] }
            , [ laneFrom { name = "East", start = { column = 14, row = 1 }, legs = [ ( West, 3 ), ( North, 6 ), ( West, 2 ) ] } ]
            )
        , keep = { southWest = { column = 6, row = 7 }, northEast = { column = 8, row = 7 } }
        , keepHp = 110
        , budget = 280
        , towers = [ { tile = { column = 4, row = 2 }, kind = Lookout }, { tile = { column = 4, row = 4 }, kind = Archer }, { tile = { column = 5, row = 2 }, kind = Archer }, { tile = { column = 8, row = 4 }, kind = Ballista }, { tile = { column = 10, row = 3 }, kind = Lookout }, { tile = { column = 10, row = 4 }, kind = Archer }, { tile = { column = 12, row = 3 }, kind = Archer }, { tile = { column = 10, row = 6 }, kind = Cauldron }, { tile = { column = 6, row = 2 }, kind = Cauldron } ]
        , gates = [ { tile = { column = 11, row = 4 }, hp = 200 } ]
        , gateRepair = StaysBroken
        , tarPits = [ { column = 6, row = 3 }, { column = 7, row = 3 }, { column = 7, row = 4 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        }


{-| Level 19, the last: three roads from three edges, two waves, and a
reserve that can answer only one road. West has a gate, South is short but
runs over tar past oil, East is long under a lookout. Before wave 2 a
ballista reaches the West and South roads, another and oil the East, and
the reserve (a ballista and three cauldrons) goes up beside the road used
most. So the player picks two roads and an army for each: five of the six
ways to turn have winning armies, in different mixes. Using one road twice
is much harder, though not impossible down South or East.
-}
lastKeep : Level
lastKeep =
    Level
        { name = "The Last Keep"
        , briefing = "A gate West, oil South, a lookout East. Wave 2 adds a reserve beside your busiest road, and 200 more to spend."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( laneFrom { name = "West", start = { column = 0, row = 6 }, legs = [ ( East, 3 ), ( South, 2 ), ( East, 3 ) ] }
            , [ laneFrom { name = "South", start = { column = 3, row = 0 }, legs = [ ( North, 1 ), ( East, 4 ), ( North, 2 ) ] }
              , laneFrom { name = "East", start = { column = 14, row = 2 }, legs = [ ( West, 3 ), ( North, 3 ), ( West, 3 ) ] }
              ]
            )
        , keep = { southWest = { column = 7, row = 4 }, northEast = { column = 7, row = 6 } }
        , keepHp = 150
        , budget = 180
        , towers = [ { tile = { column = 4, row = 5 }, kind = Archer }, { tile = { column = 2, row = 4 }, kind = Archer }, { tile = { column = 6, row = 0 }, kind = Cauldron }, { tile = { column = 5, row = 2 }, kind = Archer }, { tile = { column = 8, row = 2 }, kind = Archer }, { tile = { column = 12, row = 4 }, kind = Archer }, { tile = { column = 12, row = 3 }, kind = Lookout }, { tile = { column = 9, row = 6 }, kind = Archer } ]
        , gates = [ { tile = { column = 3, row = 5 }, hp = 300 } ]
        , gateRepair = StaysBroken
        , tarPits = [ { column = 5, row = 1 }, { column = 6, row = 1 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves =
            [ { budget = 200
              , towers = [ { tile = { column = 5, row = 3 }, kind = Ballista }, { tile = { column = 10, row = 3 }, kind = Ballista }, { tile = { column = 10, row = 6 }, kind = Cauldron } ]
              , reserve = [ { kind = Ballista, tiles = [ ( "West", { column = 2, row = 7 } ), ( "South", { column = 6, row = 3 } ), ( "East", { column = 12, row = 5 } ) ] }, { kind = Cauldron, tiles = [ ( "West", { column = 6, row = 5 } ), ( "South", { column = 6, row = 2 } ), ( "East", { column = 9, row = 4 } ) ] }, { kind = Cauldron, tiles = [ ( "West", { column = 5, row = 5 } ), ( "South", { column = 8, row = 3 } ), ( "East", { column = 10, row = 4 } ) ] }, { kind = Cauldron, tiles = [ ( "West", { column = 2, row = 5 } ), ( "South", { column = 8, row = 1 } ), ( "East", { column = 8, row = 6 } ) ] } ]
              }
            ]
        , commands = [ Rally ]
        }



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
    record allows one limit per kind).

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
                    , lanes = ( laneFrom oneLane, List.map laneFrom otherLanes )
                    , keep = given.keep
                    , keepHp = given.keepHp
                    , budget = given.budget
                    , towers = given.towers
                    , gates = given.gates
                    , gateRepair = given.gateRepair
                    , tarPits = given.tarPits
                    , unitLimits = given.unitLimits
                    , waves = given.waves
                    , commands = given.commands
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


problems : Definition -> List Problem
problems given =
    let
        keepArea : List Tile
        keepArea =
            rectangle given.keep

        laneArea : List Tile
        laneArea =
            List.concatMap tilesOf given.lanes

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
        , List.concatMap (laneProblems given.size keepArea) given.lanes
        , sharedTiles given.lanes
        , when (List.isEmpty keepArea) KeepIsEmpty
        , when (not (List.all isOnBoard keepArea)) KeepLeavesBoard
        , when (given.keepHp < 1) KeepHpBelowOne
        , when (given.budget < 0) NegativeBudget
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
                            List.any (\lane -> List.member gate.tile (List.drop 2 (tilesOf lane))) given.lanes
                    in
                    List.concat
                        [ when (not onLane) (GateOffLane gate.tile)
                        , when (onLane && not farEnough) (GateTooCloseToSpawn gate.tile)
                        , when (List.length (List.filter (tilesOf >> List.member gate.tile) given.lanes) > 1) (GateOnCrossing gate.tile)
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


laneProblems : Board.Size -> List Tile -> LaneDefinition -> List Problem
laneProblems boardSize keepArea lane =
    let
        tiles : List Tile
        tiles =
            tilesOf lane

        endsNextToKeep : Bool
        endsNextToKeep =
            case List.reverse tiles of
                last :: _ ->
                    List.any (isNeighbor last) keepArea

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
sharedTiles : List LaneDefinition -> List Problem
sharedTiles given =
    case given of
        first :: rest ->
            List.filterMap
                (\other ->
                    if List.any (\tile -> not (crossAt (tilesOf first) (tilesOf other) tile)) (tilesInBoth (tilesOf first) (tilesOf other)) then
                        Just (LanesShareTiles first.name other.name)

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


isNeighbor : Tile -> Tile -> Bool
isNeighbor one other =
    abs (one.column - other.column) + abs (one.row - other.row) == 1


rectangle : Keep -> List Tile
rectangle corners =
    List.range corners.southWest.row corners.northEast.row
        |> List.concatMap
            (\row ->
                List.range corners.southWest.column corners.northEast.column
                    |> List.map (\column -> { column = column, row = row })
            )



-- READING A LEVEL


{-| @test-helper: only tests use this so far.
-}
definition : Level -> Definition
definition (Level given) =
    { name = given.name
    , briefing = given.briefing
    , units = toList given.units
    , size = given.size
    , lanes = List.map laneDefinition (toList given.lanes)
    , keep = given.keep
    , keepHp = given.keepHp
    , budget = given.budget
    , towers = given.towers
    , gates = given.gates
    , gateRepair = given.gateRepair
    , tarPits = given.tarPits
    , unitLimits = given.unitLimits
    , waves = given.waves
    , commands = given.commands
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
    given.towers ++ List.concatMap (\tower -> List.map (\( _, tile ) -> { tile = tile, kind = tower.kind }) tower.tiles) given.reserve


{-| The towers that join before a wave if the reserve answers these lanes:
the wave's `towers`, then its reserve, each on its tile for each lane.
-}
arriving : List Lane -> Wave -> List TowerSite
arriving answered given =
    let
        placed : ReserveTower -> List TowerSite
        placed tower =
            tower.tiles
                |> List.filter (\( named, _ ) -> List.member named (List.map laneName answered))
                |> List.map (\( _, tile ) -> { tile = tile, kind = tower.kind })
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
            , waves = List.map (\later -> { later | towers = List.filter keepIt later.towers, reserve = List.filter (\tower -> List.all (\( _, tile ) -> keepIt { tile = tile, kind = tower.kind }) tower.tiles) later.reserve }) given.waves
        }



-- LANES


{-| Build a lane from its definition: its tiles, path and length, once.
`fromDefinition` builds every lane of a level this way.

@test-helper: tests build lanes outside any level to check the geometry.

-}
laneFrom : LaneDefinition -> Lane
laneFrom given =
    let
        path : Polyline2d Meters WorldCoordinates
        path =
            pathOf given
    in
    Lane
        { definition = given
        , tiles = tilesOf given
        , path = path
        , length = Polyline2d.length path
        }


{-| The lane as the level wrote it.
-}
laneDefinition : Lane -> LaneDefinition
laneDefinition (Lane lane) =
    lane.definition


{-| The lane's name, unique within its level.
-}
laneName : Lane -> String
laneName (Lane lane) =
    lane.definition.name


{-| Every tile a lane covers, in walking order from spawn to keep.
-}
laneTiles : Lane -> List Tile
laneTiles (Lane lane) =
    lane.tiles


tilesOf : LaneDefinition -> List Tile
tilesOf lane =
    List.foldl
        (\( heading, count ) ( current, tiles ) ->
            let
                leg : List Tile
                leg =
                    List.range 1 count |> List.map (\i -> move heading i current)
            in
            ( List.foldl (\tile _ -> tile) current leg, tiles ++ leg )
        )
        ( lane.start, [ lane.start ] )
        lane.legs
        |> Tuple.second


move : Heading -> Int -> Tile -> Tile
move heading distance tile =
    case heading of
        North ->
            { tile | row = tile.row + distance }

        East ->
            { tile | column = tile.column + distance }

        South ->
            { tile | row = tile.row - distance }

        West ->
            { tile | column = tile.column - distance }


{-| The lane tile a unit stands on at this distance along its lane: tile
k's center is k meters along, so it is the tile from half a meter before
its center up to just short of half a meter after. Distances before the
start or past the end give the first or last tile.
-}
tileAt : Lane -> Length -> Maybe Tile
tileAt (Lane lane) distance =
    let
        index : Int
        index =
            clamp 0 (List.length lane.tiles - 1) (floor (Length.inMeters distance + 0.5))
    in
    List.head (List.drop index lane.tiles)


{-| The lane of the given level covering a tile, if exactly one does. On
a tile where two lanes cross there is no telling which is meant, so there
is none.
-}
laneAt : Level -> Tile -> Maybe Lane
laneAt (Level given) tile =
    case List.filter (\lane -> List.member tile (laneTiles lane)) (toList given.lanes) of
        [ only ] ->
            Just only

        [] ->
            Nothing

        _ :: _ :: _ ->
            Nothing


{-| The path units walk along a lane: from tile center to tile center, through
the start tile and the tile at the end of every leg.
-}
pathOf : LaneDefinition -> Polyline2d Meters WorldCoordinates
pathOf lane =
    lane.legs
        |> List.foldl (\( heading, count ) corners -> move heading count (List.head corners |> Maybe.withDefault lane.start) :: corners) [ lane.start ]
        |> List.reverse
        |> List.map Board.tileCenter
        |> Polyline2d.fromVertices


{-| Where a unit on this lane stops in front of a gate at this tile: half a
tile before the tile's center, at its near edge. `Nothing` if the tile
isn't on the lane. (A lane's tiles are one meter apart along its path, so
the k-th tile's center is k meters from the start.)
-}
gateStop : Lane -> Tile -> Maybe Length
gateStop lane tile =
    laneTiles lane
        |> List.indexedMap Tuple.pair
        |> List.filter (\( _, candidate ) -> candidate == tile)
        |> List.head
        |> Maybe.map (\( index, _ ) -> Length.meters (toFloat index - 0.5))


{-| Where a sapper on this lane stops to attack a tower at this tile: at
the center of the first lane tile (in walking order) that shares an edge
with the tower. Towers that only touch the lane at a corner don't count,
and neither do the spawn tile (a sapper stopped there would block the
lane, since the next unit can't enter until the last has walked
`Game.spawnSpacing`) or the last tile (a sapper there has reached the
keep). `Nothing` if no other lane tile touches the tower.
-}
sapStop : Lane -> Tile -> Maybe Length
sapStop lane tower =
    let
        touches : Tile -> Bool
        touches tile =
            isNeighbor tile tower

        tiles : List Tile
        tiles =
            laneTiles lane
    in
    tiles
        |> List.indexedMap Tuple.pair
        |> List.drop 1
        |> List.take (List.length tiles - 2)
        |> List.filter (\( _, tile ) -> touches tile)
        |> List.head
        |> Maybe.map (\( index, _ ) -> Length.meters (toFloat index))


laneLength : Lane -> Length
laneLength (Lane lane) =
    lane.length


{-| The point a given distance along a lane's path. Distances before the
start or past the end are clamped to the path's ends.
-}
pointOnLane : Lane -> Length -> Point2d Meters WorldCoordinates
pointOnLane (Lane lane) distance =
    let
        walk : Length -> List (LineSegment2d Meters WorldCoordinates) -> Point2d Meters WorldCoordinates
        walk remaining segments =
            case segments of
                [] ->
                    List.reverse (Polyline2d.vertices lane.path)
                        |> List.head
                        |> Maybe.withDefault Point2d.origin

                [ last ] ->
                    LineSegment2d.interpolate last (fractionOf last remaining)

                segment :: rest ->
                    if remaining |> Quantity.lessThanOrEqualTo (LineSegment2d.length segment) then
                        LineSegment2d.interpolate segment (fractionOf segment remaining)

                    else
                        walk (remaining |> Quantity.minus (LineSegment2d.length segment)) rest
    in
    walk (Quantity.max Quantity.zero distance) (Polyline2d.segments lane.path)


fractionOf : LineSegment2d Meters WorldCoordinates -> Length -> Float
fractionOf segment distance =
    let
        segmentLength : Length
        segmentLength =
            LineSegment2d.length segment
    in
    if segmentLength |> Quantity.greaterThanZero then
        clamp 0 1 (Quantity.ratio distance segmentLength)

    else
        0

module Game.LevelTest exposing (suite)

import Expect
import Fuzz exposing (Fuzzer)
import Game.Board as Board exposing (Tile)
import Game.Command exposing (Command(..))
import Game.Lane as Lane exposing (Heading(..), Lane)
import Game.Level as Level exposing (Definition, Problem(..), noLimits)
import Game.Levels as Levels
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Support.Fixtures as Fixtures
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "Game.Level"
        [ theFixedLevel
        , checkingDefinitions
        ]


theFixedLevel : Test
theFixedLevel =
    Test.describe "the fixed level definition"
        [ Test.test "there is at least one lane" <|
            \_ ->
                List.isEmpty (Level.lanes Levels.twoRoads)
                    |> Expect.equal False
        , forEachLane "starts on the spawn edge (column 0)" <|
            \lane ->
                List.head (Lane.tiles lane)
                    |> Maybe.map .column
                    |> Expect.equal (Just 0)
        , forEachLane "ends next to a keep tile" <|
            \lane ->
                case List.reverse (Lane.tiles lane) of
                    last :: _ ->
                        List.any (isNeighbor last) (Level.keepTiles Levels.twoRoads)
                            |> Expect.equal True

                    [] ->
                        Expect.fail "lane has no tiles"
        , forEachLane "is a contiguous chain of neighboring tiles" <|
            \lane ->
                let
                    tiles : List Tile
                    tiles =
                        Lane.tiles lane
                in
                List.map2 isNeighbor tiles (List.drop 1 tiles)
                    |> List.all identity
                    |> Expect.equal True
        , forEachLane "stays on the board" <|
            \lane ->
                List.all isOnBoard (Lane.tiles lane)
                    |> Expect.equal True
        , forEachLane "never visits a tile twice" <|
            \lane ->
                let
                    tiles : List Tile
                    tiles =
                        Lane.tiles lane
                in
                List.length (unique tiles)
                    |> Expect.equal (List.length tiles)
        , Test.test "lanes do not share tiles, so a clicked tile names one lane" <|
            \_ ->
                let
                    all : List Tile
                    all =
                        List.concatMap Lane.tiles (Level.lanes Levels.twoRoads)
                in
                List.length (unique all)
                    |> Expect.equal (List.length all)
        , Test.test "towers stand on the board, off every lane and off the keep" <|
            \_ ->
                let
                    blocked : List Tile
                    blocked =
                        Level.keepTiles Levels.twoRoads ++ List.concatMap Lane.tiles (Level.lanes Levels.twoRoads)
                in
                Level.towers Levels.twoRoads
                    |> List.filter (\tower -> not (isOnBoard tower.tile) || List.member tower.tile blocked)
                    |> Expect.equal []
        , Test.test "every lane leg is at least one tile long" <|
            \_ ->
                Level.lanes Levels.twoRoads
                    |> List.concatMap (Lane.definition >> .legs)
                    |> List.filter (\( _, count ) -> count < 1)
                    |> Expect.equal []
        , Test.test "the keep is a non-empty rectangle on the board" <|
            \_ ->
                ( List.isEmpty (Level.keepTiles Levels.twoRoads), List.all isOnBoard (Level.keepTiles Levels.twoRoads) )
                    |> Expect.equal ( False, True )
        , Test.test "keepTiles covers the rectangle between its corners" <|
            \_ ->
                Level.keepTiles Levels.twoRoads
                    |> Expect.equal [ { column = 14, row = 3 }, { column = 14, row = 4 }, { column = 14, row = 5 } ]
        , Test.test "laneTiles walks the legs in order" <|
            \_ ->
                Lane.tiles (Lane.fromDefinition { name = "L", start = { column = 2, row = 2 }, legs = [ ( Lane.East, 2 ), ( Lane.North, 1 ), ( Lane.West, 1 ) ] })
                    |> Expect.equal [ { column = 2, row = 2 }, { column = 3, row = 2 }, { column = 4, row = 2 }, { column = 4, row = 3 }, { column = 3, row = 3 } ]
        , Test.test "laneAt finds the lane a tile belongs to" <|
            \_ ->
                Level.lanes Levels.twoRoads
                    |> List.all
                        (\lane ->
                            List.all (\tile -> Level.laneAt Levels.twoRoads tile == Just lane) (Lane.tiles lane)
                        )
                    |> Expect.equal True
        , Test.test "laneAt returns Nothing for a tower tile" <|
            \_ ->
                Level.towers Levels.twoRoads
                    |> List.filterMap (\tower -> Level.laneAt Levels.twoRoads tower.tile)
                    |> Expect.equal []
        ]


checkingDefinitions : Test
checkingDefinitions =
    Test.describe "Level.fromDefinition"
        [ Test.test "accepts the fixed level's own definition" <|
            \_ ->
                Level.fromDefinition base
                    |> Expect.equal (Ok Levels.twoRoads)
        , Test.test "every built-in level passes fromDefinition, and today's level is one of them" <|
            \_ ->
                ( Levels.all |> List.filter (\builtIn -> Level.fromDefinition (Level.definition builtIn) /= Ok builtIn) |> List.length
                , List.member Levels.twoRoads Levels.all
                )
                    |> Expect.equal ( 0, True )
        , Test.test "the chapters hold every built-in level once, in campaign order, each under a title" <|
            \_ ->
                ( List.concatMap .levels Levels.chapters
                , List.filter (\chapter -> String.isEmpty chapter.title || List.isEmpty chapter.levels) Levels.chapters |> List.length
                )
                    |> Expect.equal ( Levels.all, 0 )
        , Test.test "a level's chapter is the one that holds it; a level in none has none" <|
            \_ ->
                ( List.map Levels.chapter [ Levels.approach, Levels.drawingFire, Levels.heavyBolts, Levels.reinforcements ]
                , Level.fromDefinition { base | name = "Not Built In" } |> Result.map Levels.chapter
                )
                    |> Expect.equal
                        ( [ Just "Learning the siege", Just "Your new troops", Just "Their new defences", Just "Engines of war" ]
                        , Ok Nothing
                        )
        , Test.test "every built-in level has its own name, since saved progress names the levels won" <|
            \_ ->
                List.length (uniqueStrings (List.map Level.name Levels.all))
                    |> Expect.equal (List.length Levels.all)
        , Test.test "a level's first unit is the first it lists, on every built-in level and an accepted definition" <|
            \_ ->
                (Level.fromDefinition { base | units = [ Ram, Footman ] } :: List.map Ok Levels.all)
                    |> List.map (Result.map (\accepted -> ( Level.firstUnit accepted, List.head (Level.units accepted) )))
                    |> List.filter (\result -> Result.map (\( first, listed ) -> Just first /= listed) result /= Ok False)
                    |> Expect.equal []
        , Test.test "accepts a budget of 0 and keep HP of 1 (the smallest allowed)" <|
            \_ ->
                Level.fromDefinition { base | budget = 0, keepHp = 1 }
                    |> Result.map Level.definition
                    |> Expect.equal (Ok { base | budget = 0, keepHp = 1 })
        , Test.test "the board size comes from the definition: a tile off one board can be on a bigger one" <|
            \_ ->
                let
                    withTower : Definition
                    withTower =
                        { base | towers = base.towers ++ [ { tile = { column = 5, row = 9 }, kind = Archer, rank = RankOne } ] }
                in
                ( Level.fromDefinition withTower |> Result.mapError (List.member (TowerOffBoard { column = 5, row = 9 })) |> Result.map (always ())
                , Level.fromDefinition { withTower | size = { columns = 15, rows = 10 } } |> Result.map Level.size
                )
                    |> Expect.equal ( Err True, Ok { columns = 15, rows = 10 } )
        , rejects "a level with a blank name" BlankLevelName <|
            { base | name = " " }
        , rejects "a level with no units to deploy" NoUnits <|
            { base | units = [] }
        , rejects "a unit listed twice" (UnitListedTwice Ram) <|
            { base | units = [ Ram, Footman, Ram ] }
        , rejects "a command offered twice, which would draw two of its buttons (Phase 10 seed review)" (CommandListedTwice Rally) <|
            { base | commands = [ Rally, Rally ] }
        , Test.test "a level can offer only some units, in its own order" <|
            \_ ->
                Level.fromDefinition { base | units = [ Ram ] }
                    |> Result.map Level.units
                    |> Expect.equal (Ok [ Ram ])
        , Test.test "accepts gates on lane tiles, two or more tiles from the spawn" <|
            \_ ->
                Level.fromDefinition { base | gates = [ { tile = { column = 2, row = 7 }, hp = 100 }, { tile = { column = 8, row = 6 }, hp = 1 } ] }
                    |> Result.map Level.gates
                    |> Expect.equal (Ok [ { tile = { column = 2, row = 7 }, hp = 100 }, { tile = { column = 8, row = 6 }, hp = 1 } ])
        , rejects "a gate off every lane" (GateOffLane { column = 5, row = 5 }) <|
            { base | gates = [ { tile = { column = 5, row = 5 }, hp = 100 } ] }
        , rejects "a gate on a lane's spawn tile" (GateTooCloseToSpawn { column = 0, row = 7 }) <|
            { base | gates = [ { tile = { column = 0, row = 7 }, hp = 100 } ] }
        , rejects "a gate on the tile after the spawn (a unit stopped there would block the spawn)" (GateTooCloseToSpawn { column = 1, row = 7 }) <|
            { base | gates = [ { tile = { column = 1, row = 7 }, hp = 100 } ] }
        , rejects "two gates on one tile" (GatesShareTile { column = 4, row = 7 }) <|
            { base | gates = [ { tile = { column = 4, row = 7 }, hp = 100 }, { tile = { column = 4, row = 7 }, hp = 50 } ] }
        , rejects "a gate with no HP" (GateHpBelowOne { column = 4, row = 7 }) <|
            { base | gates = [ { tile = { column = 4, row = 7 }, hp = 0 } ] }
        , Test.test "accepts tar pits on lane tiles, including a spawn tile" <|
            \_ ->
                Level.fromDefinition { base | tarPits = [ { column = 0, row = 7 }, { column = 4, row = 7 }, { column = 8, row = 6 } ] }
                    |> Result.map Level.tarPits
                    |> Expect.equal (Ok [ { column = 0, row = 7 }, { column = 4, row = 7 }, { column = 8, row = 6 } ])
        , rejects "a tar pit off every lane" (TarPitOffLane { column = 5, row = 5 }) <|
            { base | tarPits = [ { column = 5, row = 5 } ] }
        , rejects "two tar pits on one tile" (TarPitsShareTile { column = 4, row = 7 }) <|
            { base | tarPits = [ { column = 4, row = 7 }, { column = 4, row = 7 } ] }
        , rejects "a tar pit on a gate's tile" (TarPitOnGate { column = 4, row = 7 }) <|
            { base | gates = [ { tile = { column = 4, row = 7 }, hp = 100 } ], tarPits = [ { column = 4, row = 7 } ] }
        , Test.test "accepts unit limits for units the level offers; a unit with no limit has none" <|
            \_ ->
                Level.fromDefinition { base | unitLimits = { noLimits | ram = Just 3 } }
                    |> Result.map (\level -> ( Level.unitLimit Ram level, Level.unitLimit Footman level ))
                    |> Expect.equal (Ok ( Just 3, Nothing ))
        , rejects "a limit for a unit the level doesn't offer" (LimitForUnitNotOffered Scout) <|
            { base | unitLimits = { noLimits | scout = Just 2 } }
        , rejects "a limit below 1 (leave the unit out instead)" (UnitLimitBelowOne Ram) <|
            { base | unitLimits = { noLimits | ram = Just 0 } }
        , rejects "a budget goal of 0, which winning alone would reach" GoalBelowOne <|
            { base | goals = { budgetLeft = 0, survivors = 1 } }
        , rejects "a survivors goal of 0" GoalBelowOne <|
            { base | goals = { budgetLeft = 1, survivors = 0 } }
        , rejects "a level with no lanes" NoLanes <|
            { base | lanes = [] }
        , rejects "two lanes with the same name" (DuplicateLaneName "North") <|
            { base | lanes = [ north, { south | name = "North" } ] }
        , rejects "a lane with no legs (it would be zero meters long)" (LaneHasNoLegs "Stub") <|
            { base | lanes = [ { name = "Stub", start = { column = 0, row = 4 }, legs = [] } ], keep = { southWest = { column = 1, row = 4 }, northEast = { column = 1, row = 4 } }, towers = [] }
        , rejects "a blank lane name" BlankLaneName <|
            { base | lanes = [ north, { south | name = "  " } ] }
        , rejects "an empty lane name" BlankLaneName <|
            { base | lanes = [ north, { south | name = "" } ] }
        , rejects "a leg shorter than one tile" (LegShorterThanOneTile "North") <|
            { base | lanes = [ { north | legs = north.legs ++ [ ( East, 0 ) ] }, south ] }
        , Test.test "accepts a lane that starts on any edge of the board" <|
            \_ ->
                [ ( "west", { name = "New", start = { column = 0, row = 4 }, legs = [ ( East, 6 ) ] } )
                , ( "north", { name = "New", start = { column = 7, row = 8 }, legs = [ ( South, 2 ) ] } )
                , ( "south", { name = "New", start = { column = 7, row = 0 }, legs = [ ( North, 2 ) ] } )
                , ( "east", { name = "New", start = { column = 14, row = 4 }, legs = [ ( West, 6 ) ] } )
                ]
                    |> List.filter (\( _, lane ) -> not (isOk (Level.fromDefinition (keepInTheMiddle [ lane ]))))
                    |> List.map Tuple.first
                    |> Expect.equal []
        , Test.test "accepts two lanes that cross at right angles, each walking straight through" <|
            \_ ->
                Level.fromDefinition (keepInTheMiddle crossingLanes)
                    |> Result.map (Level.lanes >> List.map Lane.name)
                    |> Expect.equal (Ok [ "Along", "Down" ])
        , rejects "two lanes that share a tile where one of them turns" (LanesShareTiles "Along" "Turning") <|
            keepInTheMiddle [ along, { name = "Turning", start = { column = 3, row = 8 }, legs = [ ( South, 2 ), ( West, 1 ), ( South, 4 ), ( East, 5 ) ] } ]
        , rejects "two lanes that share a tile where one of them starts" (LanesShareTiles "Along" "Starting") <|
            keepInTheMiddle [ { along | start = { column = 0, row = 0 }, legs = [ ( North, 6 ), ( East, 7 ) ] }, { name = "Starting", start = { column = 0, row = 4 }, legs = [ ( East, 6 ) ] } ]
        , rejects "two lanes that share a tile where one of them ends" (LanesShareTiles "Along" "Ending") <|
            keepInTheMiddle [ { along | legs = [ ( East, 8 ), ( South, 4 ), ( West, 1 ) ] }, { name = "Ending", start = { column = 14, row = 4 }, legs = [ ( West, 6 ) ] } ]
        , rejects "two lanes that cross once cleanly and share another tile badly" (LanesShareTiles "Along" "Down") <|
            keepInTheMiddle [ along, { down | legs = [ ( South, 6 ), ( East, 5 ), ( North, 4 ), ( West, 1 ) ] } ]
        , rejects "a gate where two lanes cross (it would bar both)" (GateOnCrossing { column = 3, row = 6 }) <|
            withGateAt { column = 3, row = 6 } (keepInTheMiddle crossingLanes)
        , Test.test "accepts tar where two lanes cross, and a gate on the tile before it" <|
            \_ ->
                let
                    gated : Definition
                    gated =
                        withGateAt { column = 2, row = 6 } (keepInTheMiddle crossingLanes)
                in
                Level.fromDefinition { gated | tarPits = [ { column = 3, row = 6 } ] }
                    |> isOk
                    |> Expect.equal True
        , Test.test "laneAt finds each crossing lane's own tiles, and no lane on the tile they share (a click there could mean either)" <|
            \_ ->
                Fixtures.build (keepInTheMiddle crossingLanes) <|
                    \level ->
                        [ { column = 2, row = 6 }, { column = 4, row = 6 }, { column = 3, row = 7 }, { column = 3, row = 5 }, { column = 3, row = 6 } ]
                            |> List.map (Level.laneAt level >> Maybe.map Lane.name)
                            |> Expect.equal [ Just "Along", Just "Along", Just "Down", Just "Down", Nothing ]
        , rejects "a lane that starts inside the board, off every edge" (LaneDoesNotStartOnEdge "North") <|
            { base | lanes = [ { north | start = { column = 1, row = 7 }, legs = [ ( East, 7 ), ( South, 2 ), ( East, 5 ) ] }, south ] }
        , rejects "a lane that leaves the board" (LaneLeavesBoard "North") <|
            { base | lanes = [ { north | legs = [ ( North, 2 ), ( East, 8 ), ( South, 4 ), ( East, 5 ) ] }, south ] }
        , rejects "a lane that crosses itself" (LaneCrossesItself "North") <|
            { base | lanes = [ { north | legs = [ ( East, 3 ), ( West, 1 ), ( East, 6 ), ( South, 2 ), ( East, 5 ) ] }, south ] }
        , rejects "a lane that walks into the keep" (LaneEntersKeep "North") <|
            { base | lanes = [ { north | legs = [ ( East, 8 ), ( South, 2 ), ( East, 6 ) ] }, south ] }
        , rejects "a lane that stops short of the keep" (LaneDoesNotReachKeep "North") <|
            { base | lanes = [ { north | legs = [ ( East, 8 ), ( South, 2 ), ( East, 4 ) ] }, south ] }
        , rejects "two lanes that share a tile" (LanesShareTiles "North" "Copy") <|
            { base | lanes = [ north, { north | name = "Copy" }, south ] }
        , rejects "a keep whose corners are the wrong way round" KeepIsEmpty <|
            { base | keep = { southWest = { column = 14, row = 5 }, northEast = { column = 14, row = 3 } } }
        , rejects "a keep that leaves the board" KeepLeavesBoard <|
            { base | keep = { southWest = { column = 14, row = 3 }, northEast = { column = 15, row = 5 } } }
        , rejects "keep HP of 0" KeepHpBelowOne <|
            { base | keepHp = 0 }
        , rejects "a negative budget" NegativeBudget <|
            { base | budget = -1 }
        , rejects "a tower off the board" (TowerOffBoard { column = -1, row = 0 }) <|
            { base | towers = base.towers ++ [ { tile = { column = -1, row = 0 }, kind = Archer, rank = RankOne } ] }
        , rejects "a tower on a lane" (TowerOnLane { column = 4, row = 7 }) <|
            { base | towers = base.towers ++ [ { tile = { column = 4, row = 7 }, kind = Archer, rank = RankOne } ] }
        , rejects "a tower on the keep" (TowerOnKeep { column = 14, row = 4 }) <|
            { base | towers = base.towers ++ [ { tile = { column = 14, row = 4 }, kind = Archer, rank = RankOne } ] }
        , rejects "two towers on one tile" (TowersShareTile { column = 3, row = 6 }) <|
            { base | towers = base.towers ++ [ { tile = { column = 3, row = 6 }, kind = Archer, rank = RankOne } ] }
        , rejects "a later wave's tower on a lane" (TowerOnLane { column = 4, row = 7 }) <|
            { base | waves = [ { budget = 50, reserve = [], towers = [ { tile = { column = 4, row = 7 }, kind = Archer, rank = RankOne } ] } ] }
        , rejects "a later wave's tower off the board" (TowerOffBoard { column = 20, row = 0 }) <|
            { base | waves = [ { budget = 50, reserve = [], towers = [ { tile = { column = 20, row = 0 }, kind = Archer, rank = RankOne } ] } ] }
        , rejects "a later wave's tower on the keep" (TowerOnKeep { column = 14, row = 4 }) <|
            { base | waves = [ { budget = 50, reserve = [], towers = [ { tile = { column = 14, row = 4 }, kind = Archer, rank = RankOne } ] } ] }
        , rejects "a later wave's tower on a first-wave tower's tile" (TowersShareTile { column = 3, row = 6 }) <|
            { base | waves = [ { budget = 50, reserve = [], towers = [ { tile = { column = 3, row = 6 }, kind = Ballista, rank = RankOne } ] } ] }
        , rejects "two later waves' towers on one tile" (TowersShareTile { column = 1, row = 4 }) <|
            { base
                | waves =
                    [ { budget = 50, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Archer, rank = RankOne } ] }
                    , { budget = 50, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Archer, rank = RankOne } ] }
                    ]
            }
        , rejects "a reserve tower with no tile for one of the lanes" (ReserveMissesLane "South") <|
            { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ) ] } ] } ] }
        , rejects "a reserve tower with two tiles for one lane" (ReserveListsLaneTwice "North") <|
            { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ), ( "South", { column = 2, row = 4 } ), ( "North", { column = 3, row = 4 } ) ] } ] } ] }
        , rejects "a reserve tower with a tile for a lane the level doesn't have" (ReserveForUnknownLane "East") <|
            { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ), ( "South", { column = 2, row = 4 } ), ( "East", { column = 3, row = 4 } ) ] } ] } ] }
        , rejects "a reserve tower that may land on a lane, whichever lane it answers" (TowerOnLane { column = 4, row = 7 }) <|
            { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ), ( "South", { column = 4, row = 7 } ) ] } ] } ] }
        , rejects "a reserve tower that may land on a first-wave tower's tile" (TowersShareTile { column = 3, row = 6 }) <|
            { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 3, row = 6 } ), ( "South", { column = 1, row = 4 } ) ] } ] } ] }
        , Test.test "accepts a reserve tower with a tile for each lane" <|
            \_ ->
                Level.fromDefinition { base | waves = [ { budget = 50, towers = [], reserve = [ { kind = Archer, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ), ( "South", { column = 2, row = 4 } ) ] } ] } ] }
                    |> isOk
                    |> Expect.equal True
        , rejects "a negative budget for a later wave, naming the wave" (NegativeWaveBudget 3) <|
            { base | waves = [ { budget = 0, reserve = [], towers = [] }, { budget = -1, reserve = [], towers = [] } ] }
        , Test.test "accepts a level with a later wave, and gives its waves back" <|
            \_ ->
                Level.fromDefinition { base | waves = [ { budget = 60, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Archer, rank = RankOne } ] } ] }
                    |> Result.map Level.waves
                    |> Expect.equal (Ok [ { budget = 60, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Archer, rank = RankOne } ] } ])
        , Test.test "every built-in level but Reinforcements, The Reserve and The Last Keep has a single assault" <|
            \_ ->
                Levels.all
                    |> List.filter (\level -> not (List.isEmpty (Level.waves level)))
                    |> List.map Level.name
                    |> Expect.equal [ "Reinforcements", "The Reserve", "The Last Keep" ]
        , Test.test "describes problems in plain English, naming the lane or tile" <|
            \_ ->
                [ TowerOnLane { column = 4, row = 7 }, LanesShareTiles "North" "Copy", LaneDoesNotStartOnEdge "North", GateOnCrossing { column = 3, row = 6 }, KeepHpBelowOne, LaneHasNoLegs "Stub", BlankLaneName, BlankLevelName, NoUnits, UnitListedTwice Ram, CommandListedTwice Rally, GateOffLane { column = 5, row = 5 }, GateTooCloseToSpawn { column = 1, row = 7 }, GatesShareTile { column = 4, row = 7 }, GateHpBelowOne { column = 4, row = 7 }, TarPitOffLane { column = 5, row = 5 }, TarPitsShareTile { column = 4, row = 7 }, TarPitOnGate { column = 4, row = 7 }, LimitForUnitNotOffered Scout, UnitLimitBelowOne Ram, NegativeWaveBudget 2, ReserveMissesLane "North", ReserveListsLaneTwice "North", ReserveForUnknownLane "East" ]
                    |> List.map Level.describeProblem
                    |> Expect.equal
                        [ "A tower at (4, 7) stands on a lane."
                        , "Lanes North and Copy share a tile other than by crossing straight over each other."
                        , "Lane North doesn't start on an edge of the board."
                        , "A gate at (3, 6) stands where two lanes cross."
                        , "The keep needs at least 1 HP."
                        , "Lane Stub has no legs, so it would be zero meters long."
                        , "A lane has a blank name."
                        , "The level has a blank name."
                        , "The level offers no units to deploy."
                        , "The level lists Ram more than once."
                        , "The level offers Rally more than once."
                        , "A gate at (5, 5) isn't on a lane."
                        , "A gate at (1, 7) is less than two tiles from its lane's spawn."
                        , "More than one gate stands at (4, 7)."
                        , "A gate at (4, 7) needs at least 1 HP."
                        , "A tar pit at (5, 5) isn't on a lane."
                        , "More than one tar pit lies at (4, 7)."
                        , "A tar pit at (4, 7) lies under a gate."
                        , "The level limits Scout, which it doesn't offer."
                        , "The level limits Ram to fewer than 1; leave Ram out of the units instead."
                        , "Wave 2's budget can't be negative."
                        , "A reserve tower has no tile for lane North."
                        , "A reserve tower has more than one tile for lane North."
                        , "A reserve tower has a tile for East, which isn't a lane of the level."
                        ]
        , Test.test "keepTowers filters every wave's towers, not just the first wave's" <|
            \_ ->
                Level.keepTowers (always False) Levels.reinforcements
                    |> (\level -> ( Level.towers level, List.concatMap .towers (Level.waves level), List.map .budget (Level.waves level) ))
                    |> Expect.equal ( [], [], [ 120 ] )
        , Test.fuzz2 Fuzz.int (Fuzz.listOfLength 6 Fuzz.bool) "withBudget and keepTowers always give a valid level" <|
            \amount keeps ->
                let
                    keptTiles : List Tile
                    keptTiles =
                        List.map2 Tuple.pair keeps base.towers
                            |> List.filter Tuple.first
                            |> List.map (Tuple.second >> .tile)

                    changed : Level.Level
                    changed =
                        Levels.twoRoads
                            |> Level.withBudget amount
                            |> Level.keepTowers (\site -> List.member site.tile keptTiles)
                in
                Level.fromDefinition (Level.definition changed)
                    |> Expect.equal (Ok changed)
        , Test.fuzzWith { runs = 300, distribution = acceptedAndRejected } definitionFuzzer "accepts exactly the definitions that follow the rules" <|
            \definition ->
                isOk (Level.fromDefinition definition)
                    |> Expect.equal (followsTheRules definition)
        ]


rejects : String -> Problem -> Definition -> Test
rejects description problem definition =
    Test.test ("rejects " ++ description) <|
        \_ ->
            case Level.fromDefinition definition of
                Ok _ ->
                    Expect.fail "accepted it"

                Err found ->
                    List.member problem found
                        |> Expect.equal True
                        |> Expect.onFail
                            ("rejected it, but without \"" ++ Level.describeProblem problem ++ "\" (found: " ++ String.join " " (List.map Level.describeProblem found) ++ ")")


forEachLane : String -> (Lane -> Expect.Expectation) -> Test
forEachLane description check =
    Test.describe ("every lane " ++ description)
        (List.map (\lane -> Test.test (Lane.name lane) (\_ -> check lane)) (Level.lanes Levels.twoRoads))


isNeighbor : Tile -> Tile -> Bool
isNeighbor one other =
    abs (one.column - other.column) + abs (one.row - other.row) == 1


{-| On the fixed level's board (15 x 9).
-}
isOnBoard : Tile -> Bool
isOnBoard =
    isOnBoardOf base.size


isOnBoardOf : Board.Size -> Tile -> Bool
isOnBoardOf size { column, row } =
    column >= 0 && column < size.columns && row >= 0 && row < size.rows


unique : List Tile -> List Tile
unique tiles =
    List.foldl
        (\tile acc ->
            if List.member tile acc then
                acc

            else
                tile :: acc
        )
        []
        tiles



-- CHECKING DEFINITIONS


base : Definition
base =
    Level.definition Levels.twoRoads


north : Lane.Definition
north =
    laneNamed "North"


south : Lane.Definition
south =
    laneNamed "South"


laneNamed : String -> Lane.Definition
laneNamed name =
    base.lanes
        |> List.filter (\lane -> lane.name == name)
        |> List.head
        |> Maybe.withDefault { name = "missing", start = { column = 0, row = 0 }, legs = [] }


{-| A level on today's board with its keep in the middle, (7, 3) to
(7, 5), no towers, and these lanes, to try ways in from every edge.
-}
keepInTheMiddle : List Lane.Definition -> Definition
keepInTheMiddle lanes =
    { base
        | keep = { southWest = { column = 7, row = 3 }, northEast = { column = 7, row = 5 } }
        , towers = []
        , lanes = lanes
    }


withGateAt : Tile -> Definition -> Definition
withGateAt tile definition =
    { definition | gates = [ { tile = tile, hp = 100 } ] }


{-| `along` comes in from the west and `down` from the north; they cross
at (3, 6).
-}
crossingLanes : List Lane.Definition
crossingLanes =
    [ along, down ]


along : Lane.Definition
along =
    { name = "Along", start = { column = 0, row = 6 }, legs = [ ( East, 7 ) ] }


down : Lane.Definition
down =
    { name = "Down", start = { column = 3, row = 8 }, legs = [ ( South, 6 ), ( East, 4 ) ] }


isOk : Result error value -> Bool
isOk result =
    case result of
        Ok _ ->
            True

        Err _ ->
            False


{-| The rules a level must follow, written out again here without looking at
how `fromDefinition` does it.
-}
followsTheRules : Definition -> Bool
followsTheRules definition =
    let
        onThisBoard : Tile -> Bool
        onThisBoard =
            isOnBoardOf definition.size

        keepArea : List Tile
        keepArea =
            List.concatMap
                (\row ->
                    List.range definition.keep.southWest.column definition.keep.northEast.column
                        |> List.map (\column -> { column = column, row = row })
                )
                (List.range definition.keep.southWest.row definition.keep.northEast.row)

        laneArea : List Tile
        laneArea =
            List.concatMap walk definition.lanes

        towerTiles : List Tile
        towerTiles =
            List.map .tile (definition.towers ++ List.concatMap .towers definition.waves)
                ++ List.map Tuple.second (List.concatMap .tiles reserves)

        reserves : List Level.ReserveTower
        reserves =
            List.concatMap .reserve definition.waves

        -- Every step through a tile, as the tiles before and after it on
        -- that lane (none before a lane's first tile or after its last).
        visits : Tile -> List ( Maybe Tile, Maybe Tile )
        visits tile =
            definition.lanes
                |> List.concatMap
                    (\lane ->
                        let
                            tiles : List Tile
                            tiles =
                                walk lane
                        in
                        List.map3 (\before here after -> ( here, ( before, after ) ))
                            (Nothing :: List.map Just tiles)
                            tiles
                            (List.map Just (List.drop 1 tiles) ++ [ Nothing ])
                    )
                |> List.filter (\( here, _ ) -> here == tile)
                |> List.map Tuple.second

        -- One lane passes west-east (or back) and the other north-south.
        crossesAt : Tile -> Bool
        crossesAt tile =
            case List.map straightAxis (visits tile) of
                [ Just one, Just other ] ->
                    one /= other

                _ ->
                    False

        straightAxis : ( Maybe Tile, Maybe Tile ) -> Maybe String
        straightAxis visit =
            case visit of
                ( Just before, Just after ) ->
                    if before.row == after.row then
                        Just "west-east"

                    else if before.column == after.column then
                        Just "north-south"

                    else
                        Nothing

                _ ->
                    Nothing

        laneIsGood : Lane.Definition -> Bool
        laneIsGood lane =
            let
                tiles : List Tile
                tiles =
                    walk lane
            in
            not (List.isEmpty lane.legs)
                && not (String.isEmpty (String.trim lane.name))
                && List.all (\( _, count ) -> count >= 1) lane.legs
                && (List.member lane.start.column [ 0, definition.size.columns - 1 ] || List.member lane.start.row [ 0, definition.size.rows - 1 ])
                && List.all onThisBoard tiles
                && (List.length (unique tiles) == List.length tiles)
                && List.all identity (List.map2 isNeighbor tiles (List.drop 1 tiles))
                && not (List.any (\tile -> List.member tile keepArea) tiles)
                && (case List.reverse tiles of
                        last :: _ ->
                            List.any (isNeighbor last) keepArea

                        [] ->
                            False
                   )
    in
    not (String.isEmpty (String.trim definition.name))
        && not (List.isEmpty definition.units)
        && (List.length (uniqueUnits definition.units) == List.length definition.units)
        && not (List.isEmpty definition.lanes)
        && (List.length (uniqueStrings (List.map .name definition.lanes)) == List.length definition.lanes)
        && List.all laneIsGood definition.lanes
        && List.all (\tile -> List.length (visits tile) == 1 || crossesAt tile) laneArea
        && not (List.isEmpty keepArea)
        && List.all onThisBoard keepArea
        && (definition.keepHp >= 1)
        && (definition.budget >= 0)
        && List.all (\wave -> wave.budget >= 0) definition.waves
        && List.all (\tower -> List.sort (List.map Tuple.first tower.tiles) == List.sort (List.map .name definition.lanes)) reserves
        && List.all (\tile -> onThisBoard tile && not (List.member tile laneArea) && not (List.member tile keepArea)) towerTiles
        && (List.length (unique towerTiles) == List.length towerTiles)
        && List.all (\gate -> gate.hp >= 1 && List.any (\lane -> List.member gate.tile (List.drop 2 (walk lane))) definition.lanes && List.length (visits gate.tile) == 1) definition.gates
        && (List.length (unique (List.map .tile definition.gates)) == List.length definition.gates)
        && List.all (\tile -> List.member tile laneArea && not (List.member tile (List.map .tile definition.gates))) definition.tarPits
        && (List.length (unique definition.tarPits) == List.length definition.tarPits)
        && List.all
            (\( kind, limit ) ->
                case limit of
                    Just most ->
                        most >= 1 && List.member kind definition.units

                    Nothing ->
                        True
            )
            -- Written out here, not with Level's own lookup, so the two can disagree.
            [ ( Footman, definition.unitLimits.footman )
            , ( Ram, definition.unitLimits.ram )
            , ( Scout, definition.unitLimits.scout )
            , ( Shieldbearer, definition.unitLimits.shieldbearer )
            , ( Sapper, definition.unitLimits.sapper )
            , ( Catapult, definition.unitLimits.catapult )
            , ( Priest, definition.unitLimits.priest )
            ]


{-| The tiles a lane covers, worked out one step at a time (on purpose not
with `Lane.tiles`, so the two can disagree).
-}
walk : Lane.Definition -> List Tile
walk lane =
    lane.legs
        |> List.concatMap (\( heading, count ) -> List.repeat (max 0 count) heading)
        |> List.foldl
            (\heading ( { column, row }, visited ) ->
                let
                    next : Tile
                    next =
                        case heading of
                            North ->
                                { column = column, row = row + 1 }

                            South ->
                                { column = column, row = row - 1 }

                            East ->
                                { column = column + 1, row = row }

                            West ->
                                { column = column - 1, row = row }
                in
                ( next, next :: visited )
            )
            ( lane.start, [ lane.start ] )
        |> Tuple.second
        |> List.reverse


uniqueStrings : List String -> List String
uniqueStrings items =
    List.foldl
        (\item acc ->
            if List.member item acc then
                acc

            else
                item :: acc
        )
        []
        items


uniqueUnits : List UnitKind -> List UnitKind
uniqueUnits items =
    List.foldl
        (\item acc ->
            if List.member item acc then
                acc

            else
                item :: acc
        )
        []
        items


acceptedAndRejected : Test.Distribution Definition
acceptedAndRejected =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 15, "accepted", Level.fromDefinition >> isOk )
        , ( Test.Distribution.atLeast 15, "rejected", Level.fromDefinition >> isOk >> not )
        ]


{-| The fixed level with one or two random changes: a tower moved or
added, the keep moved, a lane redrawn or renamed, new keep HP or budget, a
new level name, a new list of units, new gates, new tar pits, or new
unit limits.
Many results are still valid and many aren't.
-}
definitionFuzzer : Fuzzer Definition
definitionFuzzer =
    Fuzz.listOfLengthBetween 1 2 changeFuzzer
        |> Fuzz.map (List.foldl (<|) base)


changeFuzzer : Fuzzer (Definition -> Definition)
changeFuzzer =
    let
        nearBoard : Fuzzer Tile
        nearBoard =
            Fuzz.map2 Tile (Fuzz.intRange -1 (base.size.columns + 1)) (Fuzz.intRange -1 (base.size.rows + 1))

        -- Mostly on the board, sometimes just off it.
        towerTile : Fuzzer Tile
        towerTile =
            Fuzz.frequency
                [ ( 3, Fuzz.map2 Tile (Fuzz.intRange 0 (base.size.columns - 1)) (Fuzz.intRange 0 (base.size.rows - 1)) )
                , ( 1, nearBoard )
                ]

        legFuzzer : Fuzzer ( Heading, Int )
        legFuzzer =
            Fuzz.pair (Fuzz.oneOfValues [ North, East, South, West ]) (Fuzz.intRange 0 9)

        -- Ways in from the north, south and east edges: some valid, some
        -- crossing the other lane cleanly, some overlapping it.
        otherEdges : Fuzzer { start : Tile, legs : List ( Heading, Int ) }
        otherEdges =
            Fuzz.oneOf
                [ Fuzz.oneOfValues
                    [ { start = { column = 14, row = 8 }, legs = [ ( South, 2 ) ] }
                    , { start = { column = 14, row = 0 }, legs = [ ( North, 2 ) ] }
                    , { start = { column = 12, row = 8 }, legs = [ ( South, 4 ), ( East, 1 ) ] }
                    , { start = { column = 13, row = 8 }, legs = [ ( South, 4 ) ] }
                    ]
                , Fuzz.map3 (\column southward eastward -> { start = { column = column, row = 8 }, legs = [ ( South, southward ), ( East, eastward ) ] })
                    (Fuzz.intRange 6 13)
                    (Fuzz.intRange 1 6)
                    (Fuzz.intRange 1 6)
                ]

        -- Mostly one tile for each of the base level's lanes, sometimes
        -- a lane missing, listed twice or unknown.
        reserveFuzzer : Fuzzer (List Level.ReserveTower)
        reserveFuzzer =
            Fuzz.frequency
                [ ( 2, Fuzz.constant [] )
                , ( 2, Fuzz.map2 (\one other -> [ { kind = Ballista, rank = RankOne, tiles = [ ( "North", one ), ( "South", other ) ] } ]) towerTile towerTile )
                , ( 1, Fuzz.map (\tiles -> [ { kind = Ballista, rank = RankOne, tiles = tiles } ]) (Fuzz.listOfLengthBetween 0 3 (Fuzz.pair (Fuzz.oneOfValues [ "North", "South", "East" ]) towerTile)) )
                ]

        mapLane : Int -> (Lane.Definition -> Lane.Definition) -> Definition -> Definition
        mapLane index f definition =
            { definition
                | lanes =
                    List.indexedMap
                        (\i lane ->
                            if i == index then
                                f lane

                            else
                                lane
                        )
                        definition.lanes
            }
    in
    Fuzz.frequency
        [ ( 4
          , Fuzz.map2
                (\index tile d ->
                    { d
                        | towers =
                            List.indexedMap
                                (\i site ->
                                    if i == index then
                                        { tile = tile, kind = Archer, rank = RankOne }

                                    else
                                        site
                                )
                                d.towers
                    }
                )
                (Fuzz.intRange 0 5)
                towerTile
          )
        , ( 3, Fuzz.map (\tile d -> { d | towers = d.towers ++ [ { tile = tile, kind = Archer, rank = RankOne } ] }) towerTile )
        , ( 2, Fuzz.map2 (\sw ne d -> { d | keep = { southWest = sw, northEast = ne } }) nearBoard nearBoard )
        , ( 1, Fuzz.map (\tile d -> { d | keep = { southWest = tile, northEast = { tile | row = tile.row + 2 } } }) nearBoard )
        , ( 2
          , Fuzz.map3 (\index start legs -> mapLane index (\lane -> { lane | start = start, legs = legs }))
                (Fuzz.intRange 0 1)
                nearBoard
                (Fuzz.listOfLengthBetween 0 4 legFuzzer)
          )
        , ( 3
          , Fuzz.map2 (\index entry -> mapLane index (\lane -> { lane | start = entry.start, legs = entry.legs }))
                (Fuzz.intRange 0 1)
                otherEdges
          )
        , ( 1, Fuzz.map2 (\index name -> mapLane index (\lane -> { lane | name = name })) (Fuzz.intRange 0 1) (Fuzz.oneOfValues [ "North", "South", "East", "", " " ]) )
        , ( 2, Fuzz.map (\hp d -> { d | keepHp = hp }) (Fuzz.intRange -2 300) )
        , ( 2, Fuzz.map (\amount d -> { d | budget = amount }) (Fuzz.intRange -5 500) )
        , ( 1, Fuzz.map (\name d -> { d | name = name }) (Fuzz.oneOfValues [ "Two Roads", "", " ", "x" ]) )
        , ( 2, Fuzz.map (\units d -> { d | units = units }) (Fuzz.listOfLengthBetween 0 3 (Fuzz.oneOfValues [ Footman, Ram ])) )
        , ( 3
          , Fuzz.map (\gates d -> { d | gates = gates })
                (Fuzz.listOfLengthBetween 0
                    2
                    (Fuzz.map2 (\tile hp -> { tile = tile, hp = hp })
                        -- Mostly lane tiles (some near a spawn), sometimes anywhere.
                        (Fuzz.frequency [ ( 3, Fuzz.oneOfValues (List.concatMap walk base.lanes) ), ( 1, towerTile ) ])
                        (Fuzz.intRange -1 200)
                    )
                )
          )
        , ( 3
          , Fuzz.map3 (\footman ram scout d -> { d | unitLimits = { noLimits | footman = footman, ram = ram, scout = scout } })
                (Fuzz.maybe (Fuzz.intRange -1 5))
                (Fuzz.maybe (Fuzz.intRange -1 5))
                (Fuzz.maybe (Fuzz.intRange -1 5))
          )
        , ( 3
          , Fuzz.map (\waves d -> { d | waves = waves })
                (Fuzz.listOfLengthBetween 0
                    2
                    (Fuzz.map3 (\amount tiles reserve -> { budget = amount, towers = List.map (\tile -> { tile = tile, kind = Archer, rank = RankOne }) tiles, reserve = reserve })
                        (Fuzz.intRange -2 100)
                        (Fuzz.listOfLengthBetween 0 2 towerTile)
                        reserveFuzzer
                    )
                )
          )
        , ( 3
          , Fuzz.map (\pits d -> { d | tarPits = pits })
                (Fuzz.listOfLengthBetween 0
                    3
                    -- Mostly lane tiles, sometimes anywhere; one change can
                    -- also add gates on the same tiles.
                    (Fuzz.frequency [ ( 4, Fuzz.oneOfValues (List.concatMap walk base.lanes) ), ( 1, towerTile ) ])
                )
          )
        ]

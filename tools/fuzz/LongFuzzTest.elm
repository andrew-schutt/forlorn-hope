module LongFuzzTest exposing (suite)

{-| The weekly long fuzz run's own games (Phase 7, item 3): longer and
more crowded than the ones the normal check can afford. `run.sh` copies
this file into `tests/` for one run, beside every other test (which that
run plays with `--fuzz 2000`).

It checks the same invariants as `Game.AllLevelsFuzzTest`
(`Support.Invariants`): in 300 games on each level with waves
(Reinforcements, and `GameFuzzTest`'s three-wave level, whose own wave
tests fix their runs at 30, which `--fuzz` can't raise), and in two kinds
of game on every shipped level:

  - **Rich:** a budget for 240 of the level's cheapest unit, and 9000
    ticks a wave. Random games on the shipped levels never put more than
    about 56 units on the field at once (measured 2026-12-12): units enter
    a lane 0.75 m apart, and a big army takes the keep in about 1000
    ticks.
  - **Siege:** on each level with gates, only the roads that have one,
    no towers, gates that can't break (100 000 HP) and a budget for 600
    of the cheapest unit. Units pile up in front of the gates, so the
    field reaches its cap of `Battle.maxUnitsOnField` and units wait to
    enter: the late-game states the roadmap asked to explore. (With an
    open road too, units on it took the keep before the field filled.)

Runs are fixed (they ignore `--fuzz`), so the run's length stays
predictable.

-}

import Expect
import Game
import Game.Battle as Battle
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Tower as Tower
import Game.Unit as Unit
import Random
import Support.Fixtures as Fixtures
import Support.Invariants as Invariants exposing (Campaign)
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "long fuzz run"
        [ Test.test "the sieges are accepted and built as meant: no towers, unbreakable gates on every road" <|
            \_ ->
                gateLevels
                    |> List.filter
                        (\level ->
                            Fixtures.accept (siege level)
                                |> Result.map
                                    (\sieged ->
                                        List.isEmpty (Level.towers sieged)
                                            && List.all (\gate -> gate.hp == 100000) (Level.gates sieged)
                                            && List.length (Level.lanes sieged)
                                            == List.length (Level.gates sieged)
                                    )
                                |> (/=) (Ok True)
                        )
                    |> List.map Level.name
                    |> Expect.equal []
        , Test.test "the wave level is accepted and built as meant" <|
            \_ ->
                Fixtures.accept waveLevel
                    |> Result.map (\level -> ( List.length (Level.waves level), Level.units level ))
                    |> Expect.equal (Ok ( 2, Unit.all ))
        , Test.describe "waves: invariants hold in every state, across the breaks, in many games"
            (Fixtures.describe "Two Roads, three waves" waveLevel (\level -> [ wavesHold level ])
                :: List.map wavesHold (List.filter (\level -> not (List.isEmpty (Level.waves level))) Levels.all)
            )
        , Test.describe "rich games: invariants hold in every state"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = 10, distribution = Test.noDistribution } (Invariants.campaignFuzzer 9000 (rich level)) (Level.name level) <|
                        \campaign ->
                            Invariants.firstProblem (rich level) campaign
                                |> Expect.equal Nothing
                )
                Levels.all
            )
        , Test.describe "sieges: invariants hold in every state, and the field fills"
            (List.map
                (\level ->
                    Fixtures.describe (Level.name level) (siege level) <|
                        \sieged ->
                            [ Test.fuzzWith { runs = 20, distribution = fills sieged } (Invariants.campaignFuzzer 9000 sieged) "as a siege" <|
                                \campaign ->
                                    Invariants.firstProblem sieged campaign
                                        |> Expect.equal Nothing
                            ]
                )
                gateLevels
            )
        ]


wavesHold : Level -> Test
wavesHold level =
    Test.fuzzWith { runs = 300, distribution = Test.noDistribution } (Invariants.campaignFuzzer 3000 level) (Level.name level) <|
        \campaign ->
            Invariants.firstProblem level campaign
                |> Expect.equal Nothing


gateLevels : List Level
gateLevels =
    List.filter (\level -> not (List.isEmpty (Level.gates level))) Levels.all


{-| `GameFuzzTest`'s three-wave level (Two Roads with every unit, two tar
pits, and two more waves of towers), here with many more games: its own
wave tests set their runs (30), so `--fuzz` can't raise them.
-}
waveLevel : Level.Definition
waveLevel =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Two Roads, three waves"
                    , units = Unit.all
                    , tarPits = [ { column = 4, row = 7 }, { column = 5, row = 2 } ]
                    , waves =
                        [ { budget = 80, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Tower.Ballista }, { tile = { column = 12, row = 4 }, kind = Tower.Archer } ] }
                        , { budget = 40, reserve = [ { kind = Tower.Archer, tiles = [ ( "North", { column = 9, row = 7 } ), ( "South", { column = 7, row = 2 } ) ] } ], towers = [ { tile = { column = 13, row = 7 }, kind = Tower.Archer } ] }
                        ]
                }
           )


rich : Level -> Level
rich level =
    Level.withBudget (cheapest level * 240) level


siege : Level -> Level.Definition
siege level =
    Level.definition (Level.keepTowers (always False) level)
        |> (\definition ->
                { definition
                    | budget = cheapest level * 600
                    , gates = List.map (\gate -> { gate | hp = 100000 }) definition.gates
                    , lanes = List.filter (\lane -> List.any (\gate -> List.member gate.tile (Lane.tiles (Lane.fromDefinition lane))) definition.gates) definition.lanes
                }
           )


cheapest : Level -> Int
cheapest level =
    Level.units level |> List.map (\kind -> (Unit.stats kind).cost) |> List.minimum |> Maybe.withDefault 1


{-| Most sieges fill the field to its cap.
-}
fills : Level -> Test.Distribution Campaign
fills level =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 30, "the field reaches its cap", reachesCap level ) ]


{-| After the first wave's ticks the field is full. (With no towers and
gates that can't break, nothing on it dies or reaches the keep.)
-}
reachesCap : Level -> Campaign -> Bool
reachesCap level campaign =
    List.head campaign.armies
        |> Maybe.withDefault []
        |> List.foldl (\( kind, lane ) -> Game.deploy kind lane) (Game.init level (Random.initialSeed 2026))
        |> Game.startAssault
        |> Game.steps campaign.ticksPerWave
        |> Game.units
        |> List.length
        |> (\onField -> onField >= Battle.maxUnitsOnField)

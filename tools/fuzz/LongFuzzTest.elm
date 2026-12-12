module LongFuzzTest exposing (suite)

{-| The weekly long fuzz run's own games (Phase 7, item 3): longer and
more crowded than the ones the normal check can afford. `run.sh` copies
this file into `tests/` for one run, beside every other test (which that
run plays with `--fuzz 2000`).

It checks the same invariants as `Game.AllLevelsFuzzTest`
(`Support.Invariants`), in two kinds of game on every shipped level:

  - **Rich:** a budget for 240 of the level's cheapest unit, and 9000
    ticks a wave. Random games on the shipped levels never put more than
    about 56 units on the field at once (measured 2026-12-12): units enter
    a lane 0.75 m apart, and a big army takes the keep in about 1000
    ticks.
  - **Siege:** on each level with gates, only the roads that have one,
    no towers, gates that can't break (100 000 HP) and a budget for 600
    of the cheapest unit. Units pile up in front of the gates, so the
    field reaches its cap of `Game.maxUnitsOnField` and units wait to
    enter: the late-game states the roadmap asked to explore. (With an
    open road too, units on it took the keep before the field filled.)

Runs are fixed (they ignore `--fuzz`), so the run's length stays
predictable.

-}

import Expect
import Game
import Game.Level as Level exposing (Level)
import Game.Unit as Unit
import Random
import Support.Invariants as Invariants exposing (Campaign)
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "long fuzz run"
        [ Test.describe "rich games: invariants hold in every state"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = 10, distribution = Test.noDistribution } (Invariants.campaignFuzzer 9000 (rich level)) (Level.name level) <|
                        \campaign ->
                            Invariants.firstProblem (rich level) campaign
                                |> Expect.equal Nothing
                )
                Level.all
            )
        , Test.describe "sieges: invariants hold in every state, and the field fills"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = 20, distribution = fills (siege level) } (Invariants.campaignFuzzer 9000 (siege level)) (Level.name level) <|
                        \campaign ->
                            Invariants.firstProblem (siege level) campaign
                                |> Expect.equal Nothing
                )
                (List.filter (\level -> not (List.isEmpty (Level.gates level))) Level.all)
            )
        ]


rich : Level -> Level
rich level =
    Level.withBudget (cheapest level * 240) level


siege : Level -> Level
siege level =
    Level.definition (Level.keepTowers (always False) level)
        |> (\definition ->
                Level.fromDefinition
                    { definition
                        | budget = cheapest level * 600
                        , gates = List.map (\gate -> { gate | hp = 100000 }) definition.gates
                        , lanes = List.filter (\lane -> List.any (\gate -> List.member gate.tile (Level.laneTiles lane)) definition.gates) definition.lanes
                    }
           )
        |> Result.withDefault level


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
        |> (\onField -> onField >= Game.maxUnitsOnField)

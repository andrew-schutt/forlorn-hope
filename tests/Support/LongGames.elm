module Support.LongGames exposing (Runs, suite)

{-| Long and crowded games. The weekly long fuzz run (Phase 7, item 3;
`tools/fuzz/LongFuzzTest.elm`) plays many of each kind; the normal check
(`Game.LongGamesTest`) plays one or two, so a change to the levels or the
rules that breaks these games shows at once, not a week later. (Phase 11
broke them, and nothing noticed until the weekly run of 2026-12-27.)

It checks the same invariants as `Game.AllLevelsFuzzTest`
(`Support.Invariants`): in games on each level with waves
(Reinforcements, and `GameFuzzTest`'s three-wave level, whose own wave
tests fix their runs at 30, which `--fuzz` can't raise), and in two kinds
of game on every shipped level:

  - **Rich:** a budget for 240 of the level's cheapest unit, and 9000
    ticks a wave. Random games on the shipped levels never put more than
    about 56 units on the field at once (measured 2026-12-12): units enter
    a lane 0.75 m apart, and a big army takes the keep in about 1000
    ticks.
  - **Siege:** on each level with gates, only the roads that have one,
    no towers, gates that can't break (`unbreakable` HP) and a budget for
    300 units of the average cost. Units pile up in front of the gates, so the
    field reaches its cap of `Battle.maxUnitsOnField` and units wait to
    enter: the late-game states the roadmap asked to explore. (With an
    open road too, units on it took the keep before the field filled.)

The runs are given (they ignore `--fuzz`), so the length stays
predictable.

-}

import Expect
import Game
import Game.Battle as Battle
import Game.Board exposing (Tile)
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


{-| How many games to play: on each level with waves, on each level with a
rich budget, and in each siege. With `onlyTicks`, only that many ticks of
each wave are played and checked. Without it all are, and most random sieges
must fill the field, for which elm-test plays over a hundred more of each;
"a siege fills the field" checks one of each either way.
-}
type alias Runs =
    { waves : Int
    , rich : Int
    , siege : Int
    , onlyTicks : Maybe Int
    }


ticksOf : Int -> Maybe Int -> Int
ticksOf wave onlyTicks =
    Maybe.withDefault wave onlyTicks |> min wave


suite : Runs -> Test
suite runs =
    Test.describe "long games"
        [ Test.test "the sieges are accepted and built as meant: no towers, unbreakable gates on every road" <|
            \_ ->
                gateLevels
                    |> List.filter
                        (\level ->
                            Fixtures.accept (siege level)
                                |> Result.map
                                    (\sieged ->
                                        List.isEmpty (Level.towers sieged)
                                            && List.all (\gate -> gate.hp == unbreakable) (Level.gates sieged)
                                            && List.length (Level.lanes sieged)
                                            == List.length (Level.gates sieged)
                                    )
                                |> (/=) (Ok True)
                        )
                    |> List.map Level.name
                    |> Expect.equal []
        , Test.describe "a siege fills the field: the level's units in turn, down its roads in turn"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            Fixtures.accept (siege level)
                                |> Result.map (\sieged -> reachesCap sieged (everyKindInTurn sieged))
                                |> Expect.equal (Ok True)
                )
                gateLevels
            )
        , Test.test "the wave level is accepted and built as meant" <|
            \_ ->
                Fixtures.accept waveLevel
                    |> Result.map (\level -> ( List.length (Level.waves level), Level.units level ))
                    |> Expect.equal (Ok ( 2, Unit.all ))
        , Test.describe "waves: invariants hold in every state, across the breaks, in many games"
            (Fixtures.describe "Two Roads, three waves" waveLevel (\level -> [ wavesHold runs "every game" level ])
                :: List.map (\level -> wavesHold runs (Level.name level) level) (List.filter (\level -> not (List.isEmpty (Level.waves level))) Levels.all)
            )
        , Test.describe "rich games: invariants hold in every state"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = runs.rich, distribution = Test.noDistribution } (Invariants.campaignFuzzer (ticksOf 9000 runs.onlyTicks) (rich level)) (Level.name level) <|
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
                            [ Test.fuzzWith { runs = runs.siege, distribution = fills runs.onlyTicks sieged } (Invariants.campaignFuzzer (ticksOf siegeTicks runs.onlyTicks) sieged) "as a siege" <|
                                \campaign ->
                                    Invariants.firstProblem sieged campaign
                                        |> Expect.equal Nothing
                            ]
                )
                gateLevels
            )
        ]


wavesHold : Runs -> String -> Level -> Test
wavesHold runs name level =
    Test.fuzzWith { runs = runs.waves, distribution = Test.noDistribution } (Invariants.campaignFuzzer (ticksOf 3000 runs.onlyTicks) level) name <|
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
                        [ { budget = 80, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Tower.Ballista, rank = Tower.RankTwo }, { tile = { column = 12, row = 4 }, kind = Tower.Archer, rank = Tower.RankOne } ] }
                        , { budget = 40, reserve = [ { kind = Tower.Archer, rank = Tower.RankTwo, tiles = [ ( "North", { column = 9, row = 7 } ), ( "South", { column = 7, row = 2 } ) ] } ], towers = [ { tile = { column = 13, row = 7 }, kind = Tower.Archer, rank = Tower.RankThree } ] }
                        ]
                }
           )


rich : Level -> Level
rich level =
    Level.withBudget (cheapest level * 240) level


{-| Gate HP that not even hundreds of rams wear down in a game: 100 000 was
enough only while levels limited rams.
-}
unbreakable : Int
unbreakable =
    1000000000


{-| Long enough for every siege to fill the field; The Reserve, with its
slower units, takes a little over 9000.
-}
siegeTicks : Int
siegeTicks =
    10000


siege : Level -> Level.Definition
siege level =
    let
        definition : Level.Definition
        definition =
            Level.definition (Level.keepTowers (always False) level)

        gatedLanes : List Lane.Definition
        gatedLanes =
            List.filter (\lane -> List.any (\gate -> List.member gate.tile (tilesOf lane)) definition.gates) definition.lanes

        tilesOf : Lane.Definition -> List Tile
        tilesOf lane =
            Lane.tiles (Lane.fromDefinition lane)
    in
    { definition
        | budget = averageCost level * 300
        , gates = List.map (\gate -> { gate | hp = unbreakable }) definition.gates
        , lanes = gatedLanes
        , -- Tar on a road that is gone would be off every lane.
          tarPits = List.filter (\tar -> List.any (tilesOf >> List.member tar) gatedLanes) definition.tarPits
    }


averageCost : Level -> Int
averageCost level =
    List.sum (List.map (\kind -> (Unit.stats kind).cost) (Level.units level)) // List.length (Level.units level) + 1


cheapest : Level -> Int
cheapest level =
    Level.units level |> List.map (\kind -> (Unit.stats kind).cost) |> List.minimum |> Maybe.withDefault 1


{-| Most sieges fill the field to its cap, if nobody holds their units back. (The
games themselves also hold up to two roads for a while, so a few more of them
may fall short.)
-}
fills : Maybe Int -> Level -> Test.Distribution Campaign
fills onlyTicks level =
    case onlyTicks of
        Nothing ->
            Test.expectDistribution
                [ ( Test.Distribution.atLeast 30, "the field reaches its cap", .armies >> List.head >> Maybe.withDefault [] >> reachesCap level ) ]

        Just _ ->
            Test.noDistribution


{-| After the first wave's ticks the field is full. (With no towers and
gates that can't break, nothing on it dies or reaches the keep.)
-}
reachesCap : Level -> List ( Unit.UnitKind, Lane.Lane ) -> Bool
reachesCap level army =
    army
        |> List.foldl (\( kind, lane ) -> Game.deploy kind lane) (Game.init level (Random.initialSeed 2026))
        |> Game.startAssault
        |> Game.steps siegeTicks
        |> Game.units
        |> List.length
        |> (\onField -> onField >= Battle.maxUnitsOnField)


everyKindInTurn : Level -> List ( Unit.UnitKind, Lane.Lane )
everyKindInTurn level =
    List.repeat 400 (Level.lanes level)
        |> List.concat
        |> List.map2 (\kind lane -> ( kind, lane )) (List.concat (List.repeat 400 (Level.units level)))

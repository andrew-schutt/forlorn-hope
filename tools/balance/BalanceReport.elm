module BalanceReport exposing (suite)

{-| Balance report: plays fixed armies to the end on each level and prints
who wins. Not part of the test suite; `run.sh` copies this file into `tests/`
for one run and removes it again. It plays games with `Support.Siege`, the
same helper the par-army tests use.

The report is delivered as the "failure" message of a single test, because
that is the only way elm-test prints a computed string.

To check a new level, add it to `levels` with the armies worth trying.

-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Level as Level exposing (Level)
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


type alias LevelReport =
    { name : String
    , level : Level
    , armies : List ( String, Army )
    }


levels : List LevelReport
levels =
    [ { name = "Two Roads (today's level)"
      , level = Level.level
      , armies =
            [ ( "20 footmen, split", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
            , ( "20 footmen, North", List.repeat 20 ( Footman, "North" ) )
            , ( "20 footmen, South", List.repeat 20 ( Footman, "South" ) )
            , ( "6 rams + 2 footmen, split", List.concat (List.repeat 3 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ [ ( Footman, "North" ), ( Footman, "South" ) ] )
            , ( "6 rams + 2 footmen, South", List.repeat 6 ( Ram, "South" ) ++ List.repeat 2 ( Footman, "South" ) )
            , ( "6 rams + 2 footmen, North", List.repeat 6 ( Ram, "North" ) ++ List.repeat 2 ( Footman, "North" ) )
            , ( "3 rams + 11 footmen, South", List.repeat 3 ( Ram, "South" ) ++ List.repeat 11 ( Footman, "South" ) )
            , ( "3 rams + 11 footmen, North", List.repeat 3 ( Ram, "North" ) ++ List.repeat 11 ( Footman, "North" ) )
            ]
      }
    ]


suite : Test
suite =
    Test.test "balance report" <|
        \_ ->
            levels
                |> List.map reportLevel
                |> String.join "\n\n"
                |> (\text -> "BALANCE REPORT (seed 2026 result, then wins over seeds 1-50)\n" ++ text)
                |> Expect.fail


reportLevel : LevelReport -> String
reportLevel { name, level, armies } =
    name
        :: List.map (reportArmy level) armies
        |> String.join "\n"


reportArmy : Level -> ( String, Army ) -> String
reportArmy level ( name, army ) =
    "  "
        ++ String.padRight 28 ' ' name
        ++ String.padRight 17 ' ' (result level army)
        ++ String.fromInt (Siege.winsOver (List.range 1 50) level army)
        ++ "/50 wins"


result : Level -> Army -> String
result level army =
    let
        final : Game.Game
        final =
            Siege.playOut level army (Random.initialSeed 2026)
    in
    case Game.status final of
        Over Victory ->
            "WIN"

        Over Defeat ->
            "lose (keep " ++ String.fromInt (Game.keepHp final) ++ ")"

        _ ->
            "unfinished"

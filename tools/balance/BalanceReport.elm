module BalanceReport exposing (suite)

{-| Balance report: plays a few fixed army compositions to the end against the
real level and prints who wins. Not part of the test suite; `run.sh` copies
this file into `tests/` for one run and removes it again.

The report is delivered as the "failure" message of a single test, because
that is the only way elm-test prints a computed string.

-}

import Expect
import Game exposing (Game, Outcome(..), Status(..))
import Game.Level as Level
import Game.Unit exposing (UnitKind(..))
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.test "balance report" <|
        \_ ->
            strategies
                |> List.map report
                |> String.join "\n"
                |> (\text -> "BALANCE REPORT (seed 2026 result, then wins over seeds 1-50)\n" ++ text)
                |> Expect.fail


strategies : List ( String, List ( UnitKind, String ) )
strategies =
    [ ( "20 footmen, split", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
    , ( "20 footmen, North", List.repeat 20 ( Footman, "North" ) )
    , ( "20 footmen, South", List.repeat 20 ( Footman, "South" ) )
    , ( "6 rams + 2 footmen, split", List.concat (List.repeat 3 [ ( Ram, "North" ), ( Ram, "South" ) ]) ++ [ ( Footman, "North" ), ( Footman, "South" ) ] )
    , ( "6 rams + 2 footmen, South", List.repeat 6 ( Ram, "South" ) ++ List.repeat 2 ( Footman, "South" ) )
    , ( "6 rams + 2 footmen, North", List.repeat 6 ( Ram, "North" ) ++ List.repeat 2 ( Footman, "North" ) )
    , ( "3 rams + 11 footmen, South", List.repeat 3 ( Ram, "South" ) ++ List.repeat 11 ( Footman, "South" ) )
    , ( "3 rams + 11 footmen, North", List.repeat 3 ( Ram, "North" ) ++ List.repeat 11 ( Footman, "North" ) )
    ]


report : ( String, List ( UnitKind, String ) ) -> String
report ( name, orders ) =
    let
        wins : Int
        wins =
            List.range 1 50
                |> List.filter (\seed -> play seed orders == "WIN")
                |> List.length
    in
    "  " ++ String.padRight 28 ' ' name ++ String.padRight 17 ' ' (play 2026 orders) ++ String.fromInt wins ++ "/50 wins"


play : Int -> List ( UnitKind, String ) -> String
play seed orders =
    let
        final : Game
        final =
            List.foldl (\( kind, laneName ) game -> deployTo kind laneName game)
                (Game.init Level.level (Random.initialSeed seed))
                orders
                |> Game.startAssault
                |> Game.steps 20000
    in
    case Game.status final of
        Over Victory ->
            "WIN"

        Over Defeat ->
            "lose (keep " ++ String.fromInt (Game.keepHp final) ++ ")"

        _ ->
            "unfinished"


deployTo : UnitKind -> String -> Game -> Game
deployTo kind laneName game =
    case List.filter (\lane -> lane.name == laneName) (Level.lanes (Game.level game)) of
        lane :: _ ->
            Game.deploy kind lane game

        [] ->
            game

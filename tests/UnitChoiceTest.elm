module UnitChoiceTest exposing (suite)

{-| The unit the deploy buttons send is always one the level offers.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Test exposing (Test)
import UnitChoice


suite : Test
suite =
    Test.describe "UnitChoice"
        [ Test.test "a level starts with its first unit selected" <|
            \_ ->
                Levels.all
                    |> List.map (\level -> UnitChoice.selected (UnitChoice.forLevel level))
                    |> Expect.equal (List.map Level.firstUnit Levels.all)
        , Test.test "selecting a unit the level offers selects it, on every built-in level" <|
            \_ ->
                Levels.all
                    |> List.concatMap
                        (\level ->
                            Level.units level
                                |> List.map (\kind -> ( kind, UnitChoice.forLevel level |> UnitChoice.select kind |> UnitChoice.selected ))
                        )
                    |> List.filter (\( asked, got ) -> asked /= got)
                    |> Expect.equal []
        , Test.test "selecting a unit the level doesn't offer keeps the selection" <|
            \_ ->
                -- The Approach offers footmen only.
                UnitChoice.forLevel Levels.approach
                    |> UnitChoice.select Ram
                    |> UnitChoice.selected
                    |> Expect.equal Footman
        , Test.test "after selecting an offered unit, one not offered keeps it" <|
            \_ ->
                -- Two Roads offers footmen and rams, not scouts.
                UnitChoice.forLevel Levels.twoRoads
                    |> UnitChoice.select Ram
                    |> UnitChoice.select Scout
                    |> UnitChoice.selected
                    |> Expect.equal Ram
        , Test.fuzz2 levelFuzzer (Fuzz.list (Fuzz.oneOfValues Unit.all)) "whatever is selected, the selection is a unit the level offers, and the last offered one asked for" <|
            \level asked ->
                let
                    offered : List UnitKind
                    offered =
                        Level.units level

                    lastOffered : UnitKind
                    lastOffered =
                        asked
                            |> List.filter (\kind -> List.member kind offered)
                            |> List.reverse
                            |> List.head
                            |> Maybe.withDefault (Level.firstUnit level)
                in
                List.foldl UnitChoice.select (UnitChoice.forLevel level) asked
                    |> UnitChoice.selected
                    |> Expect.equal lastOffered
        ]


levelFuzzer : Fuzzer Level
levelFuzzer =
    Fuzz.oneOfValues Levels.all

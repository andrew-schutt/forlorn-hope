module Game.BriefingTest exposing (suite)

{-| A briefing describes the level's threat, not the answer (Phase 10): it
never names a unit to send, it calls lanes by the names on the HUD's
buttons, and Reinforcements says what wave 2 brings.
-}

import Expect
import Game.Lane as Lane
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit as Unit
import Test exposing (Test)


suite : Test
suite =
    Test.describe "level briefings"
        [ Test.test "no briefing names a kind of unit (the units' own descriptions carry the hints)" <|
            \_ ->
                Levels.all
                    |> List.filterMap
                        (\level ->
                            case List.filter (\word -> List.member word unitWords) (words (Level.briefing level)) of
                                [] ->
                                    Nothing

                                named ->
                                    Just ( Level.name level, named )
                        )
                    |> Expect.equal []
        , Test.test "a briefing calls a road north, south, east or west only if the level has a lane of that name" <|
            \_ ->
                Levels.all
                    |> List.filterMap
                        (\level ->
                            let
                                laneNames : List String
                                laneNames =
                                    List.map (Lane.name >> String.toLower) (Level.lanes level)
                            in
                            case List.filter (\word -> List.member word [ "north", "south", "east", "west" ] && not (List.member word laneNames)) (words (Level.briefing level)) of
                                [] ->
                                    Nothing

                                wrong ->
                                    Just ( Level.name level, wrong )
                        )
                    |> Expect.equal []
        , Test.test "The Gatehouse's briefing names both lanes as their buttons do" <|
            \_ ->
                Level.lanes Levels.gatehouse
                    |> List.map (\lane -> ( Lane.name lane, String.contains (Lane.name lane) (Level.briefing Levels.gatehouse) ))
                    |> Expect.equal [ ( "Open", True ), ( "Gated", True ) ]
        , Test.test "Reinforcements' briefing says what wave 2 brings: its budget, and how many towers" <|
            \_ ->
                Level.waveAfter Level.firstWave Levels.reinforcements
                    |> Maybe.map
                        (\( _, wave ) ->
                            ( String.contains (String.fromInt wave.budget) (Level.briefing Levels.reinforcements)
                            , String.contains (numberWord (List.length wave.towers)) (Level.briefing Levels.reinforcements)
                            )
                        )
                    |> Expect.equal (Just ( True, True ))
        , Test.test "The Reserve's briefing says where the reserve goes, and what wave 2 adds to spend" <|
            \_ ->
                [ "reserve", "the road you used most", "300 more" ]
                    |> List.filter (\phrase -> not (String.contains phrase (Level.briefing Levels.theReserve)))
                    |> Expect.equal []
        , Test.test "The Last Keep's briefing names each road's defence, where the reserve goes, and what wave 2 adds to spend" <|
            \_ ->
                [ "West: a gate", "South: tar", "East: a cannon", "reserve beside your busiest road", "340 more" ]
                    |> List.filter (\phrase -> not (String.contains phrase (Level.briefing Levels.lastKeep)))
                    |> Expect.equal []
        ]


{-| The words a briefing would use for a unit: each kind's name and its
plural, lower case ("war priest" gives "priest" and "priests").
-}
unitWords : List String
unitWords =
    Unit.all
        |> List.concatMap
            (\kind ->
                let
                    last : String
                    last =
                        (Unit.stats kind).name
                            |> String.toLower
                            |> String.words
                            |> List.reverse
                            |> List.head
                            |> Maybe.withDefault ""
                in
                [ last, last ++ "s", String.replace "man" "men" last ]
            )


{-| A briefing's words, lower case, without punctuation ("sapper's" gives
"sapper").
-}
words : String -> List String
words text =
    text
        |> String.toLower
        |> String.map
            (\char ->
                if Char.isAlpha char then
                    char

                else
                    ' '
            )
        |> String.words
        |> List.filter (\word -> word /= "s")


numberWord : Int -> String
numberWord n =
    case n of
        1 ->
            "one"

        2 ->
            "two"

        3 ->
            "three"

        4 ->
            "four"

        5 ->
            "five"

        _ ->
            String.fromInt n

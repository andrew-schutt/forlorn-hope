module SavedProgressTest exposing (suite)

{-| The saved progress as it is stored in the browser: a JSON object with a
format version and the won levels' names.
-}

import Expect
import Fuzz
import Game.Campaign as Campaign
import Game.Level as Level
import Json.Decode as Decode
import Json.Encode as Encode
import SavedProgress
import Test exposing (Test)


suite : Test
suite =
    Test.describe "SavedProgress"
        [ Test.test "is stored as a version and the won levels' names" <|
            \_ ->
                SavedProgress.encode [ "The Approach", "Two Roads" ]
                    |> Encode.encode 0
                    |> Expect.equal """{"version":1,"won":["The Approach","Two Roads"]}"""
        , Test.fuzz (Fuzz.list Fuzz.string) "any names read back as they were saved" <|
            \names ->
                SavedProgress.encode names
                    |> Encode.encode 0
                    |> Decode.decodeString SavedProgress.decoder
                    |> Expect.equal (Ok names)
        , Test.fuzz (Fuzz.intRange 0 (List.length Level.all)) "saving the built-in campaign then loading it gives the same campaign" <|
            \wins ->
                let
                    played : Campaign.Campaign
                    played =
                        List.foldl Campaign.recordWin (Campaign.start Level.all) (List.take wins Level.all)
                in
                Campaign.wonNames played
                    |> SavedProgress.encode
                    |> Encode.encode 0
                    |> Decode.decodeString SavedProgress.decoder
                    |> Result.map (\names -> Campaign.restore names (Campaign.start Level.all))
                    |> Expect.equal (Ok played)
        , Test.test "another version isn't read: a later format can't be misread" <|
            \_ ->
                """{"version":2,"won":["The Approach"]}"""
                    |> Decode.decodeString SavedProgress.decoder
                    |> Result.toMaybe
                    |> Expect.equal Nothing
        , Test.test "a value without its version or its names isn't read" <|
            \_ ->
                [ """{"won":["The Approach"]}""", """{"version":1}""", """{"version":1,"won":"The Approach"}""", "null", "[]" ]
                    |> List.filterMap (Decode.decodeString SavedProgress.decoder >> Result.toMaybe)
                    |> Expect.equal []
        ]

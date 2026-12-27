module SavedProgressTest exposing (suite)

{-| The saved progress as it is stored in the browser: a JSON object with a
format version, the won levels' names and their best results.
-}

import Dict
import Expect
import Fuzz
import Game.Armory as Armory exposing (Choice(..), Training(..))
import Game.Campaign as Campaign
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Json.Decode as Decode
import Json.Encode as Encode
import SavedProgress
import Support.Armory exposing (upgradesFuzzer)
import Support.Progress exposing (saved, withReached)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "SavedProgress"
        [ Test.test "is stored as a version, the won levels' names and their best results" <|
            \_ ->
                SavedProgress.encode (saved [ "The Approach", "Two Roads" ] (Dict.singleton "Two Roads" { budgetLeft = 5, survivors = 12 }))
                    |> Encode.encode 0
                    |> Expect.equal """{"version":1,"won":["The Approach","Two Roads"],"best":{"Two Roads":{"budgetLeft":5,"survivors":12}},"goals":{},"army":{}}"""
        , Test.fuzz (Fuzz.list Fuzz.string) "any names read back as they were saved" <|
            \names ->
                SavedProgress.encode (saved names Dict.empty)
                    |> readBack
                    |> Expect.equal (Ok (saved names Dict.empty))
        , Test.fuzz (Fuzz.pair (Fuzz.intRange 0 (List.length Levels.all)) (Fuzz.intRange 0 100)) "saving the built-in campaign then loading it gives the same campaign, best results included" <|
            \( wins, survivors ) ->
                let
                    win : Level.Level -> Campaign.Campaign -> Campaign.Campaign
                    win level =
                        Campaign.recordWin level >> Campaign.recordBest level { budgetLeft = Level.budget level, survivors = survivors }

                    played : Campaign.Campaign
                    played =
                        List.foldl win (Campaign.start Levels.all) (List.take wins Levels.all)
                in
                Campaign.progress played
                    |> SavedProgress.encode
                    |> readBack
                    |> Result.map (\stored -> Campaign.restore stored (Campaign.start Levels.all))
                    |> Expect.equal (Ok played)
        , Test.test "a save from before best results (Phases 9 and 10) still loads its wins" <|
            \_ ->
                """{"version":1,"won":["The Approach"]}"""
                    |> Decode.decodeString SavedProgress.decoder
                    |> Expect.equal (Ok (saved [ "The Approach" ] Dict.empty))
        , Test.test "best results that can't be read are left out, and cost neither the wins nor the other results" <|
            \_ ->
                [ """{"version":1,"won":["A","B"],"best":7}"""
                , """{"version":1,"won":["A","B"],"best":{"A":{"budgetLeft":-1,"survivors":2},"B":{"budgetLeft":3,"survivors":4}}}"""
                ]
                    |> List.map (Decode.decodeString SavedProgress.decoder)
                    |> Expect.equal
                        [ Ok (saved [ "A", "B" ] Dict.empty)
                        , Ok (saved [ "A", "B" ] (Dict.singleton "B" { budgetLeft = 3, survivors = 4 }))
                        ]
        , Test.test "a best result of 0 is a result: a win that spent the whole budget, or lost every unit, reads back" <|
            \_ ->
                SavedProgress.encode (saved [ "A" ] (Dict.singleton "A" { budgetLeft = 0, survivors = 0 }))
                    |> readBack
                    |> Expect.equal (Ok (saved [ "A" ] (Dict.singleton "A" { budgetLeft = 0, survivors = 0 })))
        , Test.test "goals and training are stored by name, and an untrained kind isn't stored" <|
            \_ ->
                SavedProgress.encode trainedProgress
                    |> Encode.encode 0
                    |> Expect.equal """{"version":1,"won":["A"],"best":{},"goals":{"A":{"budgetLeft":true,"survivors":false}},"army":{"footman":["latter"],"ram":["former","latter"]}}"""
        , Test.fuzz upgradesFuzzer "any training reads back as it was saved" <|
            \upgrades ->
                SavedProgress.encode { trainedProgress | upgrades = upgrades }
                    |> readBack
                    |> Expect.equal (Ok { trainedProgress | upgrades = upgrades })
        , Test.test "goals or training that can't be read are left out alone, and cost no win" <|
            \_ ->
                [ """{"version":1,"won":["A"],"goals":7,"army":[]}"""
                , """{"version":1,"won":["A"],"goals":{"B":1,"A":{"budgetLeft":true,"survivors":false}},"army":{"footman":["latter"],"ram":["former","latter"],"scout":["neither"],"priest":["former","former","former"],"dragon":["former"]}}"""
                ]
                    |> List.map (Decode.decodeString SavedProgress.decoder)
                    |> Expect.equal [ Ok (saved [ "A" ] Dict.empty), Ok trainedProgress ]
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


trainedProgress : Campaign.Progress
trainedProgress =
    let
        untrained : Campaign.Progress
        untrained =
            saved [ "A" ] Dict.empty |> withReached (Dict.singleton "A" { budgetLeft = True, survivors = False })
    in
    { untrained
        | upgrades =
            Armory.untrained
                |> Armory.withTraining Footman (OneStep Latter)
                |> Armory.withTraining Ram (TwoSteps Former Latter)
    }


readBack : Encode.Value -> Result Decode.Error Campaign.Progress
readBack =
    Encode.encode 0 >> Decode.decodeString SavedProgress.decoder

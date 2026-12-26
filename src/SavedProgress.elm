module SavedProgress exposing (decoder, encode)

{-| Saved progress as stored in the browser's `localStorage` (by `main.js`,
through the `saveProgress` port):

    {"version":1,"won":["Two Roads"],"best":{"Two Roads":{"budgetLeft":0,"survivors":12}}}

`won` is the names of the won levels, and `best` their best results
(`Game.Campaign.progress`). The version lets a later format be told apart
instead of misread. `best` came later (Phase 11) without a new version:
saves without it still load, and an older copy of the game reads the wins
in new ones.

-}

import Dict exposing (Dict)
import Game.Campaign exposing (Best, Progress)
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode


version : Int
version =
    1


encode : Progress -> Encode.Value
encode progress =
    Encode.object
        [ ( "version", Encode.int version )
        , ( "won", Encode.list Encode.string progress.won )
        , ( "best", Encode.dict identity encodeBest progress.bests )
        ]


encodeBest : Best -> Encode.Value
encodeBest best =
    Encode.object
        [ ( "budgetLeft", Encode.int best.budgetLeft )
        , ( "survivors", Encode.int best.survivors )
        ]


{-| Progress, from a value of this version only. Best results that are
missing or can't be read are left out, one by one, and never cost a win.
-}
decoder : Decoder Progress
decoder =
    Decode.field "version" Decode.int
        |> Decode.andThen
            (\found ->
                if found == version then
                    Decode.map2 Progress
                        (Decode.field "won" (Decode.list Decode.string))
                        (Decode.oneOf [ Decode.field "best" bestsDecoder, Decode.succeed Dict.empty ])

                else
                    Decode.fail ("saved progress version " ++ String.fromInt found ++ ", not " ++ String.fromInt version)
            )


bestsDecoder : Decoder (Dict String Best)
bestsDecoder =
    Decode.dict (Decode.maybe bestDecoder)
        |> Decode.map
            (Dict.toList
                >> List.filterMap (\( name, best ) -> Maybe.map (Tuple.pair name) best)
                >> Dict.fromList
            )


bestDecoder : Decoder Best
bestDecoder =
    Decode.map2 Best
        (Decode.field "budgetLeft" count)
        (Decode.field "survivors" count)


{-| A whole number, 0 or more.
-}
count : Decoder Int
count =
    Decode.int
        |> Decode.andThen
            (\number ->
                if number >= 0 then
                    Decode.succeed number

                else
                    Decode.fail "a count can't be negative"
            )

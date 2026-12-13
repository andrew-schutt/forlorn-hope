module SavedProgress exposing (decoder, encode)

{-| Saved progress as stored in the browser's `localStorage` (by `main.js`,
through the `saveProgress` port): `{"version":1,"won":[names]}`, the names
of the won levels (`Game.Campaign.wonNames`). The version lets a later
format be told apart instead of misread.
-}

import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode


version : Int
version =
    1


encode : List String -> Encode.Value
encode wonNames =
    Encode.object
        [ ( "version", Encode.int version )
        , ( "won", Encode.list Encode.string wonNames )
        ]


{-| The won levels' names, from a value of this version only.
-}
decoder : Decoder (List String)
decoder =
    Decode.field "version" Decode.int
        |> Decode.andThen
            (\found ->
                if found == version then
                    Decode.field "won" (Decode.list Decode.string)

                else
                    Decode.fail ("saved progress version " ++ String.fromInt found ++ ", not " ++ String.fromInt version)
            )

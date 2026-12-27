module SavedProgress exposing (decoder, encode)

{-| Saved progress as stored in the browser's `localStorage` (by `main.js`,
through the `saveProgress` port):

    {"version":1,"won":["Two Roads"],"best":{"Two Roads":{"budgetLeft":0,"survivors":12}},
     "goals":{"Two Roads":{"budgetLeft":false,"survivors":true}},"army":{"ram":["former"]}}

`won` is the names of the won levels, `best` their best results, `goals` the
goals reached on them, and `army` the upgrades chosen, step by step, for each
trained unit kind (`Game.Campaign.progress`). The version lets a later format be told apart
instead of misread. `best` came later (Phase 11), and so did `goals` and
`army` (Phase 12), without a new version: saves without them still load, and
an older copy of the game reads the wins in new ones.

-}

import Dict exposing (Dict)
import Game.Armory as Armory exposing (Choice(..), Training(..), Upgrades)
import Game.Campaign exposing (Best, GoalsReached, Progress)
import Game.Unit as Unit exposing (UnitKind(..))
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
        , ( "goals", Encode.dict identity encodeGoals progress.reached )
        , ( "army", encodeArmy progress.upgrades )
        ]


encodeGoals : GoalsReached -> Encode.Value
encodeGoals reached =
    Encode.object
        [ ( "budgetLeft", Encode.bool reached.budgetLeft )
        , ( "survivors", Encode.bool reached.survivors )
        ]


{-| Each trained kind with the choice made at each step, in order.
-}
encodeArmy : Upgrades -> Encode.Value
encodeArmy upgrades =
    let
        choices : UnitKind -> List Choice
        choices kind =
            case Armory.training kind upgrades of
                Untrained ->
                    []

                OneStep first ->
                    [ first ]

                TwoSteps first second ->
                    [ first, second ]
    in
    Unit.all
        |> List.filter (choices >> List.isEmpty >> not)
        |> List.map (\kind -> ( kindKey kind, Encode.list (choiceKey >> Encode.string) (choices kind) ))
        |> Encode.object


{-| How a save names a kind. Not the name shown to the player, so renaming a
unit loses nobody's training.
-}
kindKey : UnitKind -> String
kindKey kind =
    case kind of
        Footman ->
            "footman"

        Ram ->
            "ram"

        Scout ->
            "scout"

        Shieldbearer ->
            "shieldbearer"

        Sapper ->
            "sapper"

        Catapult ->
            "catapult"

        Priest ->
            "priest"


choiceKey : Choice -> String
choiceKey choice =
    case choice of
        Former ->
            "former"

        Latter ->
            "latter"


encodeBest : Best -> Encode.Value
encodeBest best =
    Encode.object
        [ ( "budgetLeft", Encode.int best.budgetLeft )
        , ( "survivors", Encode.int best.survivors )
        ]


{-| Progress, from a value of this version only. Best results, goals and
training that are missing or can't be read are left out, one by one, and
never cost a win.
-}
decoder : Decoder Progress
decoder =
    Decode.field "version" Decode.int
        |> Decode.andThen
            (\found ->
                if found == version then
                    Decode.map4 Progress
                        (Decode.field "won" (Decode.list Decode.string))
                        (orElse Dict.empty (Decode.field "best" (readable bestDecoder)))
                        (orElse Dict.empty (Decode.field "goals" (readable goalsDecoder)))
                        (orElse Armory.untrained (Decode.field "army" armyDecoder))

                else
                    Decode.fail ("saved progress version " ++ String.fromInt found ++ ", not " ++ String.fromInt version)
            )


orElse : a -> Decoder a -> Decoder a
orElse fallback decoder_ =
    Decode.oneOf [ decoder_, Decode.succeed fallback ]


{-| An object's values by key, leaving out those that can't be read.
-}
readable : Decoder a -> Decoder (Dict String a)
readable one =
    Decode.dict (Decode.maybe one)
        |> Decode.map
            (Dict.toList
                >> List.filterMap (\( name, found ) -> Maybe.map (Tuple.pair name) found)
                >> Dict.fromList
            )


goalsDecoder : Decoder GoalsReached
goalsDecoder =
    Decode.map2 GoalsReached
        (Decode.field "budgetLeft" Decode.bool)
        (Decode.field "survivors" Decode.bool)


armyDecoder : Decoder Upgrades
armyDecoder =
    readable trainingDecoder
        |> Decode.map
            (\trained ->
                List.foldl
                    (\kind -> Armory.withTraining kind (Dict.get (kindKey kind) trained |> Maybe.withDefault Untrained))
                    Armory.untrained
                    Unit.all
            )


trainingDecoder : Decoder Training
trainingDecoder =
    Decode.list choiceDecoder
        |> Decode.andThen
            (\choices ->
                case choices of
                    [] ->
                        Decode.succeed Untrained

                    [ first ] ->
                        Decode.succeed (OneStep first)

                    [ first, second ] ->
                        Decode.succeed (TwoSteps first second)

                    _ ->
                        Decode.fail "a kind has at most two steps"
            )


choiceDecoder : Decoder Choice
choiceDecoder =
    Decode.string
        |> Decode.andThen
            (\key ->
                case List.filter (\choice -> choiceKey choice == key) [ Former, Latter ] of
                    choice :: _ ->
                        Decode.succeed choice

                    [] ->
                        Decode.fail ("no upgrade is called " ++ key)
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

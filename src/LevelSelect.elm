module LevelSelect exposing (Messages, Model, Msg(..), init, telemetry, update, view)

{-| The list of levels: what the game is, how to play, the levels grouped
by chapter with their standing, and resetting saved progress. It has no
game rules: `Main` holds the campaign and passes it in.
-}

import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Random
import Telemetry exposing (Event, Prop(..))


{-| What the list remembers: `seed` is the random state the next level chosen
starts from; `confirmingReset` is whether it is asking "forget your
progress?" after "Reset progress" was clicked. Leaving the list forgets
the question.
-}
type alias Model =
    { seed : Random.Seed
    , confirmingReset : Bool
    }


{-| What the player can do on the list without leaving it.
-}
type Msg
    = AskToResetProgress
    | ResetProgress
    | KeepProgress


{-| The messages the list sends: its own, wrapped by `toSelf`, and choosing
a level, which is for `Main` since it leaves the list.
-}
type alias Messages msg =
    { chooseLevel : Level -> msg
    , toSelf : Msg -> msg
    }


{-| The list as it opens, asking nothing.
-}
init : Random.Seed -> Model
init seed =
    { seed = seed, confirmingReset = False }


{-| Resetting progress takes two steps: ask, then answer.
-}
update : Msg -> Campaign -> Model -> ( Model, Campaign )
update msg campaign model =
    case msg of
        AskToResetProgress ->
            -- Only once something is won (the button shows only then).
            ( { model | confirmingReset = model.confirmingReset || not (List.isEmpty (Campaign.wonNames campaign)) }, campaign )

        ResetProgress ->
            -- Only as the answer to "forget your progress?".
            if model.confirmingReset then
                ( { model | confirmingReset = False }, Campaign.reset campaign )

            else
                ( model, campaign )

        KeepProgress ->
            ( { model | confirmingReset = False }, campaign )


{-| What the player just did on the list, as events, from the message and
the list and campaign before and after it.
-}
telemetry : Msg -> ( Model, Campaign ) -> ( Model, Campaign ) -> List Event
telemetry msg ( before, campaignBefore ) ( after, campaignAfter ) =
    case msg of
        AskToResetProgress ->
            if after.confirmingReset && not before.confirmingReset then
                [ Event "progress.reset_asked" [] ]

            else
                []

        KeepProgress ->
            if before.confirmingReset then
                [ Event "progress.kept" [] ]

            else
                []

        ResetProgress ->
            let
                forgotten : Int
                forgotten =
                    List.length (Campaign.wonNames campaignBefore) - List.length (Campaign.wonNames campaignAfter)
            in
            if forgotten > 0 then
                [ Event "progress.reset" [ ( "levels_forgotten", Whole forgotten ) ] ]

            else
                []


{-| The list of levels (Phase 9): what the game is, how many levels are
won, the next level's briefing (or that every level is won), and the
levels as a compact grid of cards grouped by chapter, small enough for a
1280 x 720 window. A locked level shows its name but never its briefing,
which could give away its answer; a won level's briefing is its card's
tooltip.
-}
view : Messages msg -> Model -> Campaign -> Html msg
view messages list campaign =
    let
        standings : List ( Level, Standing )
        standings =
            Campaign.levels campaign

        wonCount : Int
        wonCount =
            -- Not the saved names: those can hold wins that don't count yet.
            List.length (List.filter (\( _, standing ) -> standing == Won) standings)

        total : Int
        total =
            List.length standings
    in
    Html.section [ Html.Attributes.class "levels" ]
        [ Html.p [ Html.Attributes.class "intro" ]
            [ Html.text "You command the siege. Choose your units, send them down the roads past the defenders' towers, and take the keep." ]
        , howToPlay
        , Html.div [ Html.Attributes.class "heading" ]
            [ Html.h2 [] [ Html.text "Choose a level" ]
            , Html.p [ Html.Attributes.class "won-count" ] [ Html.text (String.fromInt wonCount ++ " of " ++ String.fromInt total ++ " won") ]
            , Html.a [ Html.Attributes.class "records", Html.Attributes.href "privacy.html" ] [ Html.text "What this game records" ]
            ]
        , case List.filter (\( _, standing ) -> standing == Open) standings of
            ( next, _ ) :: _ ->
                Html.p [ Html.Attributes.class "next" ]
                    [ Html.span [ Html.Attributes.class "next-label" ] [ Html.text ("Next: " ++ Level.name next) ]
                    , Html.text (" " ++ Level.briefing next)
                    ]

            [] ->
                if total > 0 && wonCount == total then
                    Html.p [ Html.Attributes.class "campaign-won" ] [ Html.text "Every level won: the siege is over. Play any level again." ]

                else
                    Html.text ""
        , Html.div [ Html.Attributes.class "chapters" ] (List.map (viewChapter messages campaign) (byChapter standings))
        , viewReset messages list campaign
        ]


{-| A few lines on how to play, folded away so the list still fits the
window.
-}
howToPlay : Html msg
howToPlay =
    Html.details [ Html.Attributes.class "how-to-play" ]
        [ Html.summary [] [ Html.text "How to play" ]
        , Html.ol []
            (List.map (\line -> Html.li [] [ Html.text line ])
                [ "Pick a level. Its briefing says what you face there."
                , "Choose a unit, then send it down a road: press \"Deploy to … lane\" or click the road on the board. Each unit costs budget."
                , "Press \"Start assault\". Your units march on the keep while the towers shoot them. You can send more while budget lasts."
                , "Bring the keep's HP to 0 to win. You lose if your army is gone and you can't send another: each one costs too much or is at the level's limit."
                , "Some levels come in waves. A wave ends when none of your units are left; then more towers go up and you get more budget. Unspent budget carries over."
                , "Hover over a tower to see how far it reaches and what it does."
                , "A won level shows its best: the most budget left and the most units that survived, each from any win. Units that reached the keep survived."
                ]
            )
        ]


{-| The levels in order, numbered from 1, in runs that share a chapter.
Levels in no built-in chapter (test campaigns) are under "Levels".
-}
byChapter : List ( Level, Standing ) -> List ( String, List ( Int, ( Level, Standing ) ) )
byChapter standings =
    let
        titleOf : Level -> String
        titleOf level =
            Levels.chapter level |> Maybe.withDefault "Levels"

        add : ( Int, ( Level, Standing ) ) -> List ( String, List ( Int, ( Level, Standing ) ) ) -> List ( String, List ( Int, ( Level, Standing ) ) )
        add (( _, ( level, _ ) ) as entry) groups =
            case groups of
                ( groupTitle, entries ) :: earlier ->
                    if groupTitle == titleOf level then
                        ( groupTitle, entry :: entries ) :: earlier

                    else
                        ( titleOf level, [ entry ] ) :: groups

                [] ->
                    [ ( titleOf level, [ entry ] ) ]
    in
    List.indexedMap (\index choice -> ( index + 1, choice )) standings
        |> List.foldl add []
        |> List.map (Tuple.mapSecond List.reverse)
        |> List.reverse


viewChapter : Messages msg -> Campaign -> ( String, List ( Int, ( Level, Standing ) ) ) -> Html msg
viewChapter messages campaign ( chapterTitle, entries ) =
    Html.section [ Html.Attributes.class "chapter-group" ]
        [ Html.h3 [ Html.Attributes.class "chapter" ] [ Html.text chapterTitle ]
        , Html.ol [ Html.Attributes.class "level-grid" ] (List.map (viewLevelChoice messages campaign) entries)
        ]


{-| "Reset progress", once something is won; it asks before forgetting.
-}
viewReset : Messages msg -> Model -> Campaign -> Html msg
viewReset messages list campaign =
    let
        wonCount : Int
        wonCount =
            List.length (Campaign.wonNames campaign)
    in
    if wonCount == 0 then
        Html.text ""

    else if list.confirmingReset then
        Html.div [ Html.Attributes.class "reset" ]
            [ Html.p []
                [ Html.text
                    ("Forget the "
                        ++ String.fromInt wonCount
                        ++ (if wonCount == 1 then
                                " level you have won?"

                            else
                                " levels you have won?"
                           )
                    )
                ]
            , Html.button [ Html.Events.onClick (messages.toSelf ResetProgress) ] [ Html.text "Yes, forget my progress" ]
            , Html.button [ Html.Attributes.class "primary", Html.Events.onClick (messages.toSelf KeepProgress) ] [ Html.text "Keep my progress" ]
            ]

    else
        Html.div [ Html.Attributes.class "reset" ]
            [ Html.button [ Html.Events.onClick (messages.toSelf AskToResetProgress) ] [ Html.text "Reset progress" ] ]


{-| One level's card: its number, its standing, and a button to play it
(disabled while locked) whose text is just the level's name. A won
level also shows its best result, and its briefing is the card's tooltip; the open level's is shown above
the grid; a locked level's isn't anywhere.
-}
viewLevelChoice : Messages msg -> Campaign -> ( Int, ( Level, Standing ) ) -> Html msg
viewLevelChoice messages campaign ( number, ( level, standing ) ) =
    let
        ( standingClass, standingText ) =
            case standing of
                Won ->
                    ( "won", "Won" )

                Open ->
                    ( "open", "Next" )

                Locked ->
                    ( "locked", "Locked" )
    in
    Html.li
        (Html.Attributes.class ("level " ++ standingClass)
            :: (case standing of
                    Won ->
                        [ Html.Attributes.title (Level.briefing level) ]

                    Open ->
                        []

                    Locked ->
                        []
               )
        )
        [ Html.div [ Html.Attributes.class "card-top" ]
            [ Html.span [ Html.Attributes.class "number" ] [ Html.text (String.fromInt number) ]
            , Html.span [ Html.Attributes.class ("standing " ++ standingClass) ] [ Html.text standingText ]
            ]
        , Html.button
            [ Html.Events.onClick (messages.chooseLevel level)
            , Html.Attributes.disabled (standing == Locked)
            ]
            [ Html.text (Level.name level) ]
        , case Campaign.best level campaign of
            Just best ->
                Html.p [ Html.Attributes.class "best" ]
                    [ Html.text ("Best: " ++ String.fromInt best.budgetLeft ++ " budget left, " ++ String.fromInt best.survivors ++ " survived") ]

            Nothing ->
                Html.text ""
        ]

module ArmoryScreen exposing (Messages, Msg(..), telemetry, update, view)

{-| The armory, between levels: the renown earned and left, and for each unit
kind met so far its two steps, each a choice of one of two upgrades. It has no
rules of its own: `Game.Campaign` says what may be chosen, and `Game.Armory`
what each upgrade does.
-}

import Game.Armory as Armory exposing (Choice(..), Step(..), Training(..), Upgrade)
import Game.Campaign as Campaign exposing (Campaign, Renown)
import Game.Unit as Unit exposing (UnitKind)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Telemetry exposing (Event, Prop(..))
import UnitText


{-| What the player can do in the armory without leaving it.
-}
type Msg
    = Train UnitKind Step Choice
    | GiveUp UnitKind Step


{-| The messages the armory sends: its own, wrapped by `toSelf`, and going back
to the list of levels, which is for `Main`.
-}
type alias Messages msg =
    { returnToLevelSelect : msg
    , toSelf : Msg -> msg
    }


update : Msg -> Campaign -> Campaign
update msg campaign =
    case msg of
        Train kind step choice ->
            Campaign.train kind step choice campaign

        GiveUp kind step ->
            Campaign.giveUp kind step campaign


{-| What the player just did in the armory, as events, from the message and
the campaign before and after it. What changed nothing sends nothing.
-}
telemetry : Msg -> Campaign -> Campaign -> List Event
telemetry msg before after =
    if Campaign.upgrades before == Campaign.upgrades after then
        []

    else
        case msg of
            Train kind step choice ->
                [ Event "upgrade.chosen"
                    [ ( "unit", Text (Unit.stats kind).name )
                    , ( "upgrade", Text (Armory.upgrade kind step choice).name )
                    , ( "renown_left", Whole (Campaign.renown after).left )
                    ]
                ]

            GiveUp kind step ->
                [ Event "upgrade.given_up"
                    [ ( "unit", Text (Unit.stats kind).name )
                    , ( "step", Whole (stepNumber step) )
                    , ( "renown_left", Whole (Campaign.renown after).left )
                    ]
                ]


stepNumber : Step -> Int
stepNumber step =
    case step of
        First ->
            1

        Second ->
            2


view : Messages msg -> Campaign -> Html msg
view messages campaign =
    let
        renown : Renown
        renown =
            Campaign.renown campaign

        known : List UnitKind
        known =
            Campaign.knownKinds campaign
    in
    Html.section [ Html.Attributes.class "armory" ]
        [ Html.div [ Html.Attributes.class "heading" ]
            [ Html.h2 [] [ Html.text "Armory" ]
            , Html.p
                [ Html.Attributes.class "renown"
                , Html.Attributes.attribute "role" "status"
                , Html.Attributes.attribute "aria-live" "polite"
                ]
                [ Html.text (String.fromInt renown.left ++ " of " ++ String.fromInt renown.earned ++ " renown left to spend") ]
            , Html.button [ Html.Attributes.class "back", Html.Events.onClick messages.returnToLevelSelect ] [ Html.text "Back to levels" ]
            ]
        , Html.p [ Html.Attributes.class "intro" ]
            [ Html.text "Renown trains your army. Each step is a choice of one of two; swap or give up a step whenever you like, and its renown comes back in full. Training never changes what a unit costs." ]
        , Html.ul [ Html.Attributes.class "unit-grid" ] (List.map (viewKind messages campaign) known)
        , if List.length known < List.length Unit.all then
            Html.p [ Html.Attributes.class "more-units" ] [ Html.text "More units join you further into the campaign." ]

          else
            Html.text ""
        ]


viewKind : Messages msg -> Campaign -> UnitKind -> Html msg
viewKind messages campaign kind =
    let
        stats : Unit.Stats
        stats =
            Armory.stats (Campaign.upgrades campaign) kind

        ( first, second ) =
            case Armory.training kind (Campaign.upgrades campaign) of
                Untrained ->
                    ( Nothing, Nothing )

                OneStep choice ->
                    ( Just choice, Nothing )

                TwoSteps choice other ->
                    ( Just choice, Just other )
    in
    Html.li [ Html.Attributes.class "unit-card" ]
        [ Html.h3 [] [ Html.text stats.name ]
        , Html.p [ Html.Attributes.class "unit-numbers" ] [ Html.text (UnitText.summary stats) ]
        , viewStep messages campaign kind First first (second /= Nothing)
        , viewStep messages campaign kind Second second False
        ]


{-| One step: its two choices, and the way to give it up. `takesNext` is
whether giving it up gives up the step after it too.
-}
viewStep : Messages msg -> Campaign -> UnitKind -> Step -> Maybe Choice -> Bool -> Html msg
viewStep messages campaign kind step chosen takesNext =
    let
        label : String
        label =
            "Step " ++ String.fromInt (stepNumber step) ++ " (" ++ String.fromInt (Armory.price step) ++ " renown)"

        name : String
        name =
            (Unit.stats kind).name
    in
    Html.div
        [ Html.Attributes.class "step"
        , Html.Attributes.attribute "role" "group"
        , Html.Attributes.attribute "aria-label" (name ++ ", " ++ label)
        ]
        [ Html.div [ Html.Attributes.class "step-top" ]
            [ Html.span [] [ Html.text label ]
            , case chosen of
                Just _ ->
                    Html.button
                        [ Html.Attributes.class "give-up"
                        , Html.Attributes.attribute "aria-label"
                            (if takesNext then
                                "Give up both of " ++ name ++ "'s steps"

                             else
                                "Give up " ++ name ++ "'s step " ++ String.fromInt (stepNumber step)
                            )
                        , Html.Events.onClick (messages.toSelf (GiveUp kind step))
                        ]
                        [ Html.text
                            (if takesNext then
                                "Give up both"

                             else
                                "Give up"
                            )
                        ]

                Nothing ->
                    Html.text ""
            ]
        , Html.div [ Html.Attributes.class "choices" ]
            (List.map (viewChoice messages campaign kind step chosen) [ Former, Latter ])
        ]


{-| One upgrade: pressed when chosen, and disabled when it can't be.
-}
viewChoice : Messages msg -> Campaign -> UnitKind -> Step -> Maybe Choice -> Choice -> Html msg
viewChoice messages campaign kind step chosen choice =
    let
        given : Upgrade
        given =
            Armory.upgrade kind step choice

        isChosen : Bool
        isChosen =
            chosen == Just choice
    in
    Html.button
        [ Html.Attributes.class "choice"
        , Html.Attributes.attribute "aria-pressed"
            (if isChosen then
                "true"

             else
                "false"
            )
        , Html.Attributes.disabled (not isChosen && not (Campaign.canTrain kind step choice campaign))
        , Html.Events.onClick (messages.toSelf (Train kind step choice))
        ]
        [ Html.span [ Html.Attributes.class "upgrade-name" ] [ Html.text given.name ]
        , Html.span [ Html.Attributes.class "upgrade-effect" ] [ Html.text (Armory.describe kind given.change) ]
        ]

module Main exposing (Model, Msg, init, main, update, view)

import Browser
import Html exposing (Html)
import Html.Events


type alias Model =
    { greeted : Bool }


type Msg
    = Greet


init : () -> ( Model, Cmd Msg )
init _ =
    ( { greeted = False }, Cmd.none )


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        Greet ->
            ( { model | greeted = True }, Cmd.none )


view : Model -> Html Msg
view model =
    Html.main_ []
        [ Html.h1 [] [ Html.text "Forlorn Hope" ]
        , Html.button [ Html.Events.onClick Greet ] [ Html.text "Say hello" ]
        , if model.greeted then
            Html.p [] [ Html.text "Hello, siege!" ]

          else
            Html.text ""
        ]


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = \_ -> Sub.none
        }

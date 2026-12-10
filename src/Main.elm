module Main exposing (Model, Msg, init, main, update, view)

import Angle
import Browser
import Color
import Direction3d
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Length
import Render.Board
import Render.Camera
import Scene3d


{-| Nothing to remember yet: Step 1 only draws the empty board.
-}
type alias Model =
    {}


{-| No events yet. `Never` means no message can ever be sent.
-}
type alias Msg =
    Never


init : () -> ( Model, Cmd Msg )
init _ =
    ( {}, Cmd.none )


update : Msg -> Model -> ( Model, Cmd Msg )
update msg _ =
    never msg


view : Model -> Html Msg
view _ =
    Html.main_ [ Html.Attributes.class "layout" ]
        [ Html.h1 [] [ Html.text "Forlorn Hope" ]
        , Html.div [ Html.Attributes.class "board" ] [ scene ]
        ]


scene : Html Msg
scene =
    Scene3d.sunny
        { upDirection = Direction3d.positiveZ
        , sunlightDirection = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
        , shadows = False
        , dimensions = ( Render.Camera.viewportWidth, Render.Camera.viewportHeight )
        , camera = Render.Camera.camera
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities = [ entities ]
        }


entities : Scene3d.Entity WorldCoordinates
entities =
    Render.Board.entity


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = \_ -> Sub.none
        }

module Main exposing (Model, Msg, init, main, update, view)

import Angle
import Browser
import Color
import Direction3d
import Game.Board exposing (Tile)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Json.Decode as Decode exposing (Decoder)
import Length
import Point2d
import Quantity
import Render.Board
import Render.Camera
import Render.Picking as Picking
import Render.Structures
import Scene3d


type alias Model =
    { hoveredTile : Maybe Tile }


type Msg
    = PointAtTile (Maybe Tile)


init : () -> ( Model, Cmd Msg )
init _ =
    ( { hoveredTile = Nothing }, Cmd.none )


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        PointAtTile tile ->
            ( { model | hoveredTile = tile }, Cmd.none )


view : Model -> Html Msg
view model =
    Html.main_ [ Html.Attributes.class "layout" ]
        [ Html.h1 [] [ Html.text "Forlorn Hope" ]
        , Html.div
            [ Html.Attributes.class "board"
            , Html.Events.on "mousemove" (Decode.map PointAtTile tileUnderMouse)
            , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
            ]
            [ scene model ]
        ]


{-| Mouse position relative to the canvas, in CSS pixels, turned into a tile.
`offsetX`/`offsetY` are relative to the event's target element, which is the
canvas (it fills this wrapper exactly).
-}
tileUnderMouse : Decoder (Maybe Tile)
tileUnderMouse =
    Decode.map2
        (\x y -> Picking.tileAt Render.Camera.camera viewport (Point2d.pixels x y))
        (Decode.field "offsetX" Decode.float)
        (Decode.field "offsetY" Decode.float)


viewport : Picking.Viewport
viewport =
    { width = Quantity.toFloatQuantity Render.Camera.viewportWidth
    , height = Quantity.toFloatQuantity Render.Camera.viewportHeight
    }


scene : Model -> Html Msg
scene model =
    Scene3d.sunny
        { upDirection = Direction3d.positiveZ
        , sunlightDirection = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
        , shadows = False
        , dimensions = ( Render.Camera.viewportWidth, Render.Camera.viewportHeight )
        , camera = Render.Camera.camera
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            [ Render.Board.entity
            , Render.Structures.entity
            , Render.Board.hoverHighlight model.hoveredTile
            ]
        }


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = \_ -> Sub.none
        }

module Main exposing (Model, Msg(..), init, keyDecoder, main, newGameOn, update, view, wantsAnimationFrames)

import Angle
import Browser
import Browser.Events exposing (Visibility(..))
import Color
import Direction3d
import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Status(..))
import Game.Board exposing (Tile)
import Game.Clock as Clock exposing (Clock)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Json.Decode as Decode exposing (Decoder)
import Length
import Point2d
import Random
import Render.Board
import Render.Camera
import Render.Picking as Picking
import Render.Shots
import Render.Structures
import Render.Units
import Scene3d



-- MODEL


type alias Model =
    { game : Game
    , board : Render.Board.Meshes
    , clock : Clock
    , selectedUnit : UnitKind
    , hoveredTile : Maybe Tile
    , frameReadout : FrameReadout
    }


type Msg
    = SelectUnitType UnitKind
    | DeployToLane Lane
    | StartAssault
    | ResumeGame
    | RestartGame
    | ToggleFrameTimeReadout
    | PointAtTile (Maybe Tile)
    | FrameElapsed Float
    | TabVisibilityChanged Visibility


init : () -> ( Model, Cmd Msg )
init _ =
    ( newGameOn Level.level (Random.initialSeed 2026), Cmd.none )


{-| A fresh app on a level: a new game, and that level's board meshes, built
here once rather than in `view`. The game and the board are always set
together, so the board drawn is the level being played. The first unit the
level offers starts selected (a level always offers at least one).
-}
newGameOn : Level -> Random.Seed -> Model
newGameOn level seed =
    { game = Game.init level seed
    , board = Render.Board.meshes level
    , clock = Clock.start
    , selectedUnit = Level.units level |> List.head |> Maybe.withDefault Footman
    , hoveredTile = Nothing
    , frameReadout = FrameReadout.hidden
    }



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        SelectUnitType kind ->
            ( { model | selectedUnit = kind }, Cmd.none )

        DeployToLane lane ->
            ( { model | game = Game.deploy model.selectedUnit lane model.game }, Cmd.none )

        StartAssault ->
            ( { model | game = Game.startAssault model.game }, Cmd.none )

        ResumeGame ->
            ( { model | clock = Clock.resume model.clock }, Cmd.none )

        RestartGame ->
            -- A fresh clock too: a pause belongs to the assault it
            -- interrupted, not to the new game.
            ( { model | game = Game.restart model.game, clock = Clock.start }, Cmd.none )

        ToggleFrameTimeReadout ->
            ( { model | frameReadout = FrameReadout.toggle model.frameReadout }, Cmd.none )

        PointAtTile tile ->
            ( { model | hoveredTile = tile }, Cmd.none )

        FrameElapsed deltaMs ->
            let
                ( ticks, clock ) =
                    Clock.advance deltaMs model.clock
            in
            ( { model
                | clock = clock
                , game = Game.steps ticks model.game
                , frameReadout = FrameReadout.record deltaMs model.frameReadout
              }
            , Cmd.none
            )

        TabVisibilityChanged Hidden ->
            case Game.status model.game of
                Assault ->
                    ( { model | clock = Clock.pause model.clock }, Cmd.none )

                _ ->
                    -- Nothing is moving while planning or after the end, so
                    -- there is nothing to protect by pausing.
                    ( model, Cmd.none )

        TabVisibilityChanged Visible ->
            ( model, Cmd.none )



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ Browser.Events.onVisibilityChange TabVisibilityChanged
        , Browser.Events.onKeyDown keyDecoder
        , if wantsAnimationFrames model then
            Browser.Events.onAnimationFrameDelta FrameElapsed

          else
            Sub.none
        ]


{-| Animation frames drive the simulation and the frame-time readout. They are
only needed while the assault runs or the readout is shown, and never while
paused; otherwise the app doesn't redraw every frame.
-}
wantsAnimationFrames : Model -> Bool
wantsAnimationFrames model =
    let
        assaultRunning : Bool
        assaultRunning =
            case Game.status model.game of
                Assault ->
                    True

                _ ->
                    False
    in
    not (Clock.isPaused model.clock) && (assaultRunning || FrameReadout.isShown model.frameReadout)


{-| Keyboard shortcuts: F toggles the frame-time readout. Other keys, F with
Ctrl/Cmd/Alt (so the browser's Find still works), and auto-repeat from a held
key produce no message.
-}
keyDecoder : Decoder Msg
keyDecoder =
    Decode.map5
        (\key ctrl meta alt repeat ->
            String.toLower key == "f" && not (ctrl || meta || alt || repeat)
        )
        (Decode.field "key" Decode.string)
        (flag "ctrlKey")
        (flag "metaKey")
        (flag "altKey")
        (flag "repeat")
        |> Decode.andThen
            (\isShortcut ->
                if isShortcut then
                    Decode.succeed ToggleFrameTimeReadout

                else
                    Decode.fail "not a shortcut"
            )


{-| A boolean field of a keyboard event, treated as false when absent.
-}
flag : String -> Decoder Bool
flag name =
    Decode.oneOf [ Decode.field name Decode.bool, Decode.succeed False ]



-- VIEW


view : Model -> Html Msg
view model =
    Html.main_ [ Html.Attributes.class "layout" ]
        [ Html.h1 [] [ Html.text "Forlorn Hope" ]
        , viewHud model
        , Html.div
            [ Html.Attributes.class "board"
            , Html.Events.on "mousemove" (Decode.map PointAtTile (tileUnderMouse (Game.level model.game)))
            , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
            , Html.Events.on "click" (laneClick (Game.level model.game))
            ]
            [ scene model ]
        ]


viewHud : Model -> Html Msg
viewHud model =
    Html.section [ Html.Attributes.class "hud" ]
        [ Html.h2 [] [ Html.text (Level.name (Game.level model.game)) ]
        , Html.p [ Html.Attributes.class "briefing" ] [ Html.text (Level.briefing (Game.level model.game)) ]
        , Html.p [ Html.Attributes.class "status" ] [ Html.text (statusText model) ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Budget: " ++ String.fromInt (Game.budget model.game)) ]
            , Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Keep HP: " ++ String.fromInt (Game.keepHp model.game)) ]
            , case Game.status model.game of
                Planning ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting model.game)) ++ " ordered") ]

                _ ->
                    viewBattleCounts model.game
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Unit:" ] :: List.map (unitButton model.selectedUnit) (Level.units (Game.level model.game)))
            , Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Send to:" ] :: List.map (deployButton model) (Level.lanes (Game.level model.game)))
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ case Game.status model.game of
                Planning ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick StartAssault ] [ Html.text "Start assault" ]

                _ ->
                    Html.text ""
            , if Clock.isPaused model.clock then
                Html.button [ Html.Attributes.class "primary", Html.Events.onClick ResumeGame ] [ Html.text "Resume" ]

              else
                Html.text ""
            , Html.button [ Html.Events.onClick RestartGame ] [ Html.text "Restart" ]
            , Html.button [ Html.Events.onClick ToggleFrameTimeReadout ]
                [ Html.text
                    (case FrameReadout.summary model.frameReadout of
                        Just _ ->
                            "Hide frame time (F)"

                        Nothing ->
                            "Show frame time (F)"
                    )
                ]
            , case FrameReadout.summary model.frameReadout of
                Just text ->
                    Html.p [ Html.Attributes.class "readout" ] [ Html.text text ]

                Nothing ->
                    Html.text ""
            ]
        ]


statusText : Model -> String
statusText model =
    if Clock.isPaused model.clock then
        "Paused (the tab was hidden)."

    else
        case Game.status model.game of
            Planning ->
                "Planning: pick a unit, send it to a lane (button or click the lane), then start the assault."

            Assault ->
                "Assault in progress."

            Over Victory ->
                "Victory! The keep has fallen."

            Over Defeat ->
                "Defeat: the assault is spent and the keep still stands."


viewBattleCounts : Game -> Html Msg
viewBattleCounts game =
    Html.p []
        [ Html.text
            (String.fromInt (List.length (Game.units game))
                ++ " on the field, "
                ++ String.fromInt (List.length (Game.waiting game))
                ++ " waiting to enter"
            )
        ]


unitButton : UnitKind -> UnitKind -> Html Msg
unitButton selected kind =
    let
        stats : Unit.Stats
        stats =
            Unit.stats kind
    in
    Html.button
        [ Html.Events.onClick (SelectUnitType kind)
        , Html.Attributes.attribute "aria-pressed"
            (if kind == selected then
                "true"

             else
                "false"
            )
        ]
        [ Html.text (stats.name ++ " (cost " ++ String.fromInt stats.cost ++ ")") ]


deployButton : Model -> Lane -> Html Msg
deployButton model lane =
    Html.button
        [ Html.Events.onClick (DeployToLane lane)
        , Html.Attributes.disabled (not (Game.canDeploy model.selectedUnit model.game))
        ]
        [ Html.text ("Deploy to " ++ lane.name ++ " lane") ]


{-| Mouse position relative to the canvas, in CSS pixels, turned into a tile.
`offsetX`/`offsetY` are relative to the event's target element, which is the
canvas (it fills this wrapper exactly).
-}
tileUnderMouse : Level -> Decoder (Maybe Tile)
tileUnderMouse level =
    Decode.map2
        (\x y -> Picking.tileAt (Level.size level) (Render.Camera.camera (Level.size level)) Render.Camera.viewport (Point2d.pixels x y))
        (Decode.field "offsetX" Decode.float)
        (Decode.field "offsetY" Decode.float)


{-| A click on a lane tile deploys the selected unit there. Clicks anywhere
else produce no message at all.
-}
laneClick : Level -> Decoder Msg
laneClick level =
    tileUnderMouse level
        |> Decode.andThen
            (\tile ->
                case Maybe.andThen (Level.laneAt level) tile of
                    Just lane ->
                        Decode.succeed (DeployToLane lane)

                    Nothing ->
                        Decode.fail "not a lane tile"
            )


scene : Model -> Html Msg
scene model =
    Scene3d.sunny
        { upDirection = Direction3d.positiveZ
        , sunlightDirection = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
        , shadows = False
        , dimensions = ( Render.Camera.viewportWidth, Render.Camera.viewportHeight )
        , camera = Render.Camera.camera (Level.size (Game.level model.game))
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            Render.Board.entity model.board
                :: Render.Structures.entity (Game.level model.game)
                :: Render.Board.hoverHighlight model.hoveredTile
                :: battleEntities model.game
        }


{-| Units are drawn during the assault and frozen after the end; bolts only
while the assault runs. Nothing is on the field while planning.
-}
battleEntities : Game -> List (Scene3d.Entity WorldCoordinates)
battleEntities game =
    case Game.status game of
        Assault ->
            Render.Units.entities (Game.units game) ++ Render.Shots.entities (Game.shots game)

        _ ->
            Render.Units.entities (Game.units game)


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }

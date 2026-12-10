module Main exposing (Model, Msg(..), Screen(..), init, keyDecoder, main, startCampaign, update, view, wantsAnimationFrames)

import Angle
import Browser
import Browser.Events exposing (Visibility(..))
import Color
import Direction3d
import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Status(..))
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Clock as Clock exposing (Clock)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Json.Decode as Decode exposing (Decoder)
import Length
import LevelInPlay exposing (LevelInPlay)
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
    { campaign : Campaign
    , screen : Screen
    , seed : Random.Seed
    , clock : Clock
    , selectedUnit : UnitKind
    , hoveredTile : Maybe Tile
    , frameReadout : FrameReadout
    }


{-| What the player is looking at: the list of levels, or a level being
played. Only a level being played has a game, so nothing can tick, deploy
or pause while the list is shown.
-}
type Screen
    = ChoosingLevel
    | Playing LevelInPlay


type Msg
    = ChooseLevel Level
    | ReturnToLevelSelect
    | SelectUnitType UnitKind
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
    ( startCampaign Level.all (Random.initialSeed 2026), Cmd.none )


{-| The app at the start of a campaign over these levels: on the list of
levels, nothing won. `seed` is the random state the first level chosen
starts from.

@test-helper: tests start campaigns of their own levels; the game starts
the built-in one through `init`.

-}
startCampaign : List Level -> Random.Seed -> Model
startCampaign levels seed =
    { campaign = Campaign.start levels
    , screen = ChoosingLevel
    , seed = seed
    , clock = Clock.start
    , selectedUnit = Footman
    , hoveredTile = Nothing
    , frameReadout = FrameReadout.hidden
    }



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    ( recordVictory (updateModel msg model), Cmd.none )


{-| If the level being played has just been won, note it in the campaign.
Recording a win twice changes nothing, so this can run after every message.
-}
recordVictory : Model -> Model
recordVictory model =
    case model.screen of
        Playing play ->
            case Game.status (LevelInPlay.game play) of
                Over Victory ->
                    { model | campaign = Campaign.recordWin (Game.level (LevelInPlay.game play)) model.campaign }

                _ ->
                    model

        ChoosingLevel ->
            model


updateModel : Msg -> Model -> Model
updateModel msg model =
    case msg of
        ChooseLevel level ->
            case Campaign.standing level model.campaign of
                Just Locked ->
                    model

                Just _ ->
                    -- A fresh clock and hover: neither belongs to the new
                    -- level. The level's first unit starts selected (a level
                    -- always offers at least one).
                    { model
                        | screen = Playing (LevelInPlay.start level (seedNow model))
                        , clock = Clock.start
                        , hoveredTile = Nothing
                        , selectedUnit = Level.units level |> List.head |> Maybe.withDefault model.selectedUnit
                    }

                Nothing ->
                    model

        ReturnToLevelSelect ->
            { model | screen = ChoosingLevel, seed = seedNow model, clock = Clock.start, hoveredTile = Nothing }

        SelectUnitType kind ->
            { model | selectedUnit = kind }

        DeployToLane lane ->
            changeGame (Game.deploy model.selectedUnit lane) model

        StartAssault ->
            changeGame Game.startAssault model

        ResumeGame ->
            whilePlaying (\_ -> { model | clock = Clock.resume model.clock }) model

        RestartGame ->
            -- A fresh clock too: a pause belongs to the assault it
            -- interrupted, not to the new game.
            whilePlaying (\_ -> changeGame Game.restart { model | clock = Clock.start }) model

        ToggleFrameTimeReadout ->
            { model | frameReadout = FrameReadout.toggle model.frameReadout }

        PointAtTile tile ->
            { model | hoveredTile = tile }

        FrameElapsed deltaMs ->
            let
                recorded : Model
                recorded =
                    { model | frameReadout = FrameReadout.record deltaMs model.frameReadout }
            in
            whilePlaying
                (\_ ->
                    let
                        ( ticks, clock ) =
                            Clock.advance deltaMs model.clock
                    in
                    changeGame (Game.steps ticks) { recorded | clock = clock }
                )
                recorded

        TabVisibilityChanged Hidden ->
            whilePlaying
                (\game ->
                    case Game.status game of
                        Assault ->
                            { model | clock = Clock.pause model.clock }

                        _ ->
                            -- Nothing is moving while planning or after the
                            -- end, so there is nothing to protect by pausing.
                            model
                )
                model

        TabVisibilityChanged Visible ->
            model


{-| Do something only while a level is being played; on the list of levels,
return the model unchanged.
-}
whilePlaying : (Game -> Model) -> Model -> Model
whilePlaying action model =
    case model.screen of
        Playing play ->
            action (LevelInPlay.game play)

        ChoosingLevel ->
            model


changeGame : (Game -> Game) -> Model -> Model
changeGame change model =
    case model.screen of
        Playing play ->
            { model | screen = Playing (LevelInPlay.mapGame change play) }

        ChoosingLevel ->
            model


{-| The random state the next game starts from: the current game's, if a
level is being played, so leaving and choosing again rolls differently.
-}
seedNow : Model -> Random.Seed
seedNow model =
    case model.screen of
        Playing play ->
            Game.seed (LevelInPlay.game play)

        ChoosingLevel ->
            model.seed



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
            case model.screen of
                Playing play ->
                    Game.status (LevelInPlay.game play) == Assault

                ChoosingLevel ->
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
        (Html.h1 [] [ Html.text "Forlorn Hope" ]
            :: (case model.screen of
                    ChoosingLevel ->
                        [ viewLevelSelect model.campaign ]

                    Playing play ->
                        viewPlaying model play
               )
        )


viewLevelSelect : Campaign -> Html Msg
viewLevelSelect campaign =
    Html.section [ Html.Attributes.class "levels" ]
        [ Html.h2 [] [ Html.text "Choose a level" ]
        , Html.ol [] (List.map viewLevelChoice (Campaign.levels campaign))
        ]


{-| One level on the list: a button to play it (disabled while locked), its
briefing, and whether it is won or locked.
-}
viewLevelChoice : ( Level, Standing ) -> Html Msg
viewLevelChoice ( level, standing ) =
    Html.li [ Html.Attributes.class "level" ]
        [ Html.button
            [ Html.Events.onClick (ChooseLevel level)
            , Html.Attributes.disabled (standing == Locked)
            ]
            [ Html.text (Level.name level) ]
        , case standing of
            Won ->
                Html.span [ Html.Attributes.class "standing won" ] [ Html.text "Won" ]

            Open ->
                Html.text ""

            Locked ->
                Html.span [ Html.Attributes.class "standing" ] [ Html.text "Locked: win the level before it first" ]
        , Html.p [ Html.Attributes.class "briefing" ] [ Html.text (Level.briefing level) ]
        ]


viewPlaying : Model -> LevelInPlay -> List (Html Msg)
viewPlaying model play =
    let
        level : Level
        level =
            Game.level (LevelInPlay.game play)
    in
    [ viewHud model (LevelInPlay.game play)
    , Html.div
        [ Html.Attributes.class "board"
        , Html.Events.on "mousemove" (Decode.map PointAtTile (tileUnderMouse level))
        , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
        , Html.Events.on "click" (laneClick level)
        ]
        [ scene model play ]
    ]


viewHud : Model -> Game -> Html Msg
viewHud model game =
    Html.section [ Html.Attributes.class "hud" ]
        [ Html.h2 [] [ Html.text (Level.name (Game.level game)) ]
        , Html.p [ Html.Attributes.class "briefing" ] [ Html.text (Level.briefing (Game.level game)) ]
        , Html.p [ Html.Attributes.class "status" ] [ Html.text (statusText model.clock game) ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Budget: " ++ String.fromInt (Game.budget game)) ]
            , Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Keep HP: " ++ String.fromInt (Game.keepHp game)) ]
            , case Game.status game of
                Planning ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]

                _ ->
                    viewBattleCounts game
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Unit:" ] :: List.map (unitButton model.selectedUnit) (Level.units (Game.level game)))
            , Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Send to:" ] :: List.map (deployButton model.selectedUnit game) (Level.lanes (Game.level game)))
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ case Game.status game of
                Planning ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick StartAssault ] [ Html.text "Start assault" ]

                Over Victory ->
                    case Campaign.next (Game.level game) model.campaign of
                        Just nextLevel ->
                            Html.button [ Html.Attributes.class "primary", Html.Events.onClick (ChooseLevel nextLevel) ]
                                [ Html.text ("Next level: " ++ Level.name nextLevel) ]

                        Nothing ->
                            Html.text ""

                _ ->
                    Html.text ""
            , if Clock.isPaused model.clock then
                Html.button [ Html.Attributes.class "primary", Html.Events.onClick ResumeGame ] [ Html.text "Resume" ]

              else
                Html.text ""
            , Html.button [ Html.Events.onClick RestartGame ] [ Html.text "Restart" ]
            , Html.button [ Html.Events.onClick ReturnToLevelSelect ] [ Html.text "Back to levels" ]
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


statusText : Clock -> Game -> String
statusText clock game =
    if Clock.isPaused clock then
        "Paused (the tab was hidden)."

    else
        case Game.status game of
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


deployButton : UnitKind -> Game -> Lane -> Html Msg
deployButton selected game lane =
    Html.button
        [ Html.Events.onClick (DeployToLane lane)
        , Html.Attributes.disabled (not (Game.canDeploy selected game))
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


scene : Model -> LevelInPlay -> Html Msg
scene model play =
    let
        game : Game
        game =
            LevelInPlay.game play
    in
    Scene3d.sunny
        { upDirection = Direction3d.positiveZ
        , sunlightDirection = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
        , shadows = False
        , dimensions = ( Render.Camera.viewportWidth, Render.Camera.viewportHeight )
        , camera = Render.Camera.camera (Level.size (Game.level game))
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            Render.Board.entity (LevelInPlay.board play)
                :: Render.Structures.entity (Game.level game)
                :: Render.Board.hoverHighlight model.hoveredTile
                :: battleEntities game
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

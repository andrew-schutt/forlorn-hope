module BoardView exposing (Ring, aimRing, boardClick, rangeRings, view)

{-| The board while a level is played: the 3D scene, and which tile the
mouse or a tap is on. It has no game rules: it reads the `Session` and
sends its messages.
-}

import Aim exposing (Aim(..))
import Angle
import Color
import Direction3d
import Game exposing (Game, Status(..))
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Command as Command
import Game.Level as Level exposing (Level)
import Game.Tower as Tower
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Illuminance
import Json.Decode as Decode exposing (Decoder)
import Length
import LevelInPlay
import Point2d
import Render.Bars
import Render.Board
import Render.Camera
import Render.Entries
import Render.Layout as Layout exposing (Window)
import Render.Picking as Picking
import Render.Rings
import Render.Shots
import Render.Structures
import Render.Units
import Scene3d
import Scene3d.Light as Light
import Session exposing (Msg(..), Session)


{-| The board of a session, in a window of this size on a screen with this
pixel ratio.
-}
view : { screen | window : Window, pixelRatio : Float } -> Session -> Html Msg
view screen session =
    Html.div
        [ Html.Attributes.class "board"
        , Html.Events.on "mousemove" (Decode.map PointAtTile (tileUnderMouse session screen.window))
        , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
        , Html.Events.on "click" (clickDecoder session screen.window)
        ]
        [ scene screen session ]



-- POINTING


{-| Mouse position relative to the canvas, in CSS pixels, turned into a tile.
`offsetX`/`offsetY` are relative to the event's target element, which is the
canvas (it fills this wrapper exactly). The camera is the one `scene` draws
with in a window of this size.

Pointing at a tower or gate, base or top, points at its tile, as the eye
expects. While a command is aimed it is the ground that counts, so a tower
standing in front of the road can't take the aim.

-}
tileUnderMouse : Session -> Window -> Decoder (Maybe Tile)
tileUnderMouse session window =
    let
        game : Game
        game =
            Session.game session

        level : Level
        level =
            Game.level game

        solids : List Picking.Solid
        solids =
            case Aim.inForce game session.aim of
                Aiming _ ->
                    []

                NotAiming ->
                    Render.Structures.solids game

        viewport : Picking.Viewport
        viewport =
            Layout.boardViewport window
    in
    Decode.map2
        (\x y -> Picking.pointedAt solids (Level.size level) (Render.Camera.forLevel level viewport) viewport (Point2d.pixels x y))
        (Decode.field "offsetX" Decode.float)
        (Decode.field "offsetY" Decode.float)


{-| A click on the board, as `boardClick` decides. A click with nothing
to do points at the tile clicked (or at nothing, off the board), as the
mouse does when it moves: a touch screen has no hover, so tapping a tower
is how its description and range ring are shown.
-}
clickDecoder : Session -> Window -> Decoder Msg
clickDecoder session window =
    tileUnderMouse session window
        |> Decode.map
            (\tile ->
                Maybe.andThen (boardClick session) tile
                    |> Maybe.withDefault (PointAtTile tile)
            )


{-| What a click on a tile does: while a command is aimed (and usable),
use it there, on any tile; otherwise, on a lane tile, send the selected
unit to that lane; on a tower sappers could attack, mark it for them (or
take the mark off); elsewhere, nothing.
-}
boardClick : Session -> Tile -> Maybe Msg
boardClick session tile =
    case Aim.inForce (Session.game session) session.aim of
        Aiming command ->
            Just (UseCommandAt command tile)

        NotAiming ->
            case Level.laneAt (Game.level (Session.game session)) tile of
                Just lane ->
                    Just (DeployToLane lane)

                Nothing ->
                    if Game.canMark tile (Session.game session) then
                        Just (MarkTower tile)

                    else
                        Nothing



-- DRAWING


{-| The board, drawn with the lights `Scene3d.sunny` uses. It is built
with `Scene3d.custom` only to choose the antialiasing: on a high-DPI
screen the canvas draws at the screen's resolution (supersampling by the
pixel ratio, which also smooths edges) while keeping its size in CSS
pixels, so the mouse still works in CSS pixels; at 1x it multisamples,
as `sunny` does.
-}
scene : { screen | window : Window, pixelRatio : Float } -> Session -> Html Msg
scene screen session =
    let
        game : Game
        game =
            Session.game session

        upDirection : Direction3d.Direction3d WorldCoordinates
        upDirection =
            Direction3d.positiveZ

        scale : Float
        scale =
            Layout.drawingScale screen.pixelRatio
    in
    Scene3d.custom
        { lights =
            Scene3d.threeLights
                (Light.directional (Light.castsShadows False)
                    { direction = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
                    , intensity = Illuminance.lux 80000
                    , chromaticity = Light.sunlight
                    }
                )
                (Light.overhead { upDirection = upDirection, chromaticity = Light.skylight, intensity = Illuminance.lux 20000 })
                (Light.overhead { upDirection = Direction3d.reverse upDirection, chromaticity = Light.daylight, intensity = Illuminance.lux 15000 })
        , exposure = Scene3d.exposureValue 15
        , toneMapping = Scene3d.noToneMapping
        , whiteBalance = Light.daylight
        , antialiasing =
            if scale > 1 then
                Scene3d.supersampling scale

            else
                Scene3d.multisampling
        , dimensions = Layout.boardDimensions screen.window
        , camera = Render.Camera.forLevel (Game.level game) (Layout.boardViewport screen.window)
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            Render.Board.entity (LevelInPlay.board session.play)
                :: Render.Structures.entity game
                :: Render.Board.hoverHighlight session.hoveredTile
                :: Scene3d.group (Render.Rings.entities (rangeRings game session.hoveredTile))
                :: (case aimRing session of
                        Just ring ->
                            Render.Rings.reach ring

                        Nothing ->
                            Scene3d.nothing
                   )
                :: Render.Board.outlines
                    (case session.hoveredTile of
                        Just tile ->
                            Game.spedUpBy tile game |> List.map .tile

                        Nothing ->
                            []
                    )
                :: (case Game.markedTower game of
                        Just tower ->
                            Render.Structures.mark tower

                        Nothing ->
                            Scene3d.nothing
                   )
                :: Render.Entries.entities game
                ++ battleEntities game
        }


{-| While the player aims a command, its reach around the hovered tile:
where it would land if clicked. Nothing when not aiming (or the aim has
lapsed) or when the mouse is off the board.
-}
aimRing : Session -> Maybe { tile : Tile, radius : Length.Length }
aimRing session =
    case ( Aim.inForce (Session.game session) session.aim, session.hoveredTile ) of
        ( Aiming command, Just tile ) ->
            case (Command.stats command).effect of
                Command.Hasten hasten ->
                    Just { tile = tile, radius = hasten.radius }

        ( Aiming _, Nothing ) ->
            Nothing

        ( NotAiming, _ ) ->
            Nothing


{-| A tower's range ring: centred on its tile, as wide as its kind's
range (how far it shoots, or for a lookout how far its speed-up reaches). A
mortar has a second, inside: its blind spot.
-}
type alias Ring =
    { tile : Tile
    , kind : Tower.TowerKind
    , radius : Length.Length
    }


{-| Which towers' range rings to draw (the owner's choice in Phase 8):
every standing tower's while the player plans, before the assault and
between waves; during the battle and after the end, only the hovered
tower's. Rubble has none.
-}
rangeRings : Game -> Maybe Tile -> List Ring
rangeRings game hovered =
    let
        planning : Bool
        planning =
            case Game.status game of
                Planning ->
                    True

                BetweenWaves ->
                    True

                Assault _ ->
                    False

                Over _ ->
                    False
    in
    Game.towers game
        |> List.filter (\tower -> tower.condition /= Battle.Destroyed && (planning || Just tower.tile == hovered))
        |> List.concatMap
            (\tower ->
                { tile = tower.tile, kind = tower.kind, radius = (Tower.stats tower.kind).range }
                    :: (case Tower.blindSpot tower.kind of
                            Just radius ->
                                [ { tile = tower.tile, kind = tower.kind, radius = radius } ]

                            Nothing ->
                                []
                       )
            )


{-| Units are drawn during the assault and frozen after the end; bolts only
while the assault runs. Nothing is on the field while planning. Health
bars (`Render.Bars`) go over whatever is hurt, units, towers and gates,
from the assault on; while planning nothing is hurt.
-}
battleEntities : Game -> List (Scene3d.Entity WorldCoordinates)
battleEntities game =
    case Game.status game of
        Assault _ ->
            Render.Units.entities (Game.units game) ++ Render.Shots.entities (Game.shots game) ++ Render.Shots.shells (Game.shells game) ++ Render.Bars.entities (Render.Bars.bars game)

        Planning ->
            stillEntities game

        BetweenWaves ->
            stillEntities game

        Over _ ->
            stillEntities game


stillEntities : Game -> List (Scene3d.Entity WorldCoordinates)
stillEntities game =
    Render.Units.entities (Game.units game) ++ Render.Bars.entities (Render.Bars.bars game)

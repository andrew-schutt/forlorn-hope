module Render.Camera exposing (camera, elevationInRadians, forLevel)

{-| The camera: it looks north over the board from the south, tilted 55°
down, so west is on the left of the screen (most levels run from there to
a keep on the right), and it is aimed and pulled back so the level fills the canvas,
whatever the canvas's shape.

Sizes are in CSS pixels: `elm-3d-scene` sizes the canvas element in CSS
pixels (high-DPI screens get a bigger drawing buffer through
supersampling, not a bigger element), so mouse `offsetX`/`offsetY`
values are in the same units.

-}

import Angle exposing (Angle)
import Camera3d exposing (Camera3d)
import Game.Board as Board
import Game.Level as Level exposing (Level)
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels
import Point2d
import Point3d exposing (Point3d)
import Point3d.Projection
import Rectangle2d
import Render.Board
import Render.Picking as Picking
import Render.Structures


{-| A level's camera: it frames the level's board and the tops of its
keep, towers and gates (`Render.Structures.tops`).
-}
forLevel : Level -> Picking.Viewport -> Camera3d Meters WorldCoordinates
forLevel level viewport =
    camera (Level.size level) (Render.Structures.tops level) viewport


{-| The camera for a board of this size, with structures reaching up to
the given points, on a canvas of this size. It frames the board, the
rim of ground (`Render.Board.rim`) drawn around it and those points so they span 94%
of the canvas's width or height (whichever binds first) with their
middle at the canvas's middle.

The fit is found step by step: project everything, then move the aim
point towards the middle of what is drawn and the camera nearer or
farther by how much too big or small it is. Twenty steps settle it to
well within a pixel on every shipped level and every window tested in
`PickingTest`; the projection is cheap, so it runs in `view`.

-}
camera : Board.Size -> List (Point3d Meters WorldCoordinates) -> Picking.Viewport -> Camera3d Meters WorldCoordinates
camera size tops viewport =
    let
        w : Float
        w =
            toFloat size.columns

        h : Float
        h =
            toFloat size.rows

        points : List (Point3d Meters WorldCoordinates)
        points =
            [ Point3d.meters -Render.Board.rim -Render.Board.rim 0
            , Point3d.meters (w + Render.Board.rim) -Render.Board.rim 0
            , Point3d.meters -Render.Board.rim (h + Render.Board.rim) 0
            , Point3d.meters (w + Render.Board.rim) (h + Render.Board.rim) 0
            ]
                ++ tops

        start : Aim
        start =
            { x = w / 2, y = h / 2, distance = 3 * (w + h + 1) }
    in
    List.foldl (\_ aim -> refine viewport points aim) start (List.range 1 20)
        |> toCamera


{-| Where the camera looks (a point on the ground) and how far it stands
from it, in meters.
-}
type alias Aim =
    { x : Float
    , y : Float
    , distance : Float
    }


elevation : Angle
elevation =
    Angle.degrees 55


{-| How far the camera looks down from the horizon, so things that should
face it (health bars) can be tilted to match.
-}
elevationInRadians : Float
elevationInRadians =
    Angle.inRadians elevation


fieldOfView : Angle
fieldOfView =
    Angle.degrees 40


{-| How much of the canvas the picture spans on the side that binds.
-}
fill : Float
fill =
    0.94


toCamera : Aim -> Camera3d Meters WorldCoordinates
toCamera aim =
    Camera3d.orbitZ
        { focalPoint = Point3d.meters aim.x aim.y 0
        , azimuth = Angle.degrees -90
        , elevation = elevation
        , distance = Length.meters aim.distance
        , projection = Camera3d.Perspective
        , fov = Camera3d.angle fieldOfView
        }


refine : Picking.Viewport -> List (Point3d Meters WorldCoordinates) -> Aim -> Aim
refine viewport points aim =
    let
        width : Float
        width =
            Pixels.toFloat viewport.width

        height : Float
        height =
            Pixels.toFloat viewport.height

        -- Screen coordinates with y up, (0, 0) at the bottom-left corner.
        onScreen : List { x : Float, y : Float }
        onScreen =
            List.map
                (Point3d.Projection.toScreenSpace (toCamera aim)
                    (Rectangle2d.from Point2d.origin (Point2d.pixels width height))
                    >> Point2d.toPixels
                )
                points

        bounds : (List Float -> Maybe Float) -> ({ x : Float, y : Float } -> Float) -> Float
        bounds pickOne coordinate =
            List.map coordinate onScreen |> pickOne |> Maybe.withDefault 0

        left : Float
        left =
            bounds List.minimum .x

        right : Float
        right =
            bounds List.maximum .x

        bottom : Float
        bottom =
            bounds List.minimum .y

        top : Float
        top =
            bounds List.maximum .y

        -- Pixels per meter on the ground at the aim point, across the
        -- screen; along the ground northwards it is foreshortened by the
        -- camera's tilt.
        pixelsPerMeter : Float
        pixelsPerMeter =
            height / (2 * aim.distance * tan (Angle.inRadians fieldOfView / 2))

        tooBig : Float
        tooBig =
            max ((right - left) / (fill * width)) ((top - bottom) / (fill * height))
    in
    { x = aim.x + ((left + right) / 2 - width / 2) / pixelsPerMeter
    , y = aim.y + ((bottom + top) / 2 - height / 2) / (pixelsPerMeter * Angle.sin elevation)
    , distance = aim.distance * tooBig
    }

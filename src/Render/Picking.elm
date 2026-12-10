module Render.Picking exposing (ScreenCoordinates, Viewport, tileAt)

{-| Turn a point on the canvas into the board tile under it.

No meshes are ray-cast: the board is flat, so we cast a ray from the camera
through the screen point and intersect it with the ground plane (z = 0).

-}

import Axis3d exposing (Axis3d)
import Camera3d exposing (Camera3d)
import Game.Board as Board exposing (Tile)
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels exposing (Pixels)
import Plane3d
import Point2d exposing (Point2d)
import Point3d exposing (Point3d)
import Quantity exposing (Quantity)
import Rectangle2d exposing (Rectangle2d)
import Vector3d


{-| Canvas coordinates in CSS pixels, DOM convention: (0, 0) is the top-left
corner and y grows downwards (exactly what a mouse event's `offsetX` /
`offsetY` report).
-}
type ScreenCoordinates
    = ScreenCoordinates Never


{-| Size of the canvas, in CSS pixels (the same unit as the mouse position).
-}
type alias Viewport =
    { width : Quantity Float Pixels
    , height : Quantity Float Pixels
    }


tileAt : Board.Size -> Camera3d Meters WorldCoordinates -> Viewport -> Point2d Pixels ScreenCoordinates -> Maybe Tile
tileAt boardSize camera viewport screenPoint =
    let
        -- elm-3d-camera wants the screen as a rectangle from its bottom-left
        -- to its top-right corner; in DOM coordinates the bottom-left corner
        -- is (0, height) and the top-right corner is (width, 0).
        screen : Rectangle2d Pixels ScreenCoordinates
        screen =
            Rectangle2d.from
                (Point2d.xy Quantity.zero viewport.height)
                (Point2d.xy viewport.width Quantity.zero)

        ray : Axis3d Meters WorldCoordinates
        ray =
            Camera3d.ray camera screen screenPoint
    in
    Axis3d.intersectionWithPlane Plane3d.xy ray
        |> Maybe.andThen
            (\hit ->
                -- The ray is an infinite line, so it can also "hit" the
                -- ground behind the camera. Only accept hits in front of it.
                if isInFront ray hit then
                    Board.tileAt boardSize (Point2d.xy (Point3d.xCoordinate hit) (Point3d.yCoordinate hit))

                else
                    Nothing
            )


isInFront : Axis3d Meters WorldCoordinates -> Point3d Meters WorldCoordinates -> Bool
isInFront ray point =
    Vector3d.from (Axis3d.originPoint ray) point
        |> Vector3d.componentIn (Axis3d.direction ray)
        |> Quantity.greaterThanZero

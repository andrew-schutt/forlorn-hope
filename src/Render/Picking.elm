module Render.Picking exposing (ScreenCoordinates, Solid, Viewport, pointedAt, tileAt)

{-| Turn a point on the canvas into the board tile under it.

No meshes are ray-cast: we cast a ray from the camera through the screen
point and meet it with the ground plane (z = 0), and, for `pointedAt`, with
an upright box around each tower and gate.

-}

import Axis3d exposing (Axis3d)
import Camera3d exposing (Camera3d)
import Direction3d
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


{-| An upright box standing on the middle of a tile, about the size of what
is drawn there (`Render.Structures.solids`), in meters.
-}
type alias Solid =
    { tile : Tile
    , halfWidth : Float
    , height : Float
    }


{-| The tile of what is drawn under a point: a tower's or gate's tile when
the point is on it, even where its top covers the ground behind, and
otherwise the ground tile there.
-}
pointedAt : List Solid -> Board.Size -> Camera3d Meters WorldCoordinates -> Viewport -> Point2d Pixels ScreenCoordinates -> Maybe Tile
pointedAt solids boardSize camera viewport screenPoint =
    let
        ray : Axis3d Meters WorldCoordinates
        ray =
            rayThrough camera viewport screenPoint
    in
    -- A solid stands on the ground and the ray comes down from above, so it
    -- meets the solid before any ground the solid hides.
    solids
        |> List.filterMap (\solid -> distanceTo solid ray |> Maybe.map (Tuple.pair solid.tile))
        |> List.sortBy Tuple.second
        |> List.head
        |> Maybe.map (Tuple.first >> Just)
        |> Maybe.withDefault (tileAt boardSize camera viewport screenPoint)


{-| How far along the ray (from the camera) it enters the box, or nothing
if it misses it or the box is behind the camera. The box is where three
slabs overlap, one per axis: the ray is inside from the last slab it
enters until the first it leaves.
-}
distanceTo : Solid -> Axis3d Meters WorldCoordinates -> Maybe Float
distanceTo { tile, halfWidth, height } ray =
    let
        middle : { x : Float, y : Float }
        middle =
            Point2d.toMeters (Board.tileCenter tile)

        from : { x : Float, y : Float, z : Float }
        from =
            Point3d.toMeters (Axis3d.originPoint ray)

        along : { x : Float, y : Float, z : Float }
        along =
            Direction3d.unwrap (Axis3d.direction ray)

        slab : Float -> Float -> Float -> Float -> ( Float, Float )
        slab low high start step =
            if step == 0 then
                -- Parallel to the slab: always in it, or never.
                if start >= low && start <= high then
                    ( -infinity, infinity )

                else
                    ( infinity, -infinity )

            else
                ( min ((low - start) / step) ((high - start) / step), max ((low - start) / step) ((high - start) / step) )

        slabs : List ( Float, Float )
        slabs =
            [ slab (middle.x - halfWidth) (middle.x + halfWidth) from.x along.x
            , slab (middle.y - halfWidth) (middle.y + halfWidth) from.y along.y
            , slab 0 height from.z along.z
            ]

        enters : Float
        enters =
            List.foldl (Tuple.first >> max) 0 slabs

        leaves : Float
        leaves =
            List.foldl (Tuple.second >> min) infinity slabs
    in
    if enters <= leaves then
        Just enters

    else
        Nothing


infinity : Float
infinity =
    1 / 0


{-| The ground tile under a point, whatever stands in front of it.
-}
tileAt : Board.Size -> Camera3d Meters WorldCoordinates -> Viewport -> Point2d Pixels ScreenCoordinates -> Maybe Tile
tileAt boardSize camera viewport screenPoint =
    let
        ray : Axis3d Meters WorldCoordinates
        ray =
            rayThrough camera viewport screenPoint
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


{-| The line of sight through a point on the canvas.
-}
rayThrough : Camera3d Meters WorldCoordinates -> Viewport -> Point2d Pixels ScreenCoordinates -> Axis3d Meters WorldCoordinates
rayThrough camera viewport screenPoint =
    let
        -- elm-3d-camera wants the screen as a rectangle from its bottom-left
        -- to its top-right corner; in DOM coordinates the bottom-left corner
        -- is (0, height) and the top-right corner is (width, 0).
        screen : Rectangle2d Pixels ScreenCoordinates
        screen =
            Rectangle2d.from
                (Point2d.xy Quantity.zero viewport.height)
                (Point2d.xy viewport.width Quantity.zero)
    in
    Camera3d.ray camera screen screenPoint


isInFront : Axis3d Meters WorldCoordinates -> Point3d Meters WorldCoordinates -> Bool
isInFront ray point =
    Vector3d.from (Axis3d.originPoint ray) point
        |> Vector3d.componentIn (Axis3d.direction ray)
        |> Quantity.greaterThanZero

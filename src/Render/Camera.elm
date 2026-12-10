module Render.Camera exposing (camera, viewport, viewportHeight, viewportWidth)

{-| The fixed camera and canvas size.

Sizes are in CSS pixels. `elm-3d-scene` sizes the canvas element in CSS pixels
from these numbers (it only multiplies the internal drawing buffer when
supersampling, which we don't use), so mouse `offsetX`/`offsetY` values are in
the same units.

-}

import Angle
import Camera3d exposing (Camera3d)
import Game.Board as Board
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels exposing (Pixels)
import Point3d
import Quantity exposing (Quantity)
import Render.Picking as Picking


viewportWidth : Quantity Int Pixels
viewportWidth =
    Pixels.int 960


viewportHeight : Quantity Int Pixels
viewportHeight =
    Pixels.int 600


{-| The same size as `Picking.Viewport`. This is the single source of the
canvas size: the CSS does not set it.
-}
viewport : Picking.Viewport
viewport =
    { width = Quantity.toFloatQuantity viewportWidth
    , height = Quantity.toFloatQuantity viewportHeight
    }


{-| Looks north at the middle of the board from the south, tilted down, so the
spawn edge is on the left of the screen and the keep on the right.

The distance was chosen by eye to frame a 15 x 9 board, then pulled back 10%
so a keep or tower on a near corner tile isn't cut off. Other boards scale it
by whichever side needs more room, so the whole board stays in view (tested
on five board shapes in `PickingTest`).

-}
camera : Board.Size -> Camera3d Meters WorldCoordinates
camera size =
    let
        scale : Float
        scale =
            max (toFloat size.columns / 15) (toFloat size.rows / 9)
    in
    Camera3d.orbitZ
        { focalPoint = Point3d.meters (toFloat size.columns / 2) (toFloat size.rows / 2) 0
        , azimuth = Angle.degrees -90
        , elevation = Angle.degrees 55
        , distance = Length.meters (17 * 1.1 * scale)
        , projection = Camera3d.Perspective
        , fov = Camera3d.angle (Angle.degrees 40)
        }

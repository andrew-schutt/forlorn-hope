module Render.Camera exposing (camera, viewportHeight, viewportWidth)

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


viewportWidth : Quantity Int Pixels
viewportWidth =
    Pixels.int 960


viewportHeight : Quantity Int Pixels
viewportHeight =
    Pixels.int 600


{-| Looks north at the middle of the board from the south, tilted down, so the
spawn edge is on the left of the screen and the keep on the right.
-}
camera : Camera3d Meters WorldCoordinates
camera =
    Camera3d.orbitZ
        { focalPoint = Point3d.meters (toFloat Board.columns / 2) (toFloat Board.rows / 2) 0
        , azimuth = Angle.degrees -90
        , elevation = Angle.degrees 55
        , distance = Length.meters 17
        , projection = Camera3d.Perspective
        , fov = Camera3d.angle (Angle.degrees 40)
        }

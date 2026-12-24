module Game.World exposing (WorldCoordinates)

{-| The coordinate system of the game world.

Axes: X points east (on most levels, from the attackers towards the keep), Y points
north, Z points up. One tile is one meter.

-}


{-| A phantom type: it is never constructed, it only tags geometry
(`Point3d Meters WorldCoordinates`, ...) so the compiler can stop world
positions from being mixed up with screen positions or local model space.
-}
type WorldCoordinates
    = WorldCoordinates Never

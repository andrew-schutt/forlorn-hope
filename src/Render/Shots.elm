module Render.Shots exposing (entities)

{-| Tower bolts: a small glowing sphere travelling from the tower to the unit
it hit, over the bolt's lifetime. The number of bolts is capped by the
simulation (`Game.maxShots`).
-}

import Color
import Game exposing (Shot)
import Game.World exposing (WorldCoordinates)
import Length
import Point2d
import Point3d
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Sphere3d


entities : List Shot -> List (Entity WorldCoordinates)
entities shots =
    List.map shotEntity shots


shotEntity : Shot -> Entity WorldCoordinates
shotEntity shot =
    let
        travelled : Float
        travelled =
            1 - toFloat shot.ticksLeft / toFloat Game.shotLifetimeTicks

        { x, y } =
            Point2d.toMeters (Point2d.interpolateFrom shot.from shot.to travelled)

        -- From the tower top (1.5 m) down to unit height (0.3 m).
        z : Float
        z =
            1.5 - 1.2 * travelled
    in
    Scene3d.sphere (Material.color (Color.rgb255 255 236 140))
        (Sphere3d.atPoint (Point3d.meters x y z) (Length.meters 0.09))

module Render.Shots exposing (entities)

{-| Bolts: a small glowing sphere travelling from whoever fired (a tower, or
a catapult) to what it hit, over the bolt's lifetime. Every bolt is drawn
the same way, falling from tower height to unit height, so a catapult's
shot looks like an arrow (see OPEN-QUESTIONS). The number of bolts is capped by the
simulation (`Battle.maxShots`).
-}

import Color
import Game.Battle as Battle exposing (Shot)
import Game.Ticks as Ticks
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
            1 - toFloat (Ticks.toInt shot.ticksLeft) / toFloat (Ticks.toInt Battle.shotLifetimeTicks)

        { x, y } =
            Point2d.toMeters (Point2d.interpolateFrom shot.from shot.to travelled)

        -- From the tower top (1.5 m) down to unit height (0.3 m).
        z : Float
        z =
            1.5 - 1.2 * travelled
    in
    Scene3d.sphere (Material.color (Color.rgb255 255 236 140))
        (Sphere3d.atPoint (Point3d.meters x y z) (Length.meters 0.09))

module Render.Shots exposing (entities, shells)

{-| What is in the air. A shot shows a hit already dealt, over its short
life: an arrow (a small glowing sphere, for bolts and catapults too), a
cannon's ball running along the ground with a trail of fire, a spark of lightning, or a shell
bursting. A mortar's shell is still on its way: it flies in an arc, and a
red mark on the ground shows where it will land, so the player can see it
miss. The number of shots is capped by the simulation (`Battle.maxShots`),
and each mortar has one shell in the air at most.
-}

import Color
import Cylinder3d
import Direction3d
import Game.Battle as Battle exposing (Shell, Shot, ShotLook(..))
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


{-| The shells in the air, each with its mark on the ground.
-}
shells : List Shell -> List (Entity WorldCoordinates)
shells inTheAir =
    List.map shellEntity inTheAir


shotEntity : Shot -> Entity WorldCoordinates
shotEntity shot =
    let
        travelled : Float
        travelled =
            1 - toFloat (Ticks.toInt shot.ticksLeft) / toFloat (Ticks.toInt (Battle.shotLifetime shot.look))

        { x, y } =
            Point2d.toMeters (Point2d.interpolateFrom shot.from shot.to travelled)
    in
    case shot.look of
        Arrow ->
            -- From the tower top (1.5 m) down to unit height (0.3 m).
            Scene3d.sphere (Material.color (Color.rgb255 255 236 140))
                (Sphere3d.atPoint (Point3d.meters x y (1.5 - 1.2 * travelled)) (Length.meters 0.09))

        Ball ->
            -- A flash along everything it has gone through, and the ball.
            let
                muzzle : { x : Float, y : Float }
                muzzle =
                    Point2d.toMeters shot.from
            in
            Scene3d.group
                [ Cylinder3d.from (Point3d.meters muzzle.x muzzle.y 0.35) (Point3d.meters x y 0.35) (Length.meters 0.07)
                    |> Maybe.map (Scene3d.cylinder (Material.color (Color.rgb255 255 190 90)))
                    -- No line yet on the first frame.
                    |> Maybe.withDefault Scene3d.nothing
                , Scene3d.sphere (Material.color (Color.rgb255 40 40 48))
                    (Sphere3d.atPoint (Point3d.meters x y 0.35) (Length.meters 0.2))
                ]

        Spark ->
            let
                from : { x : Float, y : Float }
                from =
                    Point2d.toMeters shot.from

                to : { x : Float, y : Float }
                to =
                    Point2d.toMeters shot.to
            in
            Cylinder3d.from (Point3d.meters from.x from.y 0.5) (Point3d.meters to.x to.y 0.5) (Length.meters 0.04)
                |> Maybe.map (Scene3d.cylinder (Material.color (Color.rgb255 210 180 255)))
                -- No line to draw between two units on one spot.
                |> Maybe.withDefault Scene3d.nothing

        Burst ->
            Scene3d.sphere (Material.color (Color.rgb255 255 150 60))
                (Sphere3d.atPoint (Point3d.meters x y 0.1) (Length.meters (0.25 + 0.5 * travelled)))


shellEntity : Shell -> Entity WorldCoordinates
shellEntity shell =
    let
        travelled : Float
        travelled =
            1 - toFloat (Ticks.toInt shell.left) / toFloat (max 1 (Ticks.toInt shell.flight))

        { x, y } =
            Point2d.toMeters (Point2d.interpolateFrom shell.from shell.at travelled)

        mark : { x : Float, y : Float }
        mark =
            Point2d.toMeters shell.at
    in
    Scene3d.group
        [ Scene3d.sphere (Material.color (Color.rgb255 30 30 34))
            (Sphere3d.atPoint (Point3d.meters x y (0.6 + 8 * travelled * (1 - travelled))) (Length.meters 0.14))
        , Scene3d.cylinder (Material.color (Color.rgb255 220 70 50))
            (Cylinder3d.startingAt (Point3d.meters mark.x mark.y 0.03) Direction3d.positiveZ { radius = Length.meters 0.12, length = Length.meters 0.02 })
        ]

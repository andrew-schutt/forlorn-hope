module Render.Structures exposing (entity)

{-| The keep and the defenders' towers, from the fixed level.

`Scene3d.block` and `Scene3d.cylinder` reuse one shared mesh per primitive
inside elm-3d-scene and only place it with a transform, so drawing many of
them does not build new meshes.

-}

import Block3d
import Color
import Cylinder3d
import Direction3d
import Game.Board as Board exposing (Tile)
import Game.Level as Level
import Game.World exposing (WorldCoordinates)
import Length
import Point2d
import Point3d
import Scene3d exposing (Entity)
import Scene3d.Material as Material


entity : Entity WorldCoordinates
entity =
    Scene3d.group (keep :: List.map (\site -> tower site.tile) Level.level.towers)


keep : Entity WorldCoordinates
keep =
    let
        columns : List Int
        columns =
            List.map Tuple.first Level.level.keep

        rows : List Int
        rows =
            List.map Tuple.second Level.level.keep

        lowest : List Int -> Float
        lowest values =
            List.minimum values |> Maybe.withDefault 0 |> toFloat

        highest : List Int -> Float
        highest values =
            List.maximum values |> Maybe.withDefault 0 |> toFloat
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 120 116 128))
            (Block3d.from
                (Point3d.meters (lowest columns + 0.08) (lowest rows + 0.08) 0)
                (Point3d.meters (highest columns + 0.92) (highest rows + 0.92) 1.6)
            )
        , Scene3d.block (Material.matte (Color.rgb255 92 70 110))
            (Block3d.from
                (Point3d.meters (lowest columns + 0.25) (lowest rows + 0.9) 1.6)
                (Point3d.meters (highest columns + 0.75) (highest rows + 0.1) 2.4)
            )
        ]


tower : Tile -> Entity WorldCoordinates
tower tile =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 96 92 100))
            (Block3d.from (Point3d.meters (x - 0.4) (y - 0.4) 0) (Point3d.meters (x + 0.4) (y + 0.4) 0.3))
        , Scene3d.cylinder (Material.matte (Color.rgb255 140 136 146))
            (Cylinder3d.startingAt (Point3d.meters x y 0.3)
                Direction3d.positiveZ
                { radius = Length.meters 0.3, length = Length.meters 1.1 }
            )
        , Scene3d.cylinder (Material.matte (Color.rgb255 70 90 140))
            (Cylinder3d.startingAt (Point3d.meters x y 1.4)
                Direction3d.positiveZ
                { radius = Length.meters 0.36, length = Length.meters 0.15 }
            )
        ]

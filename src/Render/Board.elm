module Render.Board exposing (entity)

{-| Static board geometry.

All tiles are merged into one mesh, built once as a top-level value, so the
whole grid is a single draw call. Gaps between tiles let the darker ground
plane show through as grid lines.

-}

import Color
import Game.Board as Board exposing (Tile)
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point3d exposing (Point3d)
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Scene3d.Mesh as Mesh
import Triangle3d exposing (Triangle3d)


entity : Entity WorldCoordinates
entity =
    Scene3d.group
        [ Scene3d.mesh (Material.matte (Color.rgb255 52 58 48)) groundMesh
        , Scene3d.mesh (Material.matte (Color.rgb255 112 142 86)) tilesMesh
        ]


{-| One large quad slightly below the tiles.
-}
groundMesh : Mesh.Uniform WorldCoordinates
groundMesh =
    let
        margin : Float
        margin =
            0.5

        w : Float
        w =
            toFloat Board.columns

        h : Float
        h =
            toFloat Board.rows
    in
    Mesh.facets
        (quad
            (Point3d.meters -margin -margin -0.01)
            (Point3d.meters (w + margin) -margin -0.01)
            (Point3d.meters (w + margin) (h + margin) -0.01)
            (Point3d.meters -margin (h + margin) -0.01)
        )


tilesMesh : Mesh.Uniform WorldCoordinates
tilesMesh =
    Mesh.facets (List.concatMap tileTriangles Board.allTiles)


tileTriangles : Tile -> List (Triangle3d Meters WorldCoordinates)
tileTriangles ( column, row ) =
    let
        inset : Float
        inset =
            0.04

        x0 : Float
        x0 =
            toFloat column + inset

        y0 : Float
        y0 =
            toFloat row + inset

        x1 : Float
        x1 =
            toFloat (column + 1) - inset

        y1 : Float
        y1 =
            toFloat (row + 1) - inset
    in
    quad
        (Point3d.meters x0 y0 0)
        (Point3d.meters x1 y0 0)
        (Point3d.meters x1 y1 0)
        (Point3d.meters x0 y1 0)


{-| Two triangles, counter-clockwise when seen from above.
-}
quad :
    Point3d Meters WorldCoordinates
    -> Point3d Meters WorldCoordinates
    -> Point3d Meters WorldCoordinates
    -> Point3d Meters WorldCoordinates
    -> List (Triangle3d Meters WorldCoordinates)
quad a b c d =
    [ Triangle3d.from a b c, Triangle3d.from a c d ]

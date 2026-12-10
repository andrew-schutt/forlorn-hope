module Render.Board exposing (entity, hoverHighlight)

{-| Static board geometry, plus the hover highlight.

Tiles are merged into a few meshes, one per color (grass, lane, spawn), built
once as top-level values, so the whole board is a handful of draw calls no
matter how many tiles it has. Gaps between tiles let the darker ground plane
show through as grid lines.

-}

import Color exposing (Color)
import Game.Board as Board exposing (Tile)
import Game.Level as Level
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
        , Scene3d.mesh (Material.matte (Color.rgb255 112 142 86)) grassMesh
        , Scene3d.mesh (Material.matte (Color.rgb255 176 150 104)) laneMesh
        , Scene3d.mesh (Material.matte (Color.rgb255 170 84 70)) spawnMesh
        ]


{-| A flat marker over the tile under the cursor. Drawn with an unlit color so
it reads clearly whatever the lighting.
-}
hoverHighlight : Maybe Tile -> Entity WorldCoordinates
hoverHighlight hovered =
    case hovered of
        Just ( column, row ) ->
            let
                x0 : Float
                x0 =
                    toFloat column + 0.02

                y0 : Float
                y0 =
                    toFloat row + 0.02
            in
            Scene3d.quad (Material.color highlightColor)
                (Point3d.meters x0 y0 0.02)
                (Point3d.meters (x0 + 0.96) y0 0.02)
                (Point3d.meters (x0 + 0.96) (y0 + 0.96) 0.02)
                (Point3d.meters x0 (y0 + 0.96) 0.02)

        Nothing ->
            Scene3d.nothing


highlightColor : Color
highlightColor =
    Color.rgb255 250 214 92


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


laneTiles : List Tile
laneTiles =
    List.concatMap Level.laneTiles Level.level.lanes


spawnTiles : List Tile
spawnTiles =
    List.filterMap (\lane -> List.head lane.waypoints) Level.level.lanes


grassMesh : Mesh.Uniform WorldCoordinates
grassMesh =
    Board.allTiles
        |> List.filter (\tile -> not (List.member tile laneTiles))
        |> tilesMesh


laneMesh : Mesh.Uniform WorldCoordinates
laneMesh =
    laneTiles
        |> List.filter (\tile -> not (List.member tile spawnTiles))
        |> tilesMesh


spawnMesh : Mesh.Uniform WorldCoordinates
spawnMesh =
    tilesMesh spawnTiles


tilesMesh : List Tile -> Mesh.Uniform WorldCoordinates
tilesMesh tiles =
    Mesh.facets (List.concatMap tileTriangles tiles)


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

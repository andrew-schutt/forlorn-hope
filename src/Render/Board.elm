module Render.Board exposing (Meshes, builtFor, entity, hoverHighlight, laneColor, meshes, outlines, rim, tarColor)

{-| Static board geometry, plus the hover highlight and tile outlines.

Tiles are merged into a few meshes, one per color (grass, lane, tar,
spawn), so
the whole board is a handful of draw calls no matter how many tiles it has.
Building them is expensive, so `meshes` is called once when a level starts
and the result is kept in the model, never rebuilt in `view`. Gaps between tiles let the darker ground plane
show through as grid lines.

-}

import Color exposing (Color)
import Game.Board as Board exposing (Tile)
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point3d exposing (Point3d)
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Scene3d.Mesh as Mesh
import Triangle3d exposing (Triangle3d)


{-| The merged board meshes for one level, and the level they were built
from (so a test can check the board drawn is the level being played).
-}
type Meshes
    = Meshes
        { level : Level
        , ground : Mesh.Uniform WorldCoordinates
        , grass : Mesh.Uniform WorldCoordinates
        , lane : Mesh.Uniform WorldCoordinates
        , tar : Mesh.Uniform WorldCoordinates
        , spawn : Mesh.Uniform WorldCoordinates
        }


{-| Build the board meshes for a level. Expensive: call it once per level.
-}
meshes : Level -> Meshes
meshes level =
    let
        laneTiles : List Tile
        laneTiles =
            List.concatMap Lane.tiles (Level.lanes level)

        spawnTiles : List Tile
        spawnTiles =
            List.map (Lane.definition >> .start) (Level.lanes level)

        -- A tar pit on a spawn tile is still drawn as the spawn, so the
        -- player can see where units enter.
        tarTiles : List Tile
        tarTiles =
            List.filter (\tile -> not (List.member tile spawnTiles)) (Level.tarPits level)
    in
    Meshes
        { level = level
        , ground = groundMesh (Level.size level)
        , grass =
            Board.allTiles (Level.size level)
                |> List.filter (\tile -> not (List.member tile laneTiles))
                |> tilesMesh
        , lane =
            laneTiles
                |> List.filter (\tile -> not (List.member tile spawnTiles || List.member tile tarTiles))
                |> tilesMesh
        , tar = tilesMesh tarTiles
        , spawn = tilesMesh spawnTiles
        }


{-| @test-helper: only tests use this so far.
-}
builtFor : Meshes -> Level
builtFor (Meshes board) =
    board.level


entity : Meshes -> Entity WorldCoordinates
entity (Meshes board) =
    Scene3d.group
        [ Scene3d.mesh (Material.matte (Color.rgb255 52 58 48)) board.ground
        , Scene3d.mesh (Material.matte (Color.rgb255 112 142 86)) board.grass
        , Scene3d.mesh (Material.matte laneColor) board.lane
        , Scene3d.mesh (Material.matte tarColor) board.tar
        , Scene3d.mesh (Material.matte (Color.rgb255 170 84 70)) board.spawn
        ]


{-| A flat marker over the tile under the cursor. Drawn with an unlit color so
it reads clearly whatever the lighting.
-}
hoverHighlight : Maybe Tile -> Entity WorldCoordinates
hoverHighlight hovered =
    case hovered of
        Just { column, row } ->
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


{-| A white frame around each of these tiles, just above the board (the
towers a hovered lookout is speeding up). Four thin quads per tile.
-}
outlines : List Tile -> Entity WorldCoordinates
outlines tiles =
    let
        width : Float
        width =
            0.08

        frame : Tile -> List (Entity WorldCoordinates)
        frame { column, row } =
            let
                x0 : Float
                x0 =
                    toFloat column + 0.02

                y0 : Float
                y0 =
                    toFloat row + 0.02

                x1 : Float
                x1 =
                    x0 + 0.96

                y1 : Float
                y1 =
                    y0 + 0.96
            in
            [ strip x0 y0 x1 (y0 + width)
            , strip x0 (y1 - width) x1 y1
            , strip x0 y0 (x0 + width) y1
            , strip (x1 - width) y0 x1 y1
            ]

        strip : Float -> Float -> Float -> Float -> Entity WorldCoordinates
        strip left bottom right top =
            Scene3d.quad (Material.color outlineColor)
                (Point3d.meters left bottom 0.03)
                (Point3d.meters right bottom 0.03)
                (Point3d.meters right top 0.03)
                (Point3d.meters left top 0.03)
    in
    Scene3d.group (List.concatMap frame tiles)


outlineColor : Color
outlineColor =
    Color.rgb255 245 245 240


{-| The colour of lane tiles, which units walk on (`Render.UnitsTest`
checks unit colours stand out from it).
-}
laneColor : Color
laneColor =
    Color.rgb255 176 150 104


{-| The colour of tar tiles, which units also walk on.
-}
tarColor : Color
tarColor =
    Color.rgb255 34 28 26


highlightColor : Color
highlightColor =
    Color.rgb255 250 214 92


{-| How far the ground goes past the board on every side, in meters. The
camera frames it, and range rings stop at its edge.
-}
rim : Float
rim =
    0.5


{-| One large quad slightly below the tiles, with the `rim` around them.
-}
groundMesh : Board.Size -> Mesh.Uniform WorldCoordinates
groundMesh size =
    let
        w : Float
        w =
            toFloat size.columns

        h : Float
        h =
            toFloat size.rows
    in
    Mesh.facets
        (quad
            (Point3d.meters -rim -rim -0.01)
            (Point3d.meters (w + rim) -rim -0.01)
            (Point3d.meters (w + rim) (h + rim) -0.01)
            (Point3d.meters -rim (h + rim) -0.01)
        )


tilesMesh : List Tile -> Mesh.Uniform WorldCoordinates
tilesMesh tiles =
    Mesh.facets (List.concatMap tileTriangles tiles)


tileTriangles : Tile -> List (Triangle3d Meters WorldCoordinates)
tileTriangles { column, row } =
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

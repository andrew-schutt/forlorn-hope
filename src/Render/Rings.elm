module Render.Rings exposing (entities, hurried, reach)

{-| Rings on the ground. Towers' range rings: a thin circle around a
tower, as wide as its reach (which towers get one is `BoardView.rangeRings`'
choice). A command's reach while the player aims it (`reach`, from
`BoardView.aimRing`), and a small mark under each unit a rally has hurried
(`hurried`), both in the rally's light blue, apart from the towers'
cream and yellow.

Every ring is the same flat ring mesh, built once, scaled to the range
and moved onto the tower's tile: one draw call per ring. Scaling makes
the line wider on a longer range (4% of the radius: 6 cm for the
cauldron, 14 cm for the ballista), which reads fine. The color is unlit,
like the hover highlight, so it shows whatever the lighting: cream for
towers that shoot, the beacon's yellow for a lookout.

-}

import Color exposing (Color)
import Game.Board as Board exposing (Tile)
import Game.Tower as Tower exposing (TowerKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Point3d
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Scene3d.Mesh as Mesh
import Triangle3d exposing (Triangle3d)
import Vector3d


entities : List { ring | tile : Tile, kind : TowerKind, radius : Length } -> List (Entity WorldCoordinates)
entities =
    List.map entity


entity : { ring | tile : Tile, kind : TowerKind, radius : Length } -> Entity WorldCoordinates
entity { tile, kind, radius } =
    let
        center : { x : Float, y : Float }
        center =
            Point2d.toMeters (Board.tileCenter tile)
    in
    Scene3d.mesh (Material.color (colorOf kind)) unitRing
        |> Scene3d.scaleAbout Point3d.origin (Length.inMeters radius)
        -- Just above the tiles, the hover highlight (2 cm) and the lookout
        -- outlines (3 cm).
        |> Scene3d.translateBy (Vector3d.meters center.x center.y 0.04)


{-| A command's reach around a tile, while the player aims it.
-}
reach : { ring | tile : Tile, radius : Length } -> Entity WorldCoordinates
reach { tile, radius } =
    let
        center : { x : Float, y : Float }
        center =
            Point2d.toMeters (Board.tileCenter tile)
    in
    Scene3d.mesh (Material.color rallyBlue) unitRing
        |> Scene3d.scaleAbout Point3d.origin (Length.inMeters radius)
        -- Above the towers' rings (4 cm).
        |> Scene3d.translateBy (Vector3d.meters center.x center.y 0.05)


{-| A mark on the ground under a hurried unit's feet: a band from 0.18 m
to 0.26 m around it.
-}
hurried : Point2d Meters WorldCoordinates -> Entity WorldCoordinates
hurried at =
    let
        center : { x : Float, y : Float }
        center =
            Point2d.toMeters at
    in
    Scene3d.mesh (Material.color rallyBlue) markRing
        |> Scene3d.scaleAbout Point3d.origin 0.26
        |> Scene3d.translateBy (Vector3d.meters center.x center.y 0.05)


rallyBlue : Color
rallyBlue =
    Color.rgb255 110 200 255


colorOf : TowerKind -> Color
colorOf kind =
    case (Tower.stats kind).role of
        Tower.Shoots _ ->
            Color.rgb255 246 236 200

        Tower.Spots _ ->
            Color.rgb255 240 200 60


{-| A flat ring around the origin on the ground, from radius 0.96 to 1,
in 64 segments.
-}
unitRing : Mesh.Uniform WorldCoordinates
unitRing =
    ringMesh 0.96


{-| A wide flat ring, from radius 0.7 to 1, in 64 segments: thick enough
to see when scaled down under a unit.
-}
markRing : Mesh.Uniform WorldCoordinates
markRing =
    ringMesh 0.7


ringMesh : Float -> Mesh.Uniform WorldCoordinates
ringMesh inner =
    let
        segments : Int
        segments =
            64

        at : Float -> Int -> Point3d.Point3d Meters WorldCoordinates
        at r i =
            let
                angle : Float
                angle =
                    2 * pi * toFloat i / toFloat segments
            in
            Point3d.meters (r * cos angle) (r * sin angle) 0

        segment : Int -> List (Triangle3d Meters WorldCoordinates)
        segment i =
            [ Triangle3d.from (at inner i) (at 1 i) (at 1 (i + 1))
            , Triangle3d.from (at inner i) (at 1 (i + 1)) (at inner (i + 1))
            ]
    in
    Mesh.facets (List.concatMap segment (List.range 0 (segments - 1)))

module Render.Rings exposing (Meshes, Ring, arcs, around, count, entities, hurried, meshes, pieces, reach)

{-| Rings on the ground. Towers' range rings: a thin circle around a
tower, as wide as its reach (which towers get one is `BoardView.rangeRings`'
choice). A command's reach while the player aims it (`reach`, from
`BoardView.aimRing`), and a small mark under each unit a rally has hurried
(`hurried`), both in the rally's light blue, apart from the towers'
cream and yellow.

A command's reach and a mark are flat ring meshes built once, scaled and
moved into place. A range ring is trimmed to its board, so each has a mesh
of its own, built with the level (`meshes`). Either way it is one draw call
a ring. The line is 4% of the radius wide (6 cm for the cauldron, 24 cm for
the sniper). The color is unlit, like the hover highlight, so it shows
whatever the lighting: cream for towers that shoot, the beacon's yellow for a
lookout.

-}

import Angle
import Color exposing (Color)
import Game.Board as Board exposing (Tile)
import Game.Level as Level exposing (Level)
import Game.Tower as Tower exposing (TowerKind)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import Point2d exposing (Point2d)
import Point3d
import Render.Board
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Scene3d.Mesh as Mesh
import Triangle3d exposing (Triangle3d)
import Vector2d
import Vector3d


{-| The range rings of every tower that can stand on a level, a reserve's
sites included: built once, with the board (`LevelInPlay`), since each is
trimmed to its board.

The meshes stay inside a function, not in a list, because this sits in the
model and Elm's debugger (on in `npm run dev`) walks every list in the model
after every message. With the triangles in reach, The Last Keep ran at 11
frames a second there (`tools/browser/stress.sh ... last-keep`). So never
compare two sessions with `==`: Elm crashes on comparing functions.

-}
type Meshes
    = Meshes { count : Int, draw : List Ring -> List (Entity WorldCoordinates) }


{-| A tower's range ring: centred on its tile, as wide as its kind's
range (how far it shoots, or for a lookout how far its speed-up reaches). A
mortar has a second, inside: its blind spot.
-}
type alias Ring =
    { tile : Tile
    , kind : TowerKind
    , radius : Length
    }


{-| The rings of one tower.
-}
around : { tower | tile : Tile, kind : TowerKind } -> List Ring
around { tile, kind } =
    { tile = tile, kind = kind, radius = (Tower.stats kind).range }
        :: (case Tower.blindSpot kind of
                Just radius ->
                    [ { tile = tile, kind = kind, radius = radius } ]

                Nothing ->
                    []
           )


meshes : Level -> Meshes
meshes level =
    let
        -- Built here, outside `draw`, so once and not at every frame.
        built : List { ring : Ring, mesh : Mesh.Uniform WorldCoordinates }
        built =
            (Level.towers level ++ List.concatMap Level.waveSites (Level.waves level))
                |> List.concatMap around
                |> List.map (\ring -> { ring = ring, mesh = Mesh.facets (List.concatMap (band ring) (arcs (Level.size level) ring)) })
    in
    Meshes
        { count = List.length built
        , draw =
            \wanted ->
                built
                    |> List.filter (\{ ring } -> List.member ring wanted)
                    |> List.map (\{ ring, mesh } -> Scene3d.mesh (Material.color (colorOf ring.kind)) mesh)
        }


{-| How many rings were built.

@test-helper: a mesh can't be looked into, so tests count them.

-}
count : Meshes -> Int
count (Meshes built) =
    built.count


{-| The rings asked for, one draw call each.
-}
entities : Meshes -> List Ring -> List (Entity WorldCoordinates)
entities (Meshes built) wanted =
    built.draw wanted


{-| How many straight pieces make a whole range ring.
-}
pieces : Int
pieces =
    128


{-| The outer edge of a range ring, as straight pieces, without those that
leave the ground (the board and the rim drawn around it). Nothing can stand
out there, and the camera frames only the ground, so they would run off the
canvas.
-}
arcs : Board.Size -> { ring | tile : Tile, radius : Length } -> List ( Point2d Meters WorldCoordinates, Point2d Meters WorldCoordinates )
arcs size { tile, radius } =
    let
        center : Point2d Meters WorldCoordinates
        center =
            Board.tileCenter tile

        at : Int -> Point2d Meters WorldCoordinates
        at i =
            center |> Point2d.translateBy (Vector2d.rTheta radius (Angle.turns (toFloat i / toFloat pieces)))

        onGround : Point2d Meters WorldCoordinates -> Bool
        onGround point =
            let
                { x, y } =
                    Point2d.toMeters point
            in
            x >= -Render.Board.rim && y >= -Render.Board.rim && x <= toFloat size.columns + Render.Board.rim && y <= toFloat size.rows + Render.Board.rim
    in
    List.range 0 (pieces - 1)
        |> List.map (\i -> ( at i, at (i + 1) ))
        |> List.filter (\( from, to ) -> onGround from && onGround to)


{-| One piece of a ring, from its outer edge 4% in towards the tower, just
above the tiles, the hover highlight (2 cm) and the lookout outlines (3 cm).
-}
band : { ring | tile : Tile } -> ( Point2d Meters WorldCoordinates, Point2d Meters WorldCoordinates ) -> List (Triangle3d Meters WorldCoordinates)
band { tile } ( from, to ) =
    let
        lifted : Point2d Meters WorldCoordinates -> Point3d.Point3d Meters WorldCoordinates
        lifted point =
            Point2d.toMeters point |> (\{ x, y } -> Point3d.meters x y 0.04)

        inner : Point2d Meters WorldCoordinates -> Point2d Meters WorldCoordinates
        inner =
            Point2d.scaleAbout (Board.tileCenter tile) 0.96
    in
    [ Triangle3d.from (lifted (inner from)) (lifted from) (lifted to)
    , Triangle3d.from (lifted (inner from)) (lifted to) (lifted (inner to))
    ]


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

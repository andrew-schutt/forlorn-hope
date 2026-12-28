module Render.Units exposing (Outline, colorOf, entities, facing, height, outline, standing)

{-| Attacking units, each a distinct low-poly shape of a few parts, so
kinds can be told apart without colour (Phase 8):

  - footman: a red tunic, a grey helmet and a tall spear;
  - ram: a log on a low cart, with an iron head at the front;
  - scout: slim, with a yellow pennant on a pole;
  - shieldbearer: a steel body behind a big blue shield;
  - sapper: squat and teal, with a T-shaped pick;
  - catapult: a grey cart with a throwing arm tilted back and a bucket;
  - priest: a white robe with a gold staff.

A unit faces the way it walks along its lane (the ram's log points
ahead, the shield is in front). Its colour (`colorOf`) is chosen to stay
apart from the other kinds' and from the ground under the three common
kinds of colour-blindness (`Render.UnitsTest`). Wounds show in the health
bar (`Render.Bars`), not by darkening the unit, so the colours stay true.
A unit a rally has hurried has a light blue ring at its feet
(`Render.Rings.hurried`).

Parts are `Scene3d.block`s and `Scene3d.cylinder`s, which reuse
elm-3d-scene's shared meshes and only place them: 3 or 4 draw calls a
unit.

-}

import Angle
import Axis3d
import Block3d
import Color exposing (Color)
import Cylinder3d
import Direction2d exposing (Direction2d)
import Direction3d
import Game.Battle as Battle exposing (Unit)
import Game.Lane as Lane
import Game.Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Point3d
import Quantity
import Render.Rings
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Vector3d


entities : List Unit -> List (Entity WorldCoordinates)
entities units =
    List.map unitEntity units


{-| A part of a unit's shape, in the unit's own frame: x ahead, y to its
left, z up, the origin on the ground under its middle.

  - `Box`: a block from one corner to the other.
  - `Post`: an upright cylinder standing at (x, y).
  - `Tilted`: a box leaned back by `degrees` about the line across the
    unit (along y) through `pivotX`, `pivotZ`.

-}
type Part
    = Box ( Float, Float, Float ) ( Float, Float, Float ) Color
    | Post { x : Float, y : Float, radius : Float, bottom : Float, top : Float } Color
    | Tilted { pivotX : Float, pivotZ : Float, degrees : Float } ( Float, Float, Float ) ( Float, Float, Float ) Color


{-| The kind's own colour: the biggest or most telling part of its shape.
-}
colorOf : UnitKind -> Color
colorOf kind =
    case kind of
        Footman ->
            Color.rgb255 214 70 56

        Ram ->
            Color.rgb255 84 52 30

        Scout ->
            Color.rgb255 240 204 70

        Shieldbearer ->
            Color.rgb255 60 100 210

        Sapper ->
            Color.rgb255 40 110 96

        Catapult ->
            Color.rgb255 128 132 146

        Priest ->
            Color.rgb255 244 240 226


steel : Color
steel =
    Color.rgb255 150 152 162


iron : Color
iron =
    Color.rgb255 48 48 56


wood : Color
wood =
    Color.rgb255 110 78 50


gold : Color
gold =
    Color.rgb255 236 196 70


{-| How a kind is drawn, and the size of the box around it (`outline`).
-}
type alias Look =
    { entity : Entity WorldCoordinates
    , outline : Outline
    }


{-| How long (ahead), wide (across) and tall something is, in meters.
-}
type alias Outline =
    { length : Float
    , width : Float
    , height : Float
    }


{-| Each kind's look is a constant, so Elm works it out once, however many
units of that kind are drawn in however many frames.
-}
lookOf : UnitKind -> Look
lookOf kind =
    case kind of
        Footman ->
            footman

        Ram ->
            ram

        Scout ->
            scout

        Shieldbearer ->
            shieldbearer

        Sapper ->
            sapper

        Catapult ->
            catapult

        Priest ->
            priest


look : List Part -> Look
look parts =
    { entity = Scene3d.group (List.map partEntity parts)
    , outline = outlineOf parts
    }


footman : Look
footman =
    look
        [ Box ( -0.1, -0.12, 0 ) ( 0.1, 0.12, 0.36 ) (colorOf Footman)
        , Box ( -0.08, -0.08, 0.36 ) ( 0.08, 0.08, 0.48 ) steel
        , Box ( 0.1, -0.17, 0 ) ( 0.14, -0.13, 0.72 ) wood
        ]


ram : Look
ram =
    look
        [ Box ( -0.3, -0.18, 0 ) ( 0.28, 0.18, 0.14 ) wood
        , Box ( -0.38, -0.11, 0.14 ) ( 0.38, 0.11, 0.36 ) (colorOf Ram)
        , Box ( 0.38, -0.13, 0.12 ) ( 0.48, 0.13, 0.38 ) iron
        ]


scout : Look
scout =
    look
        [ Box ( -0.07, -0.07, 0 ) ( 0.07, 0.07, 0.34 ) (colorOf Scout)
        , Box ( -0.11, 0.08, 0 ) ( -0.08, 0.11, 0.66 ) wood
        , Box ( -0.11, 0.09, 0.48 ) ( 0.12, 0.1, 0.64 ) (colorOf Scout)
        ]


shieldbearer : Look
shieldbearer =
    look
        [ Box ( -0.14, -0.13, 0 ) ( 0.1, 0.13, 0.44 ) steel
        , Box ( -0.08, -0.08, 0.44 ) ( 0.08, 0.08, 0.56 ) steel
        , Box ( 0.11, -0.24, 0.04 ) ( 0.25, 0.24, 0.5 ) (colorOf Shieldbearer)
        ]


sapper : Look
sapper =
    look
        [ Box ( -0.13, -0.13, 0 ) ( 0.11, 0.13, 0.26 ) (colorOf Sapper)
        , Box ( 0.13, -0.03, 0 ) ( 0.17, 0.01, 0.44 ) wood
        , Box ( 0.03, -0.04, 0.42 ) ( 0.27, 0.02, 0.48 ) iron
        ]


catapult : Look
catapult =
    look
        [ Box ( -0.3, -0.22, 0 ) ( 0.3, 0.22, 0.16 ) (colorOf Catapult)
        , Tilted { pivotX = 0.12, pivotZ = 0.16, degrees = 40 } ( 0.08, -0.04, 0.16 ) ( 0.16, 0.04, 0.66 ) wood
        , Tilted { pivotX = 0.12, pivotZ = 0.16, degrees = 40 } ( 0.04, -0.09, 0.6 ) ( 0.2, 0.09, 0.7 ) iron
        ]


priest : Look
priest =
    look
        [ Post { x = 0, y = 0, radius = 0.13, bottom = 0, top = 0.5 } (colorOf Priest)
        , Box ( -0.07, -0.07, 0.5 ) ( 0.07, 0.07, 0.62 ) (colorOf Priest)
        , Box ( 0.06, 0.13, 0 ) ( 0.09, 0.16, 0.78 ) gold
        , Box ( 0.03, 0.1, 0.78 ) ( 0.12, 0.19, 0.84 ) gold
        ]


unitEntity : Unit -> Entity WorldCoordinates
unitEntity unit =
    Scene3d.group
        [ standing 1 unit.kind (Battle.unitPosition unit) (facing unit)
        , case unit.hurry of
            Battle.Hurried _ ->
                Render.Rings.hurried (Battle.unitPosition unit)

            Battle.NotHurried ->
                Scene3d.nothing
        ]


{-| A unit of this kind at a point, facing this way, this much of its usual
size.
-}
standing : Float -> UnitKind -> Point2d Meters WorldCoordinates -> Direction2d WorldCoordinates -> Entity WorldCoordinates
standing size kind at towards =
    let
        { x, y } =
            Point2d.toMeters at
    in
    (lookOf kind).entity
        |> Scene3d.scaleAbout Point3d.origin size
        |> Scene3d.rotateAround Axis3d.z (Direction2d.toAngle towards)
        |> Scene3d.translateBy (Vector3d.meters x y 0)


{-| Which way a unit faces: the way its lane runs just around where it is.

@test-helper: tests check units turn with their lane.

-}
facing : Unit -> Direction2d WorldCoordinates
facing unit =
    let
        near : Float -> Point2d Meters WorldCoordinates
        near offset =
            Lane.pointAt unit.lane (unit.progress |> Quantity.plus (Length.meters offset))
    in
    -- The two points are the same only on a lane with no length, which no
    -- level can have.
    Direction2d.from (near -0.05) (near 0.05)
        |> Maybe.withDefault Direction2d.positiveX


partEntity : Part -> Entity WorldCoordinates
partEntity part =
    let
        block : ( Float, Float, Float ) -> ( Float, Float, Float ) -> Color -> Entity WorldCoordinates
        block ( x0, y0, z0 ) ( x1, y1, z1 ) color =
            Scene3d.block (Material.matte color)
                (Block3d.from (Point3d.meters x0 y0 z0) (Point3d.meters x1 y1 z1))
    in
    case part of
        Box from to color ->
            block from to color

        Post { x, y, radius, bottom, top } color ->
            Scene3d.cylinder (Material.matte color)
                (Cylinder3d.startingAt (Point3d.meters x y bottom)
                    Direction3d.positiveZ
                    { radius = Length.meters radius, length = Length.meters (top - bottom) }
                )

        Tilted { pivotX, pivotZ, degrees } from to color ->
            block from to color
                |> Scene3d.rotateAround
                    (Axis3d.through (Point3d.meters pivotX 0 pivotZ) Direction3d.y)
                    (Angle.degrees -degrees)


{-| How long (ahead), wide (across) and tall a unit of this kind is
drawn, in meters: the box around all its parts.

@test-helper: tests check no two kinds share an outline; the game uses
`height`.

-}
outline : UnitKind -> Outline
outline kind =
    (lookOf kind).outline


outlineOf : List Part -> Outline
outlineOf parts =
    let
        corners : List ( Float, Float, Float )
        corners =
            List.concatMap partCorners parts

        span : (( Float, Float, Float ) -> Float) -> Float
        span coordinate =
            let
                values : List Float
                values =
                    List.map coordinate corners
            in
            Maybe.map2 (-) (List.maximum values) (List.minimum values) |> Maybe.withDefault 0
    in
    { length = span (\( x, _, _ ) -> x)
    , width = span (\( _, y, _ ) -> y)
    , height = List.map (\( _, _, z ) -> z) corners |> List.maximum |> Maybe.withDefault 0
    }


{-| The corners of the box around a part, in the unit's frame. A tilted
part leans back: turning about +y by -degrees moves its top towards -x,
the same turn `partEntity` makes.
-}
partCorners : Part -> List ( Float, Float, Float )
partCorners part =
    let
        boxCorners : ( Float, Float, Float ) -> ( Float, Float, Float ) -> List ( Float, Float, Float )
        boxCorners ( x0, y0, z0 ) ( x1, y1, z1 ) =
            List.concatMap (\x -> List.concatMap (\y -> List.map (\z -> ( x, y, z )) [ z0, z1 ]) [ y0, y1 ]) [ x0, x1 ]
    in
    case part of
        Box from to _ ->
            boxCorners from to

        Post { x, y, radius, bottom, top } _ ->
            boxCorners ( x - radius, y - radius, bottom ) ( x + radius, y + radius, top )

        Tilted { pivotX, pivotZ, degrees } from to _ ->
            let
                turn : Float
                turn =
                    Angle.inRadians (Angle.degrees degrees)
            in
            boxCorners from to
                |> List.map
                    (\( x, y, z ) ->
                        ( pivotX + (x - pivotX) * cos turn - (z - pivotZ) * sin turn
                        , y
                        , pivotZ + (x - pivotX) * sin turn + (z - pivotZ) * cos turn
                        )
                    )


{-| How tall a unit of this kind is drawn, in meters, so its health bar
can float above it.
-}
height : UnitKind -> Float
height kind =
    (outline kind).height

module Render.Units exposing (entities, height)

{-| Attacking units. Each unit is one `Scene3d.block`, which reuses
elm-3d-scene's single shared block mesh and only moves it into place.
-}

import Block3d
import Color
import Game exposing (Unit)
import Game.Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Point2d
import Point3d
import Scene3d exposing (Entity)
import Scene3d.Material as Material


entities : List Unit -> List (Entity WorldCoordinates)
entities units =
    List.map unitEntity units


unitEntity : Unit -> Entity WorldCoordinates
unitEntity unit =
    let
        { x, y } =
            Point2d.toMeters (Game.unitPosition unit)

        ( halfWidth, ( r, g, b ) ) =
            case unit.kind of
                Footman ->
                    ( 0.14, ( 196, 62, 52 ) )

                Ram ->
                    ( 0.3, ( 120, 78, 44 ) )

                Scout ->
                    ( 0.1, ( 226, 186, 72 ) )

                Shieldbearer ->
                    ( 0.2, ( 70, 110, 190 ) )

                Sapper ->
                    ( 0.16, ( 70, 140, 80 ) )

                Catapult ->
                    ( 0.28, ( 96, 100, 116 ) )

                Priest ->
                    ( 0.12, ( 236, 230, 210 ) )

        -- Wounded units fade towards dark grey.
        health : Float
        health =
            toFloat unit.hp / toFloat (Game.Unit.stats unit.kind).maxHp

        shade : Int -> Float
        shade channel =
            (40 + (toFloat channel - 40) * (0.35 + 0.65 * health)) / 255
    in
    Scene3d.block (Material.matte (Color.rgb (shade r) (shade g) (shade b)))
        (Block3d.from
            (Point3d.meters (x - halfWidth) (y - halfWidth) 0)
            (Point3d.meters (x + halfWidth) (y + halfWidth) (height unit.kind))
        )


{-| How tall a unit of this kind is drawn, in meters.
-}
height : UnitKind -> Float
height kind =
    case kind of
        Footman ->
            0.45

        Ram ->
            0.4

        Scout ->
            0.32

        Shieldbearer ->
            0.5

        Sapper ->
            0.3

        Catapult ->
            0.32

        Priest ->
            0.6

module Render.Units exposing (entities)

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

        ( halfWidth, height, color ) =
            case unit.kind of
                Footman ->
                    ( 0.14, 0.45, Color.rgb255 196 62 52 )

                Ram ->
                    ( 0.3, 0.4, Color.rgb255 120 78 44 )
    in
    Scene3d.block (Material.matte color)
        (Block3d.from
            (Point3d.meters (x - halfWidth) (y - halfWidth) 0)
            (Point3d.meters (x + halfWidth) (y + halfWidth) height)
        )

module Render.Bars exposing (Bar, bars, entities)

{-| Health bars (Phase 8, as the owner chose): over every hurt unit,
standing tower and standing gate, none over anything at full HP, so a
fresh board stays clean. The keep's HP is in the HUD.

A bar is a dark strip with a light fill from its left end, as long as
the share of HP left: it reads by length and brightness, not by red
against green, so colour-blind players read it too. It is tilted to face
the camera (which always looks north, tilted `Render.Camera.elevation`
down), and drawn unlit so it reads whatever the lighting. Two quads per
bar.

-}

import Color
import Game exposing (Game, TowerCondition(..))
import Game.Board as Board
import Game.Tower as Tower
import Game.Unit as Unit
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d
import Point3d exposing (Point3d)
import Render.Camera
import Render.Structures
import Render.Units
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Vector3d exposing (Vector3d)


{-| A bar: where its middle is, how wide it is (meters) and how full
(0 to 1).
-}
type alias Bar =
    { center : Point3d Meters WorldCoordinates
    , width : Float
    , fraction : Float
    }


{-| The bars to draw: hurt units first, then damaged standing towers,
then damaged standing gates. Units' bars float 0.12 m over their heads,
towers' and gates' 0.15 m over their full height, so a bar doesn't move
as a tower shrinks with damage. (At first 0.25 and 0.3 m: the Phase 8
player review saw tower bars float a tile above their towers.)
-}
bars : Game -> List Bar
bars game =
    let
        share : Int -> Int -> Float
        share hp maxHp =
            clamp 0 1 (toFloat hp / toFloat (max 1 maxHp))

        over : Board.Tile -> { x : Float, y : Float }
        over tile =
            Point2d.toMeters (Board.tileCenter tile)

        unitBar : Game.Unit -> Maybe Bar
        unitBar unit =
            let
                maxHp : Int
                maxHp =
                    (Unit.stats unit.kind).maxHp

                at : { x : Float, y : Float }
                at =
                    Point2d.toMeters (Game.unitPosition unit)
            in
            if unit.hp < maxHp then
                Just { center = Point3d.meters at.x at.y (Render.Units.height unit.kind + 0.12), width = 0.5, fraction = share unit.hp maxHp }

            else
                Nothing

        towerBar : Game.Tower -> Maybe Bar
        towerBar tower =
            case tower.condition of
                Standing { hp } ->
                    let
                        maxHp : Int
                        maxHp =
                            (Tower.stats tower.kind).maxHp

                        at : { x : Float, y : Float }
                        at =
                            over tower.tile
                    in
                    if hp < maxHp then
                        Just { center = Point3d.meters at.x at.y (Render.Structures.fullHeight tower.kind + 0.15), width = 0.8, fraction = share hp maxHp }

                    else
                        Nothing

                Destroyed ->
                    Nothing

        gateBar : Game.Gate -> Maybe Bar
        gateBar gate =
            let
                at : { x : Float, y : Float }
                at =
                    over gate.tile
            in
            if gate.hp < gate.maxHp then
                Just { center = Point3d.meters at.x at.y (Render.Structures.gatePostHeight + 0.15), width = 0.8, fraction = share gate.hp gate.maxHp }

            else
                Nothing
    in
    List.filterMap unitBar (Game.units game)
        ++ List.filterMap towerBar (Game.towers game)
        ++ List.filterMap gateBar (Game.gates game)


entities : List Bar -> List (Entity WorldCoordinates)
entities =
    List.map entity


entity : Bar -> Entity WorldCoordinates
entity bar =
    let
        -- Up on screen, and towards the camera, for a camera looking north
        -- tilted down by `elevation`.
        up : Vector3d Meters WorldCoordinates
        up =
            Vector3d.meters 0 (sin elevation) (cos elevation)

        towardsCamera : Vector3d Meters WorldCoordinates
        towardsCamera =
            Vector3d.meters 0 -(cos elevation) (sin elevation)

        elevation : Float
        elevation =
            Render.Camera.elevationInRadians

        halfHeight : Float
        halfHeight =
            0.06

        strip : Float -> Float -> Float -> Color.Color -> Entity WorldCoordinates
        strip from to forward color =
            let
                corner : Float -> Float -> Point3d Meters WorldCoordinates
                corner along across =
                    bar.center
                        |> Point3d.translateBy (Vector3d.meters along 0 0)
                        |> Point3d.translateBy (Vector3d.scaleBy across up)
                        |> Point3d.translateBy (Vector3d.scaleBy forward towardsCamera)
            in
            Scene3d.quad (Material.color color)
                (corner from -halfHeight)
                (corner to -halfHeight)
                (corner to halfHeight)
                (corner from halfHeight)

        left : Float
        left =
            -bar.width / 2
    in
    Scene3d.group
        [ strip left (bar.width / 2) 0 (Color.rgb255 28 28 32)
        , strip (left + 0.02) (left + 0.02 + (bar.width - 0.04) * bar.fraction) 0.01 (Color.rgb255 236 230 204)
        ]

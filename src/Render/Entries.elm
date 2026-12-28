module Render.Entries exposing (Place, banner, entities, places)

{-| The way in to each road: a banner beside its first tile, green while the
road is open and red while it holds, and the units held there drawn up in
ranks outside the board.
-}

import Block3d
import Color exposing (Color)
import Cylinder3d
import Direction2d exposing (Direction2d)
import Direction3d
import Game exposing (Game, Status(..))
import Game.Battle as Battle
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Point3d
import Quantity
import Render.Units
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Vector2d exposing (Vector2d)


{-| Every road's banner, and the units held at each. Once the game is over
nobody waits any more, so the held units go.
-}
entities : Game -> List (Entity WorldCoordinates)
entities game =
    let
        held : Lane -> List Battle.Order
        held lane =
            case Game.status game of
                Over _ ->
                    []

                Planning ->
                    Game.mustered lane game

                BetweenWaves ->
                    Game.mustered lane game

                Assault _ ->
                    Game.mustered lane game

        entry : Lane -> List (Entity WorldCoordinates)
        entry lane =
            bannerEntity (Game.isHolding lane game) (banner lane)
                :: List.map2 (\place order -> Render.Units.standing order.kind place.at place.facing)
                    (places lane)
                    (held lane)
    in
    List.concatMap entry (Level.lanes (Game.level game))


{-| Where a held unit stands and which way it faces.
-}
type alias Place =
    { at : Point2d Meters WorldCoordinates
    , facing : Direction2d WorldCoordinates
    }


{-| Where the units held at a lane's entry stand, the first to go in front:
three ranks of five on the rim of ground around the board, facing in. Units
past the fifteenth aren't drawn; the panel counts them all.
-}
places : Lane -> List Place
places lane =
    let
        inward : Direction2d WorldCoordinates
        inward =
            heading lane

        place : Float -> Float -> Place
        place back across =
            { at = Lane.pointAt lane Quantity.zero |> Point2d.translateBy (offset inward -back across)
            , facing = inward
            }
    in
    -- The road's first point is the middle of its first tile: the board's
    -- edge is 0.5 m behind it, and the rim's edge 1 m.
    [ 0.58, 0.76, 0.94 ]
        |> List.concatMap (\back -> List.map (place back) [ 0, 0.3, -0.3, 0.6, -0.6 ])


{-| Where a lane's banner stands: on the rim, to the left of the road.
-}
banner : Lane -> Point2d Meters WorldCoordinates
banner lane =
    Lane.pointAt lane Quantity.zero |> Point2d.translateBy (offset (heading lane) -0.7 0.9)


{-| The way a lane runs from its first tile. A lane is at least two tiles
long, so its first centimeters have a direction.
-}
heading : Lane -> Direction2d WorldCoordinates
heading lane =
    Direction2d.from (Lane.pointAt lane Quantity.zero) (Lane.pointAt lane (Length.meters 0.1))
        |> Maybe.withDefault Direction2d.positiveX


{-| So far ahead, and so far to the left, of something facing this way.
-}
offset : Direction2d WorldCoordinates -> Float -> Float -> Vector2d Meters WorldCoordinates
offset ahead forwards left =
    Vector2d.withLength (Length.meters forwards) ahead
        |> Vector2d.plus (Vector2d.withLength (Length.meters left) (Direction2d.rotateCounterclockwise ahead))


bannerEntity : Bool -> Point2d Meters WorldCoordinates -> Entity WorldCoordinates
bannerEntity holding at =
    let
        { x, y } =
            Point2d.toMeters at

        color : Color
        color =
            if holding then
                Color.rgb255 206 60 48

            else
                Color.rgb255 96 170 84
    in
    Scene3d.group
        [ Scene3d.cylinder (Material.matte (Color.rgb255 110 78 50))
            (Cylinder3d.startingAt (Point3d.meters x y 0) Direction3d.positiveZ { radius = Length.meters 0.03, length = Length.meters 0.8 })
        , Scene3d.block (Material.matte color)
            (Block3d.from (Point3d.meters x (y - 0.01) 0.5) (Point3d.meters (x + 0.32) (y + 0.01) 0.78))
        ]

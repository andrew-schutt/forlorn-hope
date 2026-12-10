module Render.PickingTest exposing (suite)

import Angle
import Camera3d exposing (Camera3d)
import Direction3d
import Expect
import Game.Board as Board exposing (Tile)
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels exposing (Pixels)
import Point2d exposing (Point2d)
import Point3d
import Point3d.Projection
import Quantity
import Rectangle2d
import Render.Camera
import Render.Picking as Picking exposing (ScreenCoordinates)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Picking"
        [ Test.test "the center of the screen picks the tile the camera is aimed at" <|
            \_ ->
                pick (Point2d.pixels 480 300)
                    |> Expect.equal (Just ( 7, 4 ))
        , Test.test "every tile: its center, projected onto the screen and picked there, gives back that tile" <|
            \_ ->
                Board.allTiles
                    |> List.filter (\tile -> pick (screenPointOf (centerOf tile)) /= Just tile)
                    |> Expect.equal []
        , Test.test "every tile: points 5 cm inside each of its corners pick that tile (not a neighbor)" <|
            \_ ->
                Board.allTiles
                    |> List.filter
                        (\(( column, row ) as tile) ->
                            [ ( 0.05, 0.05 ), ( 0.95, 0.05 ), ( 0.05, 0.95 ), ( 0.95, 0.95 ) ]
                                |> List.any (\( dx, dy ) -> pick (screenPointOf ( toFloat column + dx, toFloat row + dy )) /= Just tile)
                        )
                    |> Expect.equal []
        , Test.test "all four corner tiles round-trip (the 'highlight under the cursor at the corners' check)" <|
            \_ ->
                let
                    corners : List Tile
                    corners =
                        [ ( 0, 0 ), ( Board.columns - 1, 0 ), ( 0, Board.rows - 1 ), ( Board.columns - 1, Board.rows - 1 ) ]
                in
                corners
                    |> List.map (\tile -> pick (screenPointOf (centerOf tile)))
                    |> Expect.equal (List.map Just corners)
        , Test.test "the top-left corner of the screen is off the board" <|
            \_ ->
                pick (Point2d.pixels 1 1)
                    |> Expect.equal Nothing
        , Test.test "screen y grows downwards: a point lower on screen picks a more southern tile" <|
            \_ ->
                case ( pick (Point2d.pixels 480 200), pick (Point2d.pixels 480 400) ) of
                    ( Just ( _, upperRow ), Just ( _, lowerRow ) ) ->
                        lowerRow |> Expect.lessThan upperRow

                    _ ->
                        Expect.fail "expected both screen points to be on the board"
        , Test.test "screen x grows to the right: a point further right picks a more eastern tile (towards the keep)" <|
            \_ ->
                case ( pick (Point2d.pixels 300 300), pick (Point2d.pixels 660 300) ) of
                    ( Just ( leftColumn, _ ), Just ( rightColumn, _ ) ) ->
                        leftColumn |> Expect.lessThan rightColumn

                    _ ->
                        Expect.fail "expected both screen points to be on the board"
        , Test.test "pointing above the horizon picks nothing, even though the ray's line would hit the board behind the camera" <|
            \_ ->
                -- Extended backwards, this ray would meet the ground at
                -- about x = 6.1, y = 4.5: tile (6, 4).
                Picking.tileAt groundLevelCamera Render.Camera.viewport (Point2d.pixels 480 2)
                    |> Expect.equal Nothing
        , Test.test "with the same ground-level camera, pointing below the horizon picks the tile in front" <|
            \_ ->
                -- 20 degrees down from 0.5 m up lands at about x = 8.9.
                Picking.tileAt groundLevelCamera Render.Camera.viewport (Point2d.pixels 480 598)
                    |> Expect.equal (Just ( 8, 4 ))
        ]


pick : Point2d Pixels ScreenCoordinates -> Maybe Tile
pick =
    Picking.tileAt Render.Camera.camera Render.Camera.viewport


centerOf : Tile -> ( Float, Float )
centerOf tile =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)
    in
    ( x, y )


{-| Where a ground point appears on screen, in the same DOM convention as
mouse offsets: (0, 0) top-left, y down.
-}
screenPointOf : ( Float, Float ) -> Point2d Pixels ScreenCoordinates
screenPointOf ( x, y ) =
    Point3d.meters x y 0
        |> Point3d.Projection.toScreenSpace Render.Camera.camera
            (Rectangle2d.from
                (Point2d.xy Quantity.zero Render.Camera.viewport.height)
                (Point2d.xy Render.Camera.viewport.width Quantity.zero)
            )


{-| A camera standing on the board, half a meter up, looking due east.
The top edge of the screen looks 20 degrees above the horizon.
-}
groundLevelCamera : Camera3d Meters WorldCoordinates
groundLevelCamera =
    Camera3d.lookAt
        { eyePoint = Point3d.meters 7.5 4.5 0.5
        , focalPoint = Point3d.meters 14 4.5 0.5
        , upDirection = Direction3d.positiveZ
        , projection = Camera3d.Perspective
        , fov = Camera3d.angle (Angle.degrees 40)
        }

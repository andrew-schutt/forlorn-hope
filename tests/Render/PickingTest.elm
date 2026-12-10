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
        [ Test.describe "with the camera framing a 15 x 9 board (today's level)" (pickingOn { columns = 15, rows = 9 })
        , Test.describe "with the camera framing a 9 x 5 board" (pickingOn { columns = 9, rows = 5 })
        , Test.describe "with the camera framing a 25 x 15 board" (pickingOn { columns = 25, rows = 15 })
        , Test.test "pointing above the horizon picks nothing, even though the ray's line would hit the board behind the camera" <|
            \_ ->
                -- Extended backwards, this ray would meet the ground at
                -- about x = 6.1, y = 4.5: tile (6, 4).
                Picking.tileAt standard groundLevelCamera Render.Camera.viewport (Point2d.pixels 480 2)
                    |> Expect.equal Nothing
        , Test.test "with the same ground-level camera, pointing below the horizon picks the tile in front" <|
            \_ ->
                -- 20 degrees down from 0.5 m up lands at about x = 8.9.
                Picking.tileAt standard groundLevelCamera Render.Camera.viewport (Point2d.pixels 480 598)
                    |> Expect.equal (Just ( 8, 4 ))
        ]


standard : Board.Size
standard =
    { columns = 15, rows = 9 }


{-| The picking tests for one board size. Sizes are odd, so the camera's aim
point (the middle of the board) is the center of a tile.
-}
pickingOn : Board.Size -> List Test
pickingOn size =
    let
        pick : Point2d Pixels ScreenCoordinates -> Maybe Tile
        pick =
            Picking.tileAt size (Render.Camera.camera size) Render.Camera.viewport

        screenPointOf : ( Float, Float ) -> Point2d Pixels ScreenCoordinates
        screenPointOf =
            screenPointWith (Render.Camera.camera size)
    in
    [ Test.test "the center of the screen picks the tile the camera is aimed at" <|
        \_ ->
            pick (Point2d.pixels 480 300)
                |> Expect.equal (Just ( size.columns // 2, size.rows // 2 ))
    , Test.test "every tile: its center, projected onto the screen and picked there, gives back that tile" <|
        \_ ->
            Board.allTiles size
                |> List.filter (\tile -> pick (screenPointOf (centerOf tile)) /= Just tile)
                |> Expect.equal []
    , Test.test "every tile: points 5 cm inside each of its corners pick that tile (not a neighbor)" <|
        \_ ->
            Board.allTiles size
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
                    [ ( 0, 0 ), ( size.columns - 1, 0 ), ( 0, size.rows - 1 ), ( size.columns - 1, size.rows - 1 ) ]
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
    ]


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
screenPointWith : Camera3d Meters WorldCoordinates -> ( Float, Float ) -> Point2d Pixels ScreenCoordinates
screenPointWith camera ( x, y ) =
    Point3d.meters x y 0
        |> Point3d.Projection.toScreenSpace camera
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

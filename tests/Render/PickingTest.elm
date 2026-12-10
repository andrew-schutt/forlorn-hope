module Render.PickingTest exposing (suite)

import Angle
import Camera3d exposing (Camera3d)
import Direction3d
import Expect
import Fuzz
import Game.Board as Board
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels
import Point2d
import Point3d
import Point3d.Projection
import Quantity
import Rectangle2d
import Render.Camera
import Render.Picking as Picking
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Picking"
        [ Test.test "the center of the screen picks the tile the camera is aimed at" <|
            \_ ->
                Picking.tileAt Render.Camera.camera viewport (Point2d.pixels 480 300)
                    |> Expect.equal (Just ( 7, 4 ))
        , Test.fuzz tileFuzzer "projecting a tile's center onto the screen and picking it there gives back that tile" <|
            \tile ->
                Picking.tileAt Render.Camera.camera viewport (screenPointOf tile)
                    |> Expect.equal (Just tile)
        , Test.test "all four corner tiles round-trip (the 'highlight under the cursor at the corners' check)" <|
            \_ ->
                let
                    corners : List ( Int, Int )
                    corners =
                        [ ( 0, 0 ), ( Board.columns - 1, 0 ), ( 0, Board.rows - 1 ), ( Board.columns - 1, Board.rows - 1 ) ]
                in
                corners
                    |> List.map (\tile -> Picking.tileAt Render.Camera.camera viewport (screenPointOf tile))
                    |> Expect.equal (List.map Just corners)
        , Test.test "the top-left corner of the screen is off the board" <|
            \_ ->
                Picking.tileAt Render.Camera.camera viewport (Point2d.pixels 1 1)
                    |> Expect.equal Nothing
        , Test.test "screen y grows downwards: a point lower on screen picks a more southern tile" <|
            \_ ->
                case
                    ( Picking.tileAt Render.Camera.camera viewport (Point2d.pixels 480 200)
                    , Picking.tileAt Render.Camera.camera viewport (Point2d.pixels 480 400)
                    )
                of
                    ( Just ( _, upperRow ), Just ( _, lowerRow ) ) ->
                        lowerRow |> Expect.lessThan upperRow

                    _ ->
                        Expect.fail "expected both screen points to be on the board"
        , Test.test "pointing above the horizon picks nothing, even though the ray's line would hit the board behind the camera" <|
            \_ ->
                -- Extended backwards, this ray would meet the ground at
                -- about x = 6.1, y = 4.5: tile (6, 4).
                Picking.tileAt groundLevelCamera viewport (Point2d.pixels 480 2)
                    |> Expect.equal Nothing
        , Test.test "with the same ground-level camera, pointing below the horizon picks the tile in front" <|
            \_ ->
                -- 20 degrees down from 0.5 m up lands at about x = 8.9.
                Picking.tileAt groundLevelCamera viewport (Point2d.pixels 480 598)
                    |> Expect.equal (Just ( 8, 4 ))
        ]


viewport : Picking.Viewport
viewport =
    { width = Quantity.toFloatQuantity Render.Camera.viewportWidth
    , height = Quantity.toFloatQuantity Render.Camera.viewportHeight
    }


{-| Where a tile's center appears on screen, in the same DOM convention as
mouse offsets: (0, 0) top-left, y down.
-}
screenPointOf : ( Int, Int ) -> Point2d.Point2d Pixels.Pixels Picking.ScreenCoordinates
screenPointOf tile =
    let
        center : { x : Float, y : Float }
        center =
            Point2d.toMeters (Board.tileCenter tile)
    in
    Point3d.meters center.x center.y 0
        |> Point3d.Projection.toScreenSpace Render.Camera.camera
            (Rectangle2d.from (Point2d.xy Quantity.zero viewport.height) (Point2d.xy viewport.width Quantity.zero))


tileFuzzer : Fuzz.Fuzzer ( Int, Int )
tileFuzzer =
    Fuzz.pair (Fuzz.intRange 0 (Board.columns - 1)) (Fuzz.intRange 0 (Board.rows - 1))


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

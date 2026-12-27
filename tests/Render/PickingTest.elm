module Render.PickingTest exposing (suite)

import Angle
import Camera3d exposing (Camera3d)
import Direction3d
import Expect
import Fuzz
import Game
import Game.Board as Board exposing (Tile)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Pixels exposing (Pixels)
import Point2d exposing (Point2d)
import Point3d exposing (Point3d)
import Point3d.Projection
import Quantity
import Random
import Rectangle2d
import Render.Camera
import Render.Layout
import Render.Picking as Picking exposing (ScreenCoordinates, Viewport)
import Render.Structures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Picking"
        [ Test.describe "board shapes, on the board's share of the smallest window (1280 x 720)"
            (List.map (\size -> Test.describe (sizeName size) (pickingOn size (keepHighCorners size) smallest)) boardShapes)
        , Test.describe "the 15 x 9 board on other window shapes"
            (List.map (\( name, viewport ) -> Test.describe name (pickingOn standard (keepHighCorners standard) viewport)) viewports)
        , Test.fuzz2 (Fuzz.intRange 400 4000) (Fuzz.intRange 300 2400) "on any window from 400 x 300 to 4000 x 2400, Two Roads' picture is framed: on screen, filling 94% of the binding side, centred, all to 1%" <|
            \width height ->
                framing Levels.twoRoads (Render.Layout.boardViewport { width = width, height = height })
        , Test.describe "every shipped level, on every window shape: the camera frames the board and its structures"
            (List.concatMap (\level -> List.map (framingTest level) (( "1280 x 720", smallest ) :: viewports)) Levels.all)
        , Test.test "today's board: screen y grows downwards (the middle of the top half is north of the middle of the bottom half)" <|
            \_ ->
                case ( pickStandard (Point2d.pixels 460 220), pickStandard (Point2d.pixels 460 500) ) of
                    ( Just upper, Just lower ) ->
                        lower.row |> Expect.lessThan upper.row

                    _ ->
                        Expect.fail "expected both screen points to be on the board"
        , Test.test "today's board: screen x grows to the right (300,360 is west of 620,360)" <|
            \_ ->
                case ( pickStandard (Point2d.pixels 300 360), pickStandard (Point2d.pixels 620 360) ) of
                    ( Just leftTile, Just rightTile ) ->
                        leftTile.column |> Expect.lessThan rightTile.column

                    _ ->
                        Expect.fail "expected both screen points to be on the board"
        , Test.test "pointing above the horizon picks nothing, even though the ray's line would hit the board behind the camera" <|
            \_ ->
                -- Extended backwards, this ray would meet the ground at
                -- about x = 6.1, y = 4.5: tile (6, 4).
                Picking.tileAt standard groundLevelCamera oldViewport (Point2d.pixels 480 2)
                    |> Expect.equal Nothing
        , Test.test "with the same ground-level camera, pointing below the horizon picks the tile in front" <|
            \_ ->
                -- 20 degrees down from 0.5 m up lands at about x = 8.9.
                Picking.tileAt standard groundLevelCamera oldViewport (Point2d.pixels 480 598)
                    |> Expect.equal (Just { column = 8, row = 4 })
        , Test.describe "every shipped level, pointing at what stands on it (the Phase 11 player review: pointing at a tower's top did nothing)"
            (List.map standingOn Levels.all)
        , Test.test "pointing at the top of a destroyed tower points at the ground behind it, since only rubble is left" <|
            \_ ->
                let
                    game : Game.Game
                    game =
                        Game.init Levels.twoRoads (Random.initialSeed 1)
                            |> Game.startAssault
                            |> Game.setTowerHp { column = 3, row = 6 } 0
                in
                topOf { column = 3, row = 6 } 1.5
                    |> pointAt game
                    |> Maybe.map .row
                    |> Expect.equal (Just 7)
        , Test.test "where two solids overlap on screen, the nearer one is pointed at, whichever comes first in the list" <|
            \_ ->
                let
                    near : Picking.Solid
                    near =
                        { tile = { column = 7, row = 3 }, halfWidth = 0.4, height = 2.4 }

                    far : Picking.Solid
                    far =
                        { tile = { column = 7, row = 4 }, halfWidth = 0.4, height = 2.4 }

                    camera : Camera3d Meters WorldCoordinates
                    camera =
                        Render.Camera.camera standard [] smallest

                    pick : List Picking.Solid -> Maybe Tile
                    pick solids =
                        Picking.pointedAt solids standard camera smallest (screenPoint3d camera smallest ( 7.5, 3.5, 2.2 ))
                in
                ( pick [ near, far ], pick [ far, near ], pick [ far ] )
                    |> Expect.equal ( Just near.tile, Just near.tile, Just far.tile )
        , Test.test "a solid behind the camera isn't pointed at" <|
            \_ ->
                -- The ground-level camera stands at x = 7.5 looking east.
                Picking.pointedAt [ { tile = { column = 2, row = 4 }, halfWidth = 0.5, height = 3 } ] standard groundLevelCamera oldViewport (Point2d.pixels 480 300)
                    |> Expect.equal Nothing
        , Test.test "the board's share of the smallest window: the window less the side panel" <|
            \_ ->
                smallest
                    |> Expect.equal { width = Pixels.float (1280 - 360), height = Pixels.float 720 }
        , Test.test "a window narrower than the panel still leaves the board a pixel, so the camera has a shape to fit" <|
            \_ ->
                Render.Layout.boardViewport { width = 200, height = 0 }
                    |> Expect.equal { width = Pixels.float 1, height = Pixels.float 1 }
        ]


standard : Board.Size
standard =
    { columns = 15, rows = 9 }


boardShapes : List Board.Size
boardShapes =
    [ standard, { columns = 11, rows = 7 }, { columns = 9, rows = 5 }, { columns = 25, rows = 15 }, { columns = 31, rows = 3 }, { columns = 5, rows = 21 } ]


sizeName : Board.Size -> String
sizeName size =
    "a " ++ String.fromInt size.columns ++ " x " ++ String.fromInt size.rows ++ " board"


{-| The board's share of the smallest window the game supports.
-}
smallest : Viewport
smallest =
    Render.Layout.boardViewport Render.Layout.smallestWindow


{-| The board's share of other windows: common sizes, and a narrow and a
very wide one.
-}
viewports : List ( String, Viewport )
viewports =
    [ ( "1440 x 900", Render.Layout.boardViewport { width = 1440, height = 900 } )
    , ( "1920 x 1080", Render.Layout.boardViewport { width = 1920, height = 1080 } )
    , ( "2560 x 1440", Render.Layout.boardViewport { width = 2560, height = 1440 } )
    , ( "a narrow 900 x 1000", Render.Layout.boardViewport { width = 900, height = 1000 } )
    , ( "a very wide 2400 x 600", Render.Layout.boardViewport { width = 2400, height = 600 } )
    ]


{-| The canvas the camera tests before Phase 8 used, kept for the
ground-level camera tests, which don't depend on the window.
-}
oldViewport : Viewport
oldViewport =
    { width = Pixels.float 960, height = Pixels.float 600 }


pickStandard : Point2d Pixels ScreenCoordinates -> Maybe Tile
pickStandard =
    Picking.tileAt standard (Render.Camera.camera standard [] smallest) smallest


{-| The ground the camera must keep in view: the board and the 0.5 m rim
of ground drawn around it.
-}
groundCorners : Board.Size -> List ( Float, Float, Float )
groundCorners size =
    let
        w : Float
        w =
            toFloat size.columns

        h : Float
        h =
            toFloat size.rows
    in
    [ ( -0.5, -0.5, 0 ), ( w + 0.5, -0.5, 0 ), ( -0.5, h + 0.5, 0 ), ( w + 0.5, h + 0.5, 0 ) ]


{-| A level's whole picture, which the camera must fit and fill: its
ground, the top of its keep (worked out here from the level, not taken
from `Render.Structures`), and the high points `Render.Structures` says
its towers and gates reach.
-}
picture : Level -> List ( Float, Float, Float )
picture level =
    let
        { southWest, northEast } =
            Level.keep level

        ( x0, y0 ) =
            ( toFloat southWest.column, toFloat southWest.row )

        ( x1, y1 ) =
            ( toFloat northEast.column + 1, toFloat northEast.row + 1 )
    in
    groundCorners (Level.size level)
        ++ [ ( x0, y0, 2.4 ), ( x1, y0, 2.4 ), ( x0, y1, 2.4 ), ( x1, y1, 2.4 ) ]
        ++ List.map (Point3d.toMeters >> (\p -> ( p.x, p.y, p.z ))) (Render.Structures.tops level)


{-| A shipped level's camera on one window shape: its whole picture is on
screen, and fills the frame (94% of the width or the height, whichever
binds, give or take 1%) with its middle at the middle of the screen.
-}
framingTest : Level -> ( String, Viewport ) -> Test
framingTest level ( viewportName, viewport ) =
    Test.test (Level.name level ++ " on " ++ viewportName) <|
        \_ -> framing level viewport


framing : Level -> Viewport -> Expect.Expectation
framing level viewport =
    let
        camera : Camera3d Meters WorldCoordinates
        camera =
            Render.Camera.forLevel level viewport

        onScreen : List { x : Float, y : Float }
        onScreen =
            List.map (screenPoint3d camera viewport >> Point2d.toPixels) (picture level)

        width : Float
        width =
            Pixels.toFloat viewport.width

        height : Float
        height =
            Pixels.toFloat viewport.height

        left : Float
        left =
            List.map .x onScreen |> List.minimum |> Maybe.withDefault 0

        right : Float
        right =
            List.map .x onScreen |> List.maximum |> Maybe.withDefault 0

        top : Float
        top =
            List.map .y onScreen |> List.minimum |> Maybe.withDefault 0

        bottom : Float
        bottom =
            List.map .y onScreen |> List.maximum |> Maybe.withDefault 0

        fill : Float
        fill =
            max ((right - left) / width) ((bottom - top) / height)
    in
    Expect.all
        [ \_ -> ( left >= 0 && right <= width, top >= 0 && bottom <= height ) |> Expect.equal ( True, True )
        , \_ -> fill |> Expect.within (Expect.Absolute 0.01) 0.94
        , \_ -> ((left + right) / 2 - width / 2) / width |> Expect.within (Expect.Absolute 0.01) 0
        , \_ -> ((top + bottom) / 2 - height / 2) / height |> Expect.within (Expect.Absolute 0.01) 0
        ]
        ()


{-| The corners of the board at the keep's height (2.4 m), for the board
shape tests, which have no level: a structure as tall as the keep could
stand anywhere on the board.
-}
keepHighCorners : Board.Size -> List (Point3d Meters WorldCoordinates)
keepHighCorners size =
    [ Point3d.meters 0 0 2.4
    , Point3d.meters (toFloat size.columns) 0 2.4
    , Point3d.meters 0 (toFloat size.rows) 2.4
    , Point3d.meters (toFloat size.columns) (toFloat size.rows) 2.4
    ]


{-| Every tower (a later wave's come later) and gate of a level, pointed at
near its top, picks its own tile, unless something nearer the camera covers
that spot; and the ground just in front of each, on the camera's side, still
picks its own tile.
-}
standingOn : Level -> Test
standingOn level =
    let
        game : Game.Game
        game =
            Game.init level (Random.initialSeed 1)

        heights : List ( Tile, Float )
        heights =
            List.map (\tower -> ( tower.tile, Render.Structures.fullHeight tower.kind )) (Game.towers game)
                ++ List.map (\gate -> ( gate.tile, Render.Structures.gatePostHeight )) (Game.gates game)

        standing : List Tile
        standing =
            List.map Tuple.first heights

        coveredFromTheSouth : Tile -> Bool
        coveredFromTheSouth tile =
            List.any (\other -> abs (other.column - tile.column) <= 1 && other.row < tile.row && other.row >= tile.row - 2) standing
    in
    Test.describe (Level.name level)
        [ Test.test "a tower or gate is pointed at by its top" <|
            \_ ->
                heights
                    |> List.filter (Tuple.first >> coveredFromTheSouth >> not)
                    |> List.filter (\( tile, height ) -> pointAt game (topOf tile (height - 0.05)) /= Just tile)
                    |> Expect.equal []
        , Test.test "the ground in front of a tower or gate is still the ground" <|
            \_ ->
                standing
                    |> List.map (\tile -> { tile | row = tile.row - 1 })
                    |> List.filter (\tile -> tile.row >= 0 && not (List.member tile standing) && not (coveredFromTheSouth tile))
                    |> List.filter (\tile -> pointAt game (topOf tile 0) /= Just tile)
                    |> Expect.equal []
        ]


{-| The point this high above the middle of a tile.
-}
topOf : Tile -> Float -> ( Float, Float, Float )
topOf tile height =
    let
        ( x, y ) =
            centerOf tile
    in
    ( x, y, height )


{-| The tile the mouse points at when it is over this point of the game's
board, drawn in the smallest window.
-}
pointAt : Game.Game -> ( Float, Float, Float ) -> Maybe Tile
pointAt game point =
    let
        camera : Camera3d Meters WorldCoordinates
        camera =
            Render.Camera.forLevel (Game.level game) smallest
    in
    Picking.pointedAt (Render.Structures.solids game) (Level.size (Game.level game)) camera smallest (screenPoint3d camera smallest point)


{-| The picking tests for one board size and canvas. Sizes are odd, so
the middle of the board is the center of a tile.
-}
pickingOn : Board.Size -> List (Point3d Meters WorldCoordinates) -> Viewport -> List Test
pickingOn size tops viewport =
    let
        camera : Camera3d Meters WorldCoordinates
        camera =
            Render.Camera.camera size tops viewport

        pick : Point2d Pixels ScreenCoordinates -> Maybe Tile
        pick =
            Picking.tileAt size camera viewport

        screenPointOf : ( Float, Float ) -> Point2d Pixels ScreenCoordinates
        screenPointOf ( x, y ) =
            screenPoint3d camera viewport ( x, y, 0 )

        middle : Point2d Pixels ScreenCoordinates
        middle =
            Point2d.xy (Quantity.half viewport.width) (Quantity.half viewport.height)

        -- Three quarters of the way from the screen center to a point.
        towards : Point2d Pixels ScreenCoordinates -> Point2d Pixels ScreenCoordinates
        towards =
            Point2d.interpolateFrom middle >> (\at -> at 0.75)
    in
    [ Test.test "the whole board and its rim of ground are on screen, and so are its corners at the keep's height (2.4 m)" <|
        \_ ->
            (groundCorners size ++ List.map (Point3d.toMeters >> (\p -> ( p.x, p.y, p.z ))) tops)
                |> List.filter
                    (\corner ->
                        let
                            at : { x : Float, y : Float }
                            at =
                                Point2d.toPixels (screenPoint3d camera viewport corner)
                        in
                        at.x < 0 || at.x > Pixels.toFloat viewport.width || at.y < 0 || at.y > Pixels.toFloat viewport.height
                    )
                |> Expect.equal []
    , Test.test "the center of the screen picks a tile near the middle of the board (within a fifth of its length, or one tile)" <|
        \_ ->
            case pick middle of
                Just { column, row } ->
                    -- Not exactly the middle: the camera centres the
                    -- picture, and in perspective the near rows look
                    -- bigger, so on a long board the aim moves south.
                    ( abs (column - size.columns // 2) <= max 1 (size.columns // 5)
                    , abs (row - size.rows // 2) <= max 1 (size.rows // 5)
                    )
                        |> Expect.equal ( True, True )

                Nothing ->
                    Expect.fail "the middle of the screen picked nothing"
    , Test.test "every tile: its center, projected onto the screen and picked there, gives back that tile" <|
        \_ ->
            Board.allTiles size
                |> List.filter (\tile -> pick (screenPointOf (centerOf tile)) /= Just tile)
                |> Expect.equal []
    , Test.test "every tile: points 5 cm inside each of its corners pick that tile (not a neighbor)" <|
        \_ ->
            Board.allTiles size
                |> List.filter
                    (\tile ->
                        [ ( 0.05, 0.05 ), ( 0.95, 0.05 ), ( 0.05, 0.95 ), ( 0.95, 0.95 ) ]
                            |> List.any (\( dx, dy ) -> pick (screenPointOf ( toFloat tile.column + dx, toFloat tile.row + dy )) /= Just tile)
                    )
                |> Expect.equal []
    , Test.test "all four corner tiles round-trip (the 'highlight under the cursor at the corners' check)" <|
        \_ ->
            let
                corners : List Tile
                corners =
                    [ { column = 0, row = 0 }, { column = size.columns - 1, row = 0 }, { column = 0, row = size.rows - 1 }, { column = size.columns - 1, row = size.rows - 1 } ]
            in
            corners
                |> List.map (\tile -> pick (screenPointOf (centerOf tile)))
                |> Expect.equal (List.map Just corners)
    , Test.test "the top-left corner of the screen is off the board" <|
        \_ ->
            pick (Point2d.pixels 1 1)
                |> Expect.equal Nothing
    , Test.test "screen y grows downwards: of two points above each other, the lower one picks a more southern tile" <|
        \_ ->
            let
                towardsSouth : Point2d Pixels ScreenCoordinates
                towardsSouth =
                    towards (screenPointOf (centerOf { column = size.columns // 2, row = 0 }))

                towardsNorth : Point2d Pixels ScreenCoordinates
                towardsNorth =
                    towards (screenPointOf (centerOf { column = size.columns // 2, row = size.rows - 1 }))

                ( lower, upper ) =
                    if Point2d.yCoordinate towardsSouth |> Quantity.greaterThan (Point2d.yCoordinate towardsNorth) then
                        ( towardsSouth, towardsNorth )

                    else
                        ( towardsNorth, towardsSouth )
            in
            case ( pick lower, pick upper ) of
                ( Just lowerTile, Just upperTile ) ->
                    lowerTile.row |> Expect.lessThan upperTile.row

                _ ->
                    Expect.fail "expected both screen points to be on the board"
    , Test.test "screen x grows to the right: of two points side by side, the right one picks a more eastern tile (towards the keep)" <|
        \_ ->
            let
                towardsWest : Point2d Pixels ScreenCoordinates
                towardsWest =
                    towards (screenPointOf (centerOf { column = 0, row = size.rows // 2 }))

                towardsEast : Point2d Pixels ScreenCoordinates
                towardsEast =
                    towards (screenPointOf (centerOf { column = size.columns - 1, row = size.rows // 2 }))

                ( right, left ) =
                    if Point2d.xCoordinate towardsWest |> Quantity.greaterThan (Point2d.xCoordinate towardsEast) then
                        ( towardsWest, towardsEast )

                    else
                        ( towardsEast, towardsWest )
            in
            case ( pick left, pick right ) of
                ( Just leftTile, Just rightTile ) ->
                    leftTile.column |> Expect.lessThan rightTile.column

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


{-| Where a point appears on screen, in the same DOM convention as mouse
offsets: (0, 0) top-left, y down.
-}
screenPoint3d : Camera3d Meters WorldCoordinates -> Viewport -> ( Float, Float, Float ) -> Point2d Pixels ScreenCoordinates
screenPoint3d camera viewport ( x, y, z ) =
    Point3d.meters x y z
        |> Point3d.Projection.toScreenSpace camera
            (Rectangle2d.from
                (Point2d.xy Quantity.zero viewport.height)
                (Point2d.xy viewport.width Quantity.zero)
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

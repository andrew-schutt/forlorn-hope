module Render.LayoutTest exposing (suite)

import Expect
import Fuzz
import Pixels
import Render.Layout
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Layout"
        [ Test.test "the canvas is the window less the side panel" <|
            \_ ->
                Render.Layout.boardDimensions { width = 1440, height = 900 }
                    |> Tuple.mapBoth Pixels.inPixels Pixels.inPixels
                    |> Expect.equal ( 1440 - Render.Layout.panelWidth, 900 )
        , Test.test "the canvas draws at the screen's pixel ratio: 1x, 1.25x (a Windows laptop) and 2x (Retina) as they are" <|
            \_ ->
                List.map Render.Layout.drawingScale [ 1, 1.25, 2 ]
                    |> Expect.equal [ 1, 1.25, 2 ]
        , Test.test "the drawing scale stops at 2x, so a 3x screen doesn't draw nine times the pixels" <|
            \_ ->
                Render.Layout.drawingScale 3
                    |> Expect.equal 2
        , Test.test "a ratio below 1 (zoomed out) still draws at 1x" <|
            \_ ->
                Render.Layout.drawingScale 0.5
                    |> Expect.equal 1
        , Test.fuzz Fuzz.float "whatever ratio the browser reports (even NaN or infinite), the scale is between 1 and 2" <|
            \ratio ->
                Render.Layout.drawingScale ratio
                    |> (\scale -> scale >= 1 && scale <= 2)
                    |> Expect.equal True
        ]

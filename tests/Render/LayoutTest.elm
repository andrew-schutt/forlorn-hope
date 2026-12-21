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
                canvas { width = 1440, height = 900 }
                    |> Expect.equal ( 1440 - 360, 900 )
        , Test.test "a window at least as wide as it is tall has the HUD in a panel beside the board, 360 px wide" <|
            \_ ->
                List.map Render.Layout.arrangement [ { width = 1440, height = 900 }, { width = 1100, height = 700 }, { width = 1200, height = 1200 } ]
                    |> Expect.equal (List.repeat 3 (Render.Layout.PanelBeside 360))
        , Test.test "a window narrower than 1100 px (a phone held sideways) has a 260 px panel, so the board keeps most of the width" <|
            \_ ->
                ( Render.Layout.arrangement { width = 844, height = 390 }, canvas { width = 844, height = 390 } )
                    |> Expect.equal ( Render.Layout.PanelBeside 260, ( 844 - 260, 390 ) )
        , Test.test "a window taller than it is wide (a phone held upright) has the board across the top and the HUD below" <|
            \_ ->
                Render.Layout.arrangement { width = 390, height = 844 }
                    |> Expect.equal (Render.Layout.BoardAbove 234)
        , Test.test "with the board on top, the canvas is the window's full width and 0.6 of that tall (390 wide: 234)" <|
            \_ ->
                canvas { width = 390, height = 844 }
                    |> Expect.equal ( 390, 234 )
        , Test.test "with the board on top, it never takes more than 55% of the window's height, leaving room for the HUD (400 x 420: 231, not 240)" <|
            \_ ->
                canvas { width = 400, height = 420 }
                    |> Expect.equal ( 400, 231 )
        , Test.fuzz (Fuzz.pair (Fuzz.intRange 0 4000) (Fuzz.intRange 0 4000)) "the canvas is never bigger than the window, and at least a pixel each way" <|
            \( width, height ) ->
                canvas { width = width, height = height }
                    |> Expect.all
                        [ \( w, _ ) -> w |> Expect.atMost (max 1 width)
                        , \( _, h ) -> h |> Expect.atMost (max 1 height)
                        , \( w, h ) -> min w h |> Expect.atLeast 1
                        ]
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


canvas : Render.Layout.Window -> ( Int, Int )
canvas window =
    Render.Layout.boardDimensions window
        |> Tuple.mapBoth Pixels.inPixels Pixels.inPixels

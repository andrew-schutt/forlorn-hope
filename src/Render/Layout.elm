module Render.Layout exposing (Arrangement(..), Window, arrangement, boardDimensions, boardViewport, drawingScale, smallestWindow)

{-| How the page is laid out while a level is played. In a window at
least as wide as it is tall, the HUD is a panel down the left and the
board fills the rest. In a window taller than it is wide (a phone held
upright), the board goes across the top and the HUD fills the space
below it, scrolling if it must.

All sizes are CSS pixels. The panel's width and the board's height are
set from here (not in the CSS), so the board's size and the HUD can't
disagree.

-}

import Pixels exposing (Pixels)
import Quantity exposing (Quantity)
import Render.Picking as Picking


{-| The browser window's inner size, in CSS pixels.
-}
type alias Window =
    { width : Int
    , height : Int
    }


{-| Where the HUD goes: in a panel of this width beside the board, or
below a board of this height.
-}
type Arrangement
    = PanelBeside Int
    | BoardAbove Int


{-| The arrangement for a window. Beside: a 360 px panel, or 260 px in a
window narrower than 1100 px (a phone or small tablet held sideways), so
the board keeps most of the width. Above: the board is the window's full
width and 0.6 of that tall, but never more than 55% of the window's
height, so the HUD has room.
-}
arrangement : Window -> Arrangement
arrangement window =
    if window.height > window.width then
        BoardAbove (min (round (toFloat window.width * 0.6)) (round (toFloat window.height * 0.55)))

    else if window.width < 1100 then
        PanelBeside 260

    else
        PanelBeside 360


{-| The smallest desktop window (the owner's choice in Phase 8; phones, which
are smaller, let the HUD scroll),
and the one tests start from. `tools/browser/layout.mjs` checks the HUD
fits its panel and the whole board is on screen at this size.
-}
smallestWindow : Window
smallestWindow =
    { width = 1280, height = 720 }


{-| The canvas's size: the window less the panel beside it, or the full
width above the HUD. At least a pixel each way, so the camera always has
a shape to fit.
-}
boardDimensions : Window -> ( Quantity Int Pixels, Quantity Int Pixels )
boardDimensions window =
    case arrangement window of
        PanelBeside panelWidth ->
            ( Pixels.int (max 1 (window.width - panelWidth)), Pixels.int (max 1 window.height) )

        BoardAbove boardHeight ->
            ( Pixels.int (max 1 window.width), Pixels.int (max 1 boardHeight) )


{-| The canvas's size as `Picking` and the camera want it.
-}
boardViewport : Window -> Picking.Viewport
boardViewport window =
    let
        ( width, height ) =
            boardDimensions window
    in
    { width = Quantity.toFloatQuantity width
    , height = Quantity.toFloatQuantity height
    }


{-| How many device pixels the canvas draws per CSS pixel, from the
browser's `devicePixelRatio`: the ratio itself, so a Retina screen gets a
sharp picture, but never below 1 nor above 2 (a 3x phone screen would
draw nine times the pixels for little gain). Anything that isn't a
number draws at 1x.
-}
drawingScale : Float -> Float
drawingScale ratio =
    if isNaN ratio then
        1

    else
        clamp 1 2 ratio

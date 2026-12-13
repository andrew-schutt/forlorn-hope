module Render.Layout exposing (Window, boardDimensions, boardViewport, drawingScale, panelWidth, smallestWindow)

{-| How the page is laid out while a level is played: the HUD in a panel
of fixed width down the left of the window, and the board filling the
rest, so nothing needs a scroll.

All sizes are CSS pixels. The panel's width is set from here (not in the
CSS), so the board's size and the panel can't disagree.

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


{-| The side panel's width, in CSS pixels.
-}
panelWidth : Int
panelWidth =
    360


{-| The smallest window the game supports (the owner's choice in Phase 8),
and the one tests start from. `tools/browser/layout.mjs` checks the HUD
fits its panel and the whole board is on screen at this size.
-}
smallestWindow : Window
smallestWindow =
    { width = 1280, height = 720 }


{-| The canvas's size: the window less the panel. At least a pixel each
way, so the camera always has a shape to fit.
-}
boardDimensions : Window -> ( Quantity Int Pixels, Quantity Int Pixels )
boardDimensions window =
    ( Pixels.int (max 1 (window.width - panelWidth)), Pixels.int (max 1 window.height) )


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

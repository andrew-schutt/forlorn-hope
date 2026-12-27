module Flags exposing (Flags, decode)

{-| What `main.js` passes when the app starts.
-}

import Dict
import Game.Campaign as Campaign
import Json.Decode as Decode exposing (Decoder)
import Render.Layout as Layout exposing (Window)
import SavedProgress


{-| What `main.js` passes at the start: the window's inner size and the
screen's pixel ratio, the progress it read from `localStorage` (nothing
won if there was none or it can't be read), a random number to seed the
game with, and,
for test runs only, the page's `?level=` name (`null`, so `Nothing`, in a
production build).
-}
type alias Flags =
    { testLevel : Maybe String
    , window : Window
    , pixelRatio : Float
    , savedProgress : Campaign.Progress
    , seed : Int
    , devControls : Bool
    }


{-| The flags, each field decoded on its own: a missing or malformed field
falls back to its default (no test level, the smallest window the game
supports, a pixel ratio of 1) and leaves the others alone. So a wrong shape
from `main.js` starts the game anyway instead of throwing at start-up.
-}
decode : Decode.Value -> Flags
decode json =
    Decode.decodeValue decoder json |> Result.withDefault defaults


decoder : Decoder Flags
decoder =
    Decode.map6 Flags
        (withDefault defaults.testLevel (Decode.field "testLevel" (Decode.nullable Decode.string)))
        (withDefault defaults.window
            (Decode.field "window"
                (Decode.map2 Window
                    (Decode.field "width" Decode.int)
                    (Decode.field "height" Decode.int)
                )
            )
        )
        (withDefault defaults.pixelRatio (Decode.field "pixelRatio" Decode.float))
        (withDefault defaults.savedProgress (Decode.field "savedProgress" SavedProgress.decoder))
        (withDefault defaults.seed (Decode.field "seed" Decode.int))
        (withDefault defaults.devControls (Decode.field "devControls" Decode.bool))


{-| What a flag is when `main.js` leaves it out or passes the wrong shape:
no test level, the smallest window the game supports, a pixel ratio of 1,
nothing won, a fixed seed (test runs leave it out, so they repeat), and no
developer controls (as in the hosted game).
-}
defaults : Flags
defaults =
    { testLevel = Nothing, window = Layout.smallestWindow, pixelRatio = 1, savedProgress = { won = [], bests = Dict.empty }, seed = 2026, devControls = False }


withDefault : a -> Decoder a -> Decoder a
withDefault fallback field =
    Decode.oneOf [ field, Decode.succeed fallback ]

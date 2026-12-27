module NoRenderingInGameTest exposing (all)

import NoRenderingInGame exposing (rule)
import Review.Test
import Test exposing (Test)


all : Test
all =
    Test.describe "NoRenderingInGame"
        [ Test.test "reports Scene3d imported from a Game submodule" <|
            \_ ->
                """module Game.Units exposing (a)
import Scene3d
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ forbidden "Scene3d" ]
        , Test.test "reports submodules of forbidden packages, e.g. Html.Events" <|
            \_ ->
                """module Game.Units exposing (a)
import Html.Events
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ forbidden "Html.Events" ]
        , Test.test "reports imports in the top-level Game module too" <|
            \_ ->
                """module Game exposing (a)
import Browser.Events
import WebGL
import Render.Board
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ forbidden "Browser.Events"
                        , forbidden "WebGL"
                        , forbidden "Render.Board"
                        ]
        , Test.test "reports Svg, VirtualDom and linear-algebra (Math.*) imports" <|
            \_ ->
                """module Game.Units exposing (a)
import Svg.Attributes
import VirtualDom
import Math.Vector3
import Math.Matrix4
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ forbidden "Svg.Attributes"
                        , forbidden "VirtualDom"
                        , forbidden "Math.Vector3"
                        , forbidden "Math.Matrix4"
                        ]
        , Test.test "reports the app's own wiring modules outside Render and Main (LevelInPlay, FrameReadout)" <|
            \_ ->
                """module Game.Units exposing (a)
import LevelInPlay
import FrameReadout
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ forbidden "LevelInPlay"
                        , forbidden "FrameReadout"
                        ]
        , Test.test "reports the HUD and level-select modules (Hud, LevelSelect; added in Phase 10 with the owner's approval)" <|
            \_ ->
                """module Game.Units exposing (a)
import Hud
import LevelSelect
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ forbidden "Hud"
                        , forbidden "LevelSelect"
                        ]
        , Test.test "reports the other screens and the port (ArmoryScreen, Session, BoardView, Telemetry; added in Phase 12)" <|
            \_ ->
                """module Game.Units exposing (a)
import ArmoryScreen
import Session
import BoardView
import Telemetry
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors (List.map forbidden [ "ArmoryScreen", "Session", "BoardView", "Telemetry" ])
        , Test.test "allows geometry and units in Game modules" <|
            \_ ->
                """module Game.Units exposing (a)
import Point2d
import Length
import Random
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , Test.test "allows rendering imports outside Game" <|
            \_ ->
                """module Render.Board exposing (a)
import Scene3d
import Html
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , Test.test "does not treat GameOver-style names as Game modules" <|
            \_ ->
                """module Gameplay exposing (a)
import Html
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        ]


forbidden : String -> Review.Test.ExpectedError
forbidden name =
    Review.Test.error
        { message = "Game modules must not import `" ++ name ++ "`"
        , details =
            [ "Game.* is the pure, deterministic simulation. Rendering, browser and HTML code belong in Render.* or Main."
            , "Move the code that needs this import out of Game.*, and pass plain data across the boundary instead."
            ]
        , under = name
        }

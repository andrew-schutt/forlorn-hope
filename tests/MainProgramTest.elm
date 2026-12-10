module MainProgramTest exposing (suite)

import Expect
import Json.Encode as Encode
import Main
import ProgramTest exposing (ProgramTest)
import Test exposing (Test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "Main"
        [ Test.test "the page shows the title and the board container" <|
            \_ ->
                start
                    |> ProgramTest.expectViewHas
                        [ Selector.text "Forlorn Hope"
                        , Selector.class "board"
                        ]
        , Test.describe "mouse over the board (event decoding: offsetX/offsetY -> tile)"
            [ Test.test "moving the mouse to the canvas center hovers the tile the camera is aimed at" <|
                \_ ->
                    start
                        |> mouseOnBoard "mousemove" 480 300
                        |> ProgramTest.expectModel (.hoveredTile >> Expect.equal (Just ( 7, 4 )))
            , Test.test "moving the mouse over empty space hovers nothing" <|
                \_ ->
                    start
                        |> mouseOnBoard "mousemove" 480 300
                        |> mouseOnBoard "mousemove" 1 1
                        |> ProgramTest.expectModel (.hoveredTile >> Expect.equal Nothing)
            , Test.test "leaving the canvas clears the hover" <|
                \_ ->
                    start
                        |> mouseOnBoard "mousemove" 480 300
                        |> ProgramTest.simulateDomEvent (Query.find [ Selector.class "board" ]) ( "mouseleave", Encode.object [] )
                        |> ProgramTest.expectModel (.hoveredTile >> Expect.equal Nothing)
            ]
        ]


start : ProgramTest Main.Model Main.Msg (Cmd Main.Msg)
start =
    ProgramTest.createElement
        { init = Main.init
        , update = Main.update
        , view = Main.view
        }
        |> ProgramTest.start ()


{-| Fire a mouse event on the board with the given canvas-relative position.
-}
mouseOnBoard : String -> Float -> Float -> ProgramTest Main.Model Main.Msg (Cmd Main.Msg) -> ProgramTest Main.Model Main.Msg (Cmd Main.Msg)
mouseOnBoard eventName x y =
    ProgramTest.simulateDomEvent (Query.find [ Selector.class "board" ])
        ( eventName, Encode.object [ ( "offsetX", Encode.float x ), ( "offsetY", Encode.float y ) ] )

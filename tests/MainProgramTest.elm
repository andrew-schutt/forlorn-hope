module MainProgramTest exposing (suite)

import Main
import ProgramTest
import Test exposing (Test)
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.test "clicking Say hello shows a greeting" <|
        \_ ->
            ProgramTest.createElement
                { init = Main.init
                , update = Main.update
                , view = Main.view
                }
                |> ProgramTest.start ()
                |> ProgramTest.clickButton "Say hello"
                |> ProgramTest.expectViewHas [ Selector.text "Hello, siege!" ]

module MainProgramTest exposing (suite)

import Main
import ProgramTest
import Test exposing (Test)
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.test "the page shows the title and the board container" <|
        \_ ->
            ProgramTest.createElement
                { init = Main.init
                , update = Main.update
                , view = Main.view
                }
                |> ProgramTest.start ()
                |> ProgramTest.expectViewHas
                    [ Selector.text "Forlorn Hope"
                    , Selector.class "board"
                    ]
